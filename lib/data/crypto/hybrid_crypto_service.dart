import 'dart:convert';
import 'dart:typed_data';
import 'package:asn1lib/asn1lib.dart';
import 'package:cryptography/cryptography.dart' as cg;
import 'package:pointycastle/export.dart' as pc;
import 'package:pointycastle/asymmetric/api.dart' as pc_api;

/// Client-side counterpart to the backend's `HybridCryptoService.java`.
///
/// Wire format for MeshPacket.ciphertext (base64-encoded), per the README:
///   [256 bytes RSA-OAEP-encrypted AES-256 key]
///   [12 bytes AES-GCM IV]
///   [AES-256-GCM ciphertext + 16-byte GCM tag, concatenated]
///
/// IMPORTANT — one thing I cannot verify without the actual
/// HybridCryptoService.java source: the exact OAEP hash algorithm Java's
/// `Cipher.getInstance(...)` was configured with. This implementation uses
/// OAEP with SHA-256 for both the hash and MGF1 (a common modern choice —
/// Java string `"RSA/ECB/OAEPWithSHA-256AndMGF1Padding"`). If your backend
/// instead used the JDK default (`"RSA/ECB/OAEPPadding"`, which is SHA-1),
/// decryption will fail on the server with a padding exception. Change
/// [_oaepDigest] below to match — it's the only place this assumption lives.
class HybridCryptoService {
  static const int rsaKeyBytes = 256; // RSA-2048 → 256-byte modulus
  static const int aesKeyBytes = 32; // AES-256
  static const int gcmIvBytes = 12;
  static const int gcmTagBits = 128;

  pc_api.RSAPublicKey? _cachedPublicKey;
  final cg.AesGcm _aesGcm = cg.AesGcm.with256bits();
  final _secureRandom = _buildSecureRandom();

  static pc.SecureRandom _buildSecureRandom() {
    final secureRandom = pc.FortunaRandom();
    final seedSource = List<int>.generate(32, (_) => DateTime.now().microsecondsSinceEpoch % 256);
    secureRandom.seed(pc.KeyParameter(Uint8List.fromList(seedSource)));
    return secureRandom;
  }

  /// Parses the base64 DER (X.509 SubjectPublicKeyInfo) returned by
  /// GET /api/server-key and caches it in memory for subsequent encrypts.
  // void loadPublicKeyFromBase64(String base64Der) {
  //   _cachedPublicKey = _parseRsaPublicKeyFromX509(base64Der);
  // }
  void loadPublicKeyFromBase64(String base64Der) {
    _cachedPublicKey = _parseRsaPublicKeyFromX509(base64Der);
    // TEMP DEBUG — remove after diagnosing
    // ignore: avoid_print
    print('DEBUG RSA key: bitLength=${_cachedPublicKey!.modulus!.bitLength}, exponent=${_cachedPublicKey!.exponent}');
  }

  bool get hasPublicKey => _cachedPublicKey != null;

  static pc_api.RSAPublicKey _parseRsaPublicKeyFromX509(String base64Der) {
    final bytes = base64Decode(base64Der);
    final asn1Parser = ASN1Parser(bytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

    // SubjectPublicKeyInfo ::= SEQUENCE { algorithm, subjectPublicKey BIT STRING }
    final subjectPublicKeyBitString = topLevelSeq.elements[1] as ASN1BitString;
    final publicKeyAsn1 = ASN1Parser(subjectPublicKeyBitString.contentBytes());
    final pkSeq = publicKeyAsn1.nextObject() as ASN1Sequence;

    final modulus = (pkSeq.elements[0] as ASN1Integer).valueAsBigInteger;
    final exponent = (pkSeq.elements[1] as ASN1Integer).valueAsBigInteger;

    return pc_api.RSAPublicKey(modul us, exponent);
  }

  /// Encrypts [plaintextJson] and returns the base64 string ready to place
  /// directly into `MeshPacket.ciphertext`.
  Future<String> encryptToWireFormat(Map<String, dynamic> plaintextJson) async {
    final publicKey = _cachedPublicKey;
    if (publicKey == null) {
      throw StateError(
        'No cached server public key — call loadPublicKeyFromBase64 while online before composing a payment offline.',
      );
    }

    final plaintextBytes = utf8.encode(jsonEncode(plaintextJson));

    // 1. Fresh AES-256 key + 12-byte IV for this packet only.
    final aesKey = await _aesGcm.newSecretKey();
    final aesKeyBytesList = await aesKey.extractBytes();
    final iv = _randomBytes(gcmIvBytes);

    // 2. AES-256-GCM encrypt.
    final secretBox = await _aesGcm.encrypt(
      plaintextBytes,
      secretKey: aesKey,
      nonce: iv,
    );
    final aesCiphertextAndTag = Uint8List.fromList([...secretBox.cipherText, ...secretBox.mac.bytes]);

    // 3. RSA-OAEP wrap the AES key with the server's public key.
    final wrappedKey = _rsaOaepEncrypt(Uint8List.fromList(aesKeyBytesList), publicKey);
    if (wrappedKey.length != rsaKeyBytes) {
      throw StateError('Unexpected RSA output length: ${wrappedKey.length}, expected $rsaKeyBytes');
    }

    // 4. Concatenate per the documented wire format and base64-encode.
    final combined = Uint8List.fromList([...wrappedKey, ...iv, ...aesCiphertextAndTag]);
    return base64Encode(combined);
  }
  //
  // Uint8List _rsaOaepEncrypt(Uint8List data, pc_api.RSAPublicKey publicKey) {
  //   final digest = pc.SHA256Digest(); // see class doc — swap to SHA1Digest() if backend uses JDK default OAEP
  //   final oaepEncoding = pc.OAEPEncoding.withCustomDigest(() => pc.SHA256Digest(), pc.RSAEngine());
  //   oaepEncoding.init(true, pc.PublicKeyParameter<pc_api.RSAPublicKey>(publicKey));
  //   // ignore: unused_local_variable
  //   final _ = digest;
  //   return oaepEncoding.process(data);
  // }

  //claude try 1
  // Uint8List _rsaOaepEncrypt(Uint8List data, pc_api.RSAPublicKey publicKey) {
  //   final oaepEncoding = pc.OAEPEncoding(pc.RSAEngine());
  //   oaepEncoding.init(true, pc.PublicKeyParameter<pc_api.RSAPublicKey>(publicKey));
  //   return oaepEncoding.process(data);
  // }

  //gpt try 1
  Uint8List _rsaOaepEncrypt(
      Uint8List data,
      pc_api.RSAPublicKey publicKey,
      ) {
    final oaepEncoding = pc.OAEPEncoding.withCustomDigest(
          () => pc.SHA256Digest(),
      pc.RSAEngine(),
    );

    oaepEncoding.init(
      true,
      pc.PublicKeyParameter<pc_api.RSAPublicKey>(publicKey),
    );

    return oaepEncoding.process(data);
  }

  Uint8List _randomBytes(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _secureRandom.nextUint8();
    }
    return bytes;
  }

  /// SHA-256 checksum used for BLE transfer-integrity verification (the
  /// "packet corruption" edge case) — NOT related to the server's
  /// idempotency hash, purely a local chunked-transfer sanity check.
  static Uint8List sha256Of(Uint8List data) {
    final digest = pc.SHA256Digest();
    return digest.process(data);
  }
}

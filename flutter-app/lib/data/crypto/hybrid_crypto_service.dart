import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:asn1lib/asn1lib.dart';
import 'package:cryptography/cryptography.dart' as cg;
import 'package:pointycastle/export.dart' as pc;
import 'package:pointycastle/asymmetric/api.dart' as pc_api;

//SHA-256 fix

class HybridCryptoService {
  static const int rsaKeyBytes = 256;
  static const int aesKeyBytes = 32;
  static const int gcmIvBytes = 12;
  static const int gcmTagBits = 128;

  pc_api.RSAPublicKey? _cachedPublicKey;
  final cg.AesGcm _aesGcm = cg.AesGcm.with256bits();
  final _secureRandom = _buildSecureRandom();

  static pc.SecureRandom _buildSecureRandom() {
    final secureRandom = pc.FortunaRandom();
    final random = math.Random.secure();
    final seedSource = List<int>.generate(32, (_) => random.nextInt(256));
    secureRandom.seed(pc.KeyParameter(Uint8List.fromList(seedSource)));
    return secureRandom;
  }

  void loadPublicKeyFromBase64(String base64Der) {
    _cachedPublicKey = _parseRsaPublicKeyFromX509(base64Der);
  }

  bool get hasPublicKey => _cachedPublicKey != null;

  static pc_api.RSAPublicKey _parseRsaPublicKeyFromX509(String base64Der) {
    final bytes = base64Decode(base64Der);
    final asn1Parser = ASN1Parser(bytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

    final subjectPublicKeyBitString = topLevelSeq.elements[1] as ASN1BitString;
    final publicKeyAsn1 = ASN1Parser(subjectPublicKeyBitString.contentBytes());
    final pkSeq = publicKeyAsn1.nextObject() as ASN1Sequence;

    final modulus = (pkSeq.elements[0] as ASN1Integer).valueAsBigInteger;
    final exponent = (pkSeq.elements[1] as ASN1Integer).valueAsBigInteger;

    return pc_api.RSAPublicKey(modulus, exponent);
  }

  Future<String> encryptToWireFormat(Map<String, dynamic> plaintextJson) async {
    final publicKey = _cachedPublicKey;
    if (publicKey == null) {
      throw StateError(
        'No cached server public key — call loadPublicKeyFromBase64 while online before composing a payment offline.',
      );
    }

    final plaintextBytes = utf8.encode(jsonEncode(plaintextJson));

    final aesKey = await _aesGcm.newSecretKey();
    final aesKeyBytesList = await aesKey.extractBytes();
    final iv = _randomBytes(gcmIvBytes);

    final secretBox = await _aesGcm.encrypt(
      plaintextBytes,
      secretKey: aesKey,
      nonce: iv,
    );
    final aesCiphertextAndTag = Uint8List.fromList([...secretBox.cipherText, ...secretBox.mac.bytes]);

    final wrappedKey = _rsaOaepEncrypt(Uint8List.fromList(aesKeyBytesList), publicKey);
    if (wrappedKey.length != rsaKeyBytes) {
      throw StateError('Unexpected RSA output length: ${wrappedKey.length}, expected $rsaKeyBytes');
    }

    final combined = Uint8List.fromList([...wrappedKey, ...iv, ...aesCiphertextAndTag]);
    return base64Encode(combined);
  }

  Uint8List _rsaOaepEncrypt(Uint8List data, pc_api.RSAPublicKey publicKey) {
    // SHA-256-based OAEP — matches the backend's HybridCryptoService.java
    // exactly: RSA_TRANSFORMATION = "RSA/ECB/OAEPWithSHA-256AndMGF1Padding".
    // (This was briefly SHA-1 during an earlier debugging round against a
    // DIFFERENT, older backend — that backend is gone now, replaced by the
    // one you built yourself, which explicitly uses SHA-256. Leaving this
    // on SHA-1 would silently break every online payment against the
    // current backend.)
    final oaepEncoding = pc.OAEPEncoding.withCustomDigest(() => pc.SHA256Digest(), pc.RSAEngine());
    oaepEncoding.init(true, pc.PublicKeyParameter<pc_api.RSAPublicKey>(publicKey));
    return oaepEncoding.process(data);
  }

  Uint8List _randomBytes(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _secureRandom.nextUint8();
    }
    return bytes;
  }

  static Uint8List sha256Of(Uint8List data) {
    final digest = pc.SHA256Digest();
    return digest.process(data);
  }
}
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:asn1lib/asn1lib.dart';
import 'package:cryptography/cryptography.dart' as cg;
import 'package:pointycastle/export.dart' as pc;
import 'package:pointycastle/asymmetric/api.dart' as pc_api;
import '../../domain/entities/mesh_packet.dart';

class HybridCryptoService {
  static const int rsaKeyBytes = 256;
  static const int aesKeyBytes = 32;
  static const int gcmIvBytes = 12;
  static const int gcmTagBits = 128;

  pc_api.RSAPublicKey? _cachedPublicKey;
  String? _cachedPublicKeyBase64;
  String? _cachedPublicKeySha256;
  final cg.AesGcm _aesGcm = cg.AesGcm.with256bits();
  final _secureRandom = _buildSecureRandom();

  static pc.SecureRandom _buildSecureRandom() {
    final secureRandom = pc.FortunaRandom();
    final random = math.Random.secure();
    final seedSource = List<int>.generate(32, (_) => random.nextInt(256));
    secureRandom.seed(pc.KeyParameter(Uint8List.fromList(seedSource)));
    return secureRandom;
  }

  static String sha256HexOfBytes(Uint8List data) {
    final digest = pc.SHA256Digest().process(data);
    return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String sha256HexOfUtf8(String text) =>
      sha256HexOfBytes(Uint8List.fromList(utf8.encode(text)));

  static String computeSpkiSha256(String base64Der) {
    final bytes = Uint8List.fromList(base64Decode(base64Der));
    return sha256HexOfBytes(bytes);
  }

  void loadPublicKeyFromBase64(String base64Der, {String? expectedSha256}) {
    final actualSha = computeSpkiSha256(base64Der);
    if (expectedSha256 != null && expectedSha256.isNotEmpty && actualSha != expectedSha256) {
      throw StateError('Server RSA public key pin mismatch! Expected $expectedSha256, got $actualSha');
    }
    _cachedPublicKey = _parseRsaPublicKeyFromX509(base64Der);
    _cachedPublicKeyBase64 = base64Der;
    _cachedPublicKeySha256 = actualSha;
  }

  bool get hasPublicKey => _cachedPublicKey != null;
  String? get cachedPublicKeyBase64 => _cachedPublicKeyBase64;
  String? get cachedPublicKeySha256 => _cachedPublicKeySha256;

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
      throw StateError('No pinned server public key cached yet.');
    }
    final plaintextBytes = utf8.encode(jsonEncode(plaintextJson));
    final aesKey = await _aesGcm.newSecretKey();
    final aesKeyBytesList = await aesKey.extractBytes();
    final iv = _randomBytes(gcmIvBytes);

    final secretBox = await _aesGcm.encrypt(plaintextBytes, secretKey: aesKey, nonce: iv);
    final aesCiphertextAndTag = Uint8List.fromList([...secretBox.cipherText, ...secretBox.mac.bytes]);
    final wrappedKey = _rsaOaepEncrypt(Uint8List.fromList(aesKeyBytesList), publicKey);
    if (wrappedKey.length != rsaKeyBytes) {
      throw StateError('Unexpected RSA output length: ${wrappedKey.length}');
    }
    final combined = Uint8List.fromList([...wrappedKey, ...iv, ...aesCiphertextAndTag]);
    return base64Encode(combined);
  }

  bool verifyRsaSignature(String canonicalUtf8, String signatureBase64) {
    final publicKey = _cachedPublicKey;
    if (publicKey == null) return false;
    try {
      final signer = pc.RSASigner(pc.SHA256Digest(), '0609608648016503040201');
      signer.init(false, pc.PublicKeyParameter<pc_api.RSAPublicKey>(publicKey));
      final msg = Uint8List.fromList(utf8.encode(canonicalUtf8));
      final sig = pc.RSASignature(Uint8List.fromList(base64Decode(signatureBase64)));
      return signer.verifySignature(msg, sig);
    } catch (_) {
      return false;
    }
  }

  bool verifySignedReceipt(SignedReceipt receipt) =>
      verifyRsaSignature(receipt.canonicalPayload, receipt.receiptSignature);

  bool verifyKeyCert(SignedKeyCert cert) {
    if (DateTime.now().millisecondsSinceEpoch > cert.expiresAt) return false;
    return verifyRsaSignature(cert.canonicalPayload, cert.certSignature);
  }

  /// Verifies an ECDSA P-256 SHA256withECDSA DER signature against an X.509 SPKI Base64 public key.
  bool verifyEcP256Signature(String canonicalUtf8, String sigBase64, String ecPubKeyBase64) {
    try {
      final der = Uint8List.fromList(base64Decode(ecPubKeyBase64));
      final seq = ASN1Parser(der).nextObject() as ASN1Sequence;
      final bitStr = seq.elements[1] as ASN1BitString;
      final rawPoint = Uint8List.fromList(bitStr.contentBytes());

      final curveParams = pc.ECCurve_secp256r1();
      final q = curveParams.curve.decodePoint(rawPoint);
      final pubKey = pc.ECPublicKey(q, curveParams);

      final sigBytes = Uint8List.fromList(base64Decode(sigBase64));
      final sigSeq = ASN1Parser(sigBytes).nextObject() as ASN1Sequence;
      final r = (sigSeq.elements[0] as ASN1Integer).valueAsBigInteger;
      final s = (sigSeq.elements[1] as ASN1Integer).valueAsBigInteger;

      final signer = pc.ECDSASigner(pc.SHA256Digest());
      signer.init(false, pc.PublicKeyParameter<pc.ECPublicKey>(pubKey));
      final msg = Uint8List.fromList(utf8.encode(canonicalUtf8));
      return signer.verifySignature(msg, pc.ECSignature(r, s));
    } catch (_) {
      return false;
    }
  }

  Uint8List _rsaOaepEncrypt(Uint8List data, pc_api.RSAPublicKey publicKey) {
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

  static Uint8List sha256Of(Uint8List data) => pc.SHA256Digest().process(data);
}

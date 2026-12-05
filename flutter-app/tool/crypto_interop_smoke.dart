import 'dart:math';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:upi_mesh_app/data/crypto/hybrid_crypto_service.dart';

/// Exercises the real Flutter-client encryption and Spring Boot decryption path.
/// Start the backend first, then run:
/// `dart run tool/crypto_interop_smoke.dart [base-url]`
Future<void> main(List<String> arguments) async {
  final baseUrl = arguments.isEmpty ? 'http://127.0.0.1:8081' : arguments.first;
  final dio = Dio(BaseOptions(baseUrl: baseUrl));
  final random = Random.secure();
  final now = DateTime.now().millisecondsSinceEpoch;
  final nonce = '$now-${random.nextInt(1 << 32)}';

  final keyResponse = await dio.get<Map<String, dynamic>>('/api/server-key');
  final publicKey = keyResponse.data?['publicKey'];
  if (publicKey is! String || publicKey.isEmpty) {
    throw StateError('Backend returned no RSA public key.');
  }

  final crypto = HybridCryptoService()..loadPublicKeyFromBase64(publicKey);
  final ciphertext = await crypto.encryptToWireFormat({
    'sender': 'alice@demo',
    'receiver': 'bob@demo',
    'amount': 0.01,
    'nonce': nonce,
    'signedAt': now,
    'remarks': 'Dart to Spring crypto interoperability check',
  });

  final response = await dio.post<Map<String, dynamic>>(
    '/api/bridge/ingest',
    data: {
      'packetId': nonce,
      'ttl': 5,
      'createdAt': now,
      'ciphertext': ciphertext,
    },
    options: Options(headers: {
      'X-Bridge-Node-Id': 'crypto-interop-smoke-test',
      'X-Hop-Count': '0',
    }),
  );

  final outcome = response.data?['outcome'];
  if (outcome != 'SETTLED') {
    throw StateError(
        'Backend did not decrypt and settle the Dart packet: ${response.data}');
  }

  stdout.writeln(
      'Dart encryption was decrypted and settled by Spring Boot (${response.data}).');
}

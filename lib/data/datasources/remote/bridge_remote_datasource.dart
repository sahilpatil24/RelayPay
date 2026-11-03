import 'package:dio/dio.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../domain/entities/mesh_packet.dart';

class BridgeRemoteDataSource {
  final DioClient _client;
  BridgeRemoteDataSource(this._client);

  /// GET /api/server-key — base64 RSA public key, cached locally so packets
  /// can be composed/encrypted even while fully offline.
  Future<String> fetchServerPublicKey() async {
    final response = await _client.dio.get(ApiConstants.serverKey);
    final data = response.data;
    // Backend may return either a raw string or {"publicKey": "..."} —
    // handle both since the exact response shape isn't specified in the README.
    if (data is String) return data;
    if (data is Map && data['publicKey'] != null) return data['publicKey'] as String;
    throw const FormatException('Unexpected /api/server-key response shape');
  }

  Future<BridgeIngestResult> ingestPacket(
    MeshPacket packet, {
    required String bridgeNodeId,
    int hopCount = 0,
  }) async {
    final response = await _client.dio.post(
      ApiConstants.bridgeIngest,
      data: packet.toWireJson(),
      options: Options(
        headers: {
          'X-Bridge-Node-Id': bridgeNodeId,
          'X-Hop-Count': hopCount.toString(),
        },
      ),
    );
    return BridgeIngestResult.fromJson(response.data as Map<String, dynamic>);
  }
}

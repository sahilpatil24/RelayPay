import 'package:dio/dio.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../domain/entities/mesh_packet.dart';

class BridgeRemoteDataSource {
  final DioClient _client;
  BridgeRemoteDataSource(this._client);

  Future<String> fetchServerPublicKey() async {
    final response = await _client.dio.get(ApiConstants.serverKey);
    final data = response.data;
    if (data is String) return data;
    if (data is Map && data['publicKey'] != null) return data['publicKey'] as String;
    throw const FormatException('Unexpected /api/server-key response shape');
  }

  Future<BridgeIngestResult> ingestPacket(
    MeshPacket packet, {
    required String bridgeNodeId,
    String route = 'internet',
  }) async {
    final response = await _client.dio.post(
      ApiConstants.bridgeIngest,
      data: packet.toWireJson(),
      options: Options(
        headers: {
          'X-Bridge-Node-Id': bridgeNodeId,
          'X-Hop-Count': packet.hopCount.toString(),
          'X-Delivery-Route': route,
        },
      ),
    );
    return BridgeIngestResult.fromJson(response.data as Map<String, dynamic>);
  }

  Future<BridgeIngestResult?> fetchReceipt(String txId) async {
    final response = await _client.dio.get(ApiConstants.transactionReceipt(txId));
    if (response.statusCode == 202) return null;
    return BridgeIngestResult.fromJson(response.data as Map<String, dynamic>);
  }
}

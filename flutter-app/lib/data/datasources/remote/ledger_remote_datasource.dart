import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../domain/entities/mesh_packet.dart';

class LedgerRemoteDataSource {
  final DioClient _client;
  LedgerRemoteDataSource(this._client);

  Future<List<dynamic>> fetchAccounts() async {
    final response = await _client.dio.get(ApiConstants.accounts);
    return response.data as List<dynamic>;
  }

  Future<List<dynamic>> fetchTransactions() async {
    final response = await _client.dio.get(ApiConstants.transactions);
    return response.data as List<dynamic>;
  }

  Future<List<Map<String, dynamic>>> syncTransactions() async {
    final response = await _client.dio.get(ApiConstants.transactionsSync);
    return (response.data as List<dynamic>).cast<Map<String, dynamic>>();
  }

  Future<OfflineWalletStatus> fetchOfflineWalletStatus() async {
    final response = await _client.dio.get(ApiConstants.offlineWalletStatus);
    return OfflineWalletStatus.fromJson(response.data as Map<String, dynamic>);
  }

  Future<OfflineWalletStatus> lockOfflineWallet(double amount, {int? ttlSeconds}) async {
    final response = await _client.dio.post(
      ApiConstants.offlineWalletLock,
      data: {
        'amount': amount,
        if (ttlSeconds != null) 'ttlSeconds': ttlSeconds,
      },
    );
    return OfflineWalletStatus.fromJson(response.data as Map<String, dynamic>);
  }

  Future<OfflineWalletStatus> releaseOfflineWallet() async {
    final response = await _client.dio.post(ApiConstants.offlineWalletRelease);
    return OfflineWalletStatus.fromJson(response.data as Map<String, dynamic>);
  }
}

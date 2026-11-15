import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';

class LedgerRemoteDataSource {
  final DioClient _client;
  LedgerRemoteDataSource(this._client);

  /// GET /api/accounts returns every account's balance — filtered
  /// client-side to the current user, since there's no per-user endpoint
  /// yet (this is a small demo backend; a real one would scope this
  /// server-side and require the bearer token to match).
  Future<List<dynamic>> fetchAccounts() async {
    final response = await _client.dio.get(ApiConstants.accounts);
    return response.data as List<dynamic>;
  }

  Future<List<dynamic>> fetchTransactions() async {
    final response = await _client.dio.get(ApiConstants.transactions);
    return response.data as List<dynamic>;
  }
}
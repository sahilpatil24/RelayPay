import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';

class UserRemoteDataSource {
  final DioClient _client;
  UserRemoteDataSource(this._client);

  Future<List<dynamic>> fetchUsers({String? search}) async {
    final response = await _client.dio.get(
      ApiConstants.users,
      queryParameters: (search != null && search.isNotEmpty) ? {'search': search} : null,
    );
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> fetchUserByUpiId(String upiId) async {
    final response = await _client.dio.get(ApiConstants.userByUpiId(upiId));
    return response.data as Map<String, dynamic>;
  }
}

import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../domain/entities/mesh_packet.dart';

class AuthRemoteDataSource {
  final DioClient _client;
  AuthRemoteDataSource(this._client);

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String mobile,
    required String upiId,
    required String password,
  }) async {
    final response = await _client.dio.post(
      ApiConstants.register,
      data: {
        'name': name,
        'email': email,
        'mobile': mobile,
        'upiId': upiId,
        'password': password,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> login({required String upiId, required String password}) async {
    final response = await _client.dio.post(
      ApiConstants.login,
      data: {'upiId': upiId, 'password': password},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<SignedKeyCert> registerDeviceKey(String publicKeyBase64) async {
    final response = await _client.dio.post(
      ApiConstants.deviceKey,
      data: {'publicKeyBase64': publicKeyBase64},
    );
    return SignedKeyCert.fromJson(response.data as Map<String, dynamic>);
  }
}

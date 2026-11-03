import 'package:dio/dio.dart';
import '../constants/app_constants.dart';
import '../utils/result.dart';

class DioClient {
  final Dio dio;
  String? _authToken;

  DioClient()
      : dio = Dio(
          BaseOptions(
            baseUrl: ApiConstants.baseUrl,
            connectTimeout: ApiConstants.connectTimeout,
            receiveTimeout: ApiConstants.receiveTimeout,
            headers: {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_authToken != null) {
            options.headers['Authorization'] = 'Bearer $_authToken';
          }
          handler.next(options);
        },
      ),
    );
  }

  void setAuthToken(String? token) => _authToken = token;

  /// Maps Dio exceptions to the app's [AppFailure] taxonomy so repositories
  /// don't need to know about Dio at all.
  AppFailure mapError(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return AppFailure(FailureType.connectionTimeout, 'The request timed out.', cause: error);
        case DioExceptionType.connectionError:
          return AppFailure(FailureType.noInternet, 'No internet connection.', cause: error);
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode ?? 0;
          final body = error.response?.data;
          final serverMessage = (body is Map && body['error'] != null) ? body['error'].toString() : null;
          if (status == 401) {
            return AppFailure(FailureType.invalidCredentials, serverMessage ?? 'Invalid credentials.', cause: error);
          }
          if (status == 404) {
            return AppFailure(FailureType.notFound, serverMessage ?? 'Not found.', cause: error);
          }
          if (status == 409) {
            return AppFailure(FailureType.conflict, serverMessage ?? 'Already exists.', cause: error);
          }
          return AppFailure(FailureType.serverError, serverMessage ?? 'Server error ($status).', cause: error);
        default:
          return AppFailure(FailureType.unknown, error.message ?? 'Unknown network error.', cause: error);
      }
    }
    return AppFailure(FailureType.unknown, error.toString(), cause: error);
  }
}

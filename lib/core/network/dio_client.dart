import 'package:connectivity_plus/connectivity_plus.dart';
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

  String get baseUrl => dio.options.baseUrl;

  /// Lets the server address be changed at runtime (Settings screen) instead
  /// of only via --dart-define at build time — see the login-screen gear
  /// icon. Important on a real device, where 10.0.2.2 (emulator-only) is
  /// never reachable.
  void setBaseUrl(String url) => dio.options.baseUrl = url;

  /// Maps Dio exceptions to the app's [AppFailure] taxonomy. Async because a
  /// connection error is ambiguous — it can mean "this device has no
  /// internet" OR "this device is online but can't reach the configured
  /// server address" — and those need different, honest messages instead of
  /// both being reported as "no internet."
  Future<AppFailure> mapError(Object error) async {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return AppFailure(
            FailureType.connectionTimeout,
            'The server at "$baseUrl" didn\'t respond in time. Check that the backend is running and reachable, '
            'and that the server address is correct (Settings on the login screen).',
            cause: error,
          );
        case DioExceptionType.connectionError:
          final results = await Connectivity().checkConnectivity();
          final deviceHasNetwork = !results.contains(ConnectivityResult.none);
          if (!deviceHasNetwork) {
            return AppFailure(FailureType.noInternet, 'This device has no internet or Wi-Fi connection.', cause: error);
          }
          return AppFailure(
            FailureType.noInternet,
            'Can\'t reach the server at "$baseUrl". Make sure your phone and the backend are on the same '
            'network, the backend is running, and the address is correct (Settings on the login screen).',
            cause: error,
          );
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

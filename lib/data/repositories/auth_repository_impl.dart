import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/local/auth_local_datasource.dart';
import '../datasources/remote/auth_remote_datasource.dart';
import '../local/dummy_users.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;
  final DioClient _dioClient;

  AuthRepositoryImpl(this._remote, this._local, this._dioClient);

  @override
  Future<Result<AppUser>> register({
    required String name,
    required String email,
    required String mobile,
    required String upiId,
    required String password,
  }) async {
    try {
      final json = await _remote.register(
        name: name,
        email: email,
        mobile: mobile,
        upiId: upiId,
        password: password,
      );
      return Result.success(AppUser.fromJson(json));
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<Session>> login({required String upiId, required String password}) async {
    // Demo accounts — see DummyUsers doc comment. No network call for these,
    // so login works even with no backend running at all.
    if (DummyUsers.matches(upiId: upiId, password: password)) {
      final session = Session(
        user: DummyUsers.findByUpiId(upiId)!,
        token: 'dummy-token-$upiId',
      );
      await _local.saveSession(session);
      _dioClient.setAuthToken(session.token);
      return Result.success(session);
    }

    try {
      final json = await _remote.login(upiId: upiId, password: password);
      final session = Session(
        user: AppUser(
          upiId: json['upiId'] as String,
          name: json['name'] as String,
          email: json['email'] as String,
          mobile: json['mobile'] as String,
        ),
        token: json['token'] as String,
      );
      await _local.saveSession(session);
      _dioClient.setAuthToken(session.token);
      return Result.success(session);
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Session?> restoreSession() async {
    final session = _local.readSession();
    if (session != null) {
      _dioClient.setAuthToken(session.token);
    }
    return session;
  }

  @override
  Future<void> logout() async {
    await _local.clearSession();
    _dioClient.setAuthToken(null);
  }
}
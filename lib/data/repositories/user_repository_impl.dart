import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/remote/user_remote_datasource.dart';
import '../local/dummy_users.dart';

class UserRepositoryImpl implements UserRepository {
  final UserRemoteDataSource _remote;
  final DioClient _dioClient;

  UserRepositoryImpl(this._remote, this._dioClient);

  @override
  Future<Result<List<AppUser>>> fetchUsers({String? search}) async {
    try {
      final list = await _remote.fetchUsers(search: search);
      return Result.success(
        list.map((e) => AppUser.fromJson(e as Map<String, dynamic>)).toList(),
      );
    } catch (e) {
      // Backend not reachable yet — fall back to the demo accounts so the
      // Users tab and payment flow are still usable. Remove this fallback
      // once /api/users is live; see DummyUsers doc comment.
      return Result.success(DummyUsers.search(search ?? ''));
    }
  }

  @override
  Future<Result<AppUser>> fetchUserByUpiId(String upiId) async {
    try {
      final json = await _remote.fetchUserByUpiId(upiId);
      return Result.success(AppUser.fromJson(json));
    } catch (e) {
      final dummy = DummyUsers.findByUpiId(upiId);
      if (dummy != null) return Result.success(dummy);
      return Result.failure(await _dioClient.mapError(e));
    }
  }
}
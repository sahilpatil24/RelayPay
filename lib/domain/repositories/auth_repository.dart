import '../../core/utils/result.dart';
import '../entities/app_user.dart';

abstract class AuthRepository {
  Future<Result<AppUser>> register({
    required String name,
    required String email,
    required String mobile,
    required String upiId,
    required String password,
  });

  Future<Result<Session>> login({
    required String upiId,
    required String password,
  });

  /// Restores a previously persisted session on app restart (edge case: app restart).
  Future<Session?> restoreSession();

  Future<void> logout();
}

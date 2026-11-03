import '../../core/utils/result.dart';
import '../entities/app_user.dart';

abstract class UserRepository {
  Future<Result<List<AppUser>>> fetchUsers({String? search});
  Future<Result<AppUser>> fetchUserByUpiId(String upiId);
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
// import '../../core/utils/result.dart';
import '../../domain/entities/app_user.dart';
import 'core_providers.dart';

class UsersState {
  final List<AppUser> users;
  final bool isLoading;
  final String? errorMessage;
  final String query;

  const UsersState({this.users = const [], this.isLoading = false, this.errorMessage, this.query = ''});

  UsersState copyWith({List<AppUser>? users, bool? isLoading, String? errorMessage, String? query, bool clearError = false}) {
    return UsersState(
      users: users ?? this.users,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      query: query ?? this.query,
    );
  }
}

class UsersController extends StateNotifier<UsersState> {
  final Ref _ref;
  UsersController(this._ref) : super(const UsersState()) {
    search('');
  }

  Future<void> search(String query) async {
    state = state.copyWith(isLoading: true, query: query, clearError: true);
    final result = await _ref.read(userRepositoryProvider).fetchUsers(search: query);
    result.when(
      success: (users) => state = state.copyWith(users: users, isLoading: false),
      failure: (f) => state = state.copyWith(isLoading: false, errorMessage: f.message),
    );
  }

  Future<void> refresh() => search(state.query);
}

final usersControllerProvider = StateNotifierProvider<UsersController, UsersState>((ref) => UsersController(ref));

import 'package:flutter_riverpod/flutter_riverpod.dart';
// import '../../core/utils/result.dart';
import '../../domain/entities/app_user.dart';
import 'core_providers.dart';

class AuthState {
  final Session? session;
  final bool isLoading;
  final String? errorMessage;
  final bool restoring; // true while checking for a persisted session at app start

  const AuthState({this.session, this.isLoading = false, this.errorMessage, this.restoring = true});

  bool get isLoggedIn => session != null;

  AuthState copyWith({Session? session, bool? isLoading, String? errorMessage, bool? restoring, bool clearError = false}) {
    return AuthState(
      session: session ?? this.session,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      restoring: restoring ?? this.restoring,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  final Ref _ref;
  AuthController(this._ref) : super(const AuthState()) {
    _restore();
  }

  Future<void> _restore() async {
    final session = await _ref.read(authRepositoryProvider).restoreSession();
    state = state.copyWith(session: session, restoring: false);
    if (session != null) {
      // Best-effort priming — doesn't block UI, doesn't surface errors.
      _ref.read(packetRepositoryImplProvider).primePublicKeyCache();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String mobile,
    required String upiId,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _ref.read(authRepositoryProvider).register(
          name: name,
          email: email,
          mobile: mobile,
          upiId: upiId,
          password: password,
        );
    return result.when(
      success: (_) {
        state = state.copyWith(isLoading: false, clearError: true);
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<bool> login({required String upiId, required String password}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _ref.read(authRepositoryProvider).login(upiId: upiId, password: password);
    return result.when(
      success: (session) {
        state = state.copyWith(session: session, isLoading: false, clearError: true);
        _ref.read(packetRepositoryImplProvider).primePublicKeyCache();
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<void> logout() async {
    await _ref.read(authRepositoryProvider).logout();
    state = const AuthState(restoring: false);
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) => AuthController(ref));

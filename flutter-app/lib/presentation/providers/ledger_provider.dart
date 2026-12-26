import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/ledger_transaction.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

enum AccountLockState { locked, verifying, unlocked }

class AccountLedgerState {
  final AccountLockState lockState;
  final String? errorMessage;
  final double? balance;
  final List<LedgerTransaction> transactions;

  const AccountLedgerState({
    this.lockState = AccountLockState.locked,
    this.errorMessage,
    this.balance,
    this.transactions = const [],
  });

  AccountLedgerState copyWith({
    AccountLockState? lockState,
    String? errorMessage,
    double? balance,
    List<LedgerTransaction>? transactions,
    bool clearError = false,
  }) {
    return AccountLedgerState(
      lockState: lockState ?? this.lockState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      balance: balance ?? this.balance,
      transactions: transactions ?? this.transactions,
    );
  }
}

class AccountLedgerController extends StateNotifier<AccountLedgerState> {
  final Ref _ref;
  AccountLedgerController(this._ref) : super(const AccountLedgerState());

  /// Re-verifies the current user's password (same login endpoint used to
  /// sign in) before revealing balance/transaction history — a lightweight
  /// step-up check so a phone left unlocked doesn't expose this by default.
  Future<void> unlock(String password) async {
    final user = _ref.read(authControllerProvider).session?.user;
    if (user == null) return;

    state = state.copyWith(lockState: AccountLockState.verifying, clearError: true);

    final ledger = _ref.read(ledgerRepositoryProvider);
    final verifyResult = await ledger.verifyPassword(user.upiId, password);

    final verified = verifyResult.when(
      success: (_) => true,
      failure: (f) {
        state = state.copyWith(lockState: AccountLockState.locked, errorMessage: 'Incorrect password.');
        return false;
      },
    );
    if (!verified) return;

    final balanceResult = await ledger.fetchBalance(user.upiId);
    final transactionsResult = await ledger.fetchTransactionsFor(user.upiId);

    final balance = balanceResult.when(success: (b) => b, failure: (_) => null);
    final transactions = transactionsResult.when(success: (t) => t, failure: (_) => <LedgerTransaction>[]);

    if (balance == null) {
      state = state.copyWith(
        lockState: AccountLockState.locked,
        errorMessage: balanceResult.when(success: (_) => null, failure: (f) => f.message),
      );
      return;
    }

    state = AccountLedgerState(
      lockState: AccountLockState.unlocked,
      balance: balance,
      transactions: transactions,
    );
  }

  /// Re-locks the view — call this on navigating away, so balance/history
  /// don't stay visible indefinitely just because they were checked once.
  void lock() => state = const AccountLedgerState();
}

final accountLedgerControllerProvider =
    StateNotifierProvider.autoDispose<AccountLedgerController, AccountLedgerState>(
  (ref) => AccountLedgerController(ref),
);

final syncedTransactionsProvider = FutureProvider<List<LedgerTransaction>>((ref) async {
  final user = ref.watch(authControllerProvider).session?.user;
  if (user == null) return [];
  final res = await ref.read(ledgerRepositoryProvider).fetchTransactionsFor(user.upiId);
  return res.when(success: (list) => list, failure: (_) => []);
});
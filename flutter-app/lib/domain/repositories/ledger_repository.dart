import '../../core/utils/result.dart';
import '../entities/ledger_transaction.dart';

abstract class LedgerRepository {
  /// Verifies the given password against the account, re-using the same
  /// login endpoint as sign-in. Returns success only if the password is
  /// correct for the CURRENTLY logged-in user's upiId.
  Future<Result<void>> verifyPassword(String upiId, String password);

  Future<Result<double>> fetchBalance(String upiId);

  Future<Result<List<LedgerTransaction>>> fetchTransactionsFor(String upiId);
}
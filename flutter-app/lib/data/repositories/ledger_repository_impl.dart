import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/ledger_transaction.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../datasources/remote/ledger_remote_datasource.dart';

class LedgerRepositoryImpl implements LedgerRepository {
  final LedgerRemoteDataSource _remote;
  final AuthRepository _authRepository;
  final DioClient _dioClient;

  LedgerRepositoryImpl(this._remote, this._authRepository, this._dioClient);

  @override
  Future<Result<void>> verifyPassword(String upiId, String password) async {
    // Deliberately reuses the real login endpoint rather than storing or
    // comparing the password locally — the backend is the only place that
    // actually knows the password hash, so it's the only place that can
    // correctly verify it. This does silently issue (and store) a new
    // session token as a side effect, which is harmless: it's the same
    // already-logged-in user re-proving their password, not a new login.
    final result = await _authRepository.login(upiId: upiId, password: password);
    return result.when(
      success: (_) => Result.success(null),
      failure: (f) => Result.failure(f),
    );
  }

  @override
  Future<Result<double>> fetchBalance(String upiId) async {
    try {
      final accounts = await _remote.fetchAccounts();
      final mine = accounts.cast<Map<String, dynamic>>().firstWhere(
            (a) => a['upiId'] == upiId,
            orElse: () => <String, dynamic>{},
          );
      if (mine.isEmpty) {
        return Result.failure(const AppFailure(FailureType.notFound, 'Account not found on the server.'));
      }
      return Result.success((mine['balance'] as num).toDouble());
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<List<LedgerTransaction>>> fetchTransactionsFor(String upiId) async {
    try {
      final all = await _remote.fetchTransactions();
      final mine = all
          .cast<Map<String, dynamic>>()
          .map(LedgerTransaction.fromJson)
          .where((t) => t.senderUpiId == upiId || t.receiverUpiId == upiId)
          .toList()
        ..sort((a, b) => b.settledAt.compareTo(a.settledAt));
      return Result.success(mine);
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }
}
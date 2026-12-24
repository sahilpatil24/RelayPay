import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/ledger_transaction.dart';
import '../../domain/entities/mesh_packet.dart';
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
      final synced = await _remote.syncTransactions();
      final list = synced.map(LedgerTransaction.fromSyncJson).toList()
        ..sort((a, b) => b.settledAt.compareTo(a.settledAt));
      return Result.success(list);
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<OfflineWalletStatus>> fetchOfflineWalletStatus() async {
    try {
      return Result.success(await _remote.fetchOfflineWalletStatus());
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<OfflineWalletStatus>> lockOfflineWallet(double amount, {int? ttlSeconds}) async {
    try {
      return Result.success(await _remote.lockOfflineWallet(amount, ttlSeconds: ttlSeconds));
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<OfflineWalletStatus>> releaseOfflineWallet() async {
    try {
      return Result.success(await _remote.releaseOfflineWallet());
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }
}

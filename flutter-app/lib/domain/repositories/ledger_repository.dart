import '../../core/utils/result.dart';
import '../entities/ledger_transaction.dart';
import '../entities/mesh_packet.dart';

abstract class LedgerRepository {
  Future<Result<void>> verifyPassword(String upiId, String password);
  Future<Result<double>> fetchBalance(String upiId);
  Future<Result<List<LedgerTransaction>>> fetchTransactionsFor(String upiId);
  Future<Result<OfflineWalletStatus>> fetchOfflineWalletStatus();
  Future<Result<OfflineWalletStatus>> lockOfflineWallet(double amount, {int? ttlSeconds});
  Future<Result<OfflineWalletStatus>> releaseOfflineWallet();
}

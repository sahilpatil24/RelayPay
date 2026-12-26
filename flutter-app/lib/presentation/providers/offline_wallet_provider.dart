import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../data/local/hive_boxes.dart';
import '../../domain/entities/mesh_packet.dart';
import 'core_providers.dart';
import 'dashboard_provider.dart';

class OfflineWalletController extends StateNotifier<AsyncValue<OfflineWalletStatus?>> {
  final Ref _ref;
  OfflineWalletController(this._ref) : super(const AsyncValue.loading()) {
    _loadCached();
  }

  void _loadCached() {
    final raw = HiveBoxes.settings.get('offline_wallet_status') as String?;
    if (raw != null) {
      try {
        state = AsyncValue.data(
          OfflineWalletStatus.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
        return;
      } catch (_) {}
    }
    state = const AsyncValue.data(null);
  }

  Future<void> _saveCache(OfflineWalletStatus status) async {
    await HiveBoxes.settings.put(
      'offline_wallet_status',
      jsonEncode({
        'balance': status.balance,
        'offlineLockedBalance': status.offlineLockedBalance,
        'offlineLockExpiresAt': status.offlineLockExpiresAt,
        'maxOfflineCap': status.maxOfflineCap,
        'clockSkewMarginSeconds': status.clockSkewMarginSeconds,
        'canRelease': status.canRelease,
        'releaseAllowedAt': status.releaseAllowedAt,
      }),
    );
  }

  Future<void> refresh() async {
    final res = await _ref.read(ledgerRepositoryProvider).fetchOfflineWalletStatus();
    res.when(
      success: (s) {
        _saveCache(s);
        state = AsyncValue.data(s);
      },
      failure: (_) {},
    );
  }

  Future<String?> lock(double amount, {int? ttlSeconds}) async {
    final res = await _ref.read(ledgerRepositoryProvider).lockOfflineWallet(amount, ttlSeconds: ttlSeconds);
    return res.when(
      success: (s) {
        _saveCache(s);
        state = AsyncValue.data(s);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> release() async {
    final res = await _ref.read(ledgerRepositoryProvider).releaseOfflineWallet();
    return res.when(
      success: (s) {
        _saveCache(s);
        state = AsyncValue.data(s);
        return null;
      },
      failure: (f) => f.message,
    );
  }
}

final offlineWalletProvider =
    StateNotifierProvider<OfflineWalletController, AsyncValue<OfflineWalletStatus?>>(
  (ref) => OfflineWalletController(ref),
);

/// Remaining offline spendable balance = locked - sum of pending SENT OFFLINE_WALLET packets.
final availableOfflineSpendProvider = Provider<double>((ref) {
  final wallet = ref.watch(offlineWalletProvider).valueOrNull;
  if (wallet == null) return 0.0;
  final now = DateTime.now().millisecondsSinceEpoch;
  if (wallet.offlineLockExpiresAt == null || wallet.offlineLockExpiresAt! <= now) {
    return 0.0;
  }
  final packets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
  final pendingOffline = packets
      .where((p) =>
          p.direction == PacketDirection.sent &&
          p.fundingSource == FundingSource.offlineWallet &&
          p.status == PacketStatus.pending &&
          !p.isExpired)
      .fold<double>(0.0, (sum, p) => sum + (p.localAmount ?? 0.0));
  final remaining = wallet.offlineLockedBalance - pendingOffline;
  return remaining < 0 ? 0.0 : remaining;
});

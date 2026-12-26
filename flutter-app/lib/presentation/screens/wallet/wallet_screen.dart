import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/offline_wallet_provider.dart';
import '../../widgets/relay_components.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  final _amountController = TextEditingController(text: '200');
  bool _busy = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(offlineWalletProvider.notifier).refresh());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final walletAsync = ref.watch(offlineWalletProvider);
    final availableOffline = ref.watch(availableOfflineSpendProvider);
    final wallet = walletAsync.valueOrNull;

    final now = DateTime.now().millisecondsSinceEpoch;
    final releaseAt = wallet?.releaseAllowedAt;
    final remainingSec = releaseAt == null ? 0 : ((releaseAt - now) / 1000).ceil().clamp(0, 999999);
    final canRelease = wallet != null && wallet.offlineLockedBalance > 0 && remainingSec == 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Wallet'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(offlineWalletProvider.notifier).refresh(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const SimulatedMoneyBanner(),
          const SizedBox(height: AppSpacing.lg),
          if (wallet == null)
            const SkeletonLoader(height: 140)
          else ...[
            RelayCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Online Balance (Simulated)', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    '₹${wallet.balance.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontSize: 32,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const Divider(height: AppSpacing.xxl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Offline Locked', style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        '₹${wallet.offlineLockedBalance.toStringAsFixed(2)} / ₹${wallet.maxOfflineCap.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.meshTeal,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  LinearProgressIndicator(
                    value: (wallet.offlineLockedBalance / wallet.maxOfflineCap).clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Available to spend offline (after pending): ₹${availableOffline.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            RelayCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lock Funds for Offline Use', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Default expiry: 1 hour + ${wallet.clockSkewMarginSeconds ~/ 60} min clock-skew margin before unspent release.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Amount to lock'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RelayButton(
                    label: 'Lock into Offline Wallet',
                    icon: Icons.lock_outline,
                    loading: _busy,
                    onPressed: () async {
                      final amt = double.tryParse(_amountController.text) ?? 0;
                      if (amt <= 0) return;
                      setState(() => _busy = true);
                      final err = await ref.read(offlineWalletProvider.notifier).lock(amt);
                      setState(() => _busy = false);
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            RelayCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Release Unspent Funds', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    wallet.offlineLockedBalance <= 0
                        ? 'No funds currently locked.'
                        : canRelease
                            ? 'All packets from this lock have expired. Ready to release.'
                            : 'Locked until expiry + skew margin (${remainingSec ~/ 60}m ${remainingSec % 60}s remaining).',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RelayButton(
                    label: 'Release Unspent Funds',
                    icon: Icons.lock_open_rounded,
                    outlined: true,
                    loading: _busy,
                    onPressed: canRelease
                        ? () async {
                            setState(() => _busy = true);
                            final err = await ref.read(offlineWalletProvider.notifier).release();
                            setState(() => _busy = false);
                            if (err != null && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                            }
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

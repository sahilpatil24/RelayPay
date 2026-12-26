import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/offline_wallet_provider.dart';
import '../../widgets/relay_components.dart';
import '../gateway/gateway_screen.dart';
import '../permissions/permissions_screen.dart';
import '../qr/qr_scanner_screen.dart';
import '../settings/settings_screen.dart';
import '../users/users_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(offlineReadinessControllerProvider).refreshStatus();
      ref.read(offlineWalletProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final user = ref.watch(authControllerProvider).session?.user;
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? false;
    final serviceRunning = ref.watch(foregroundServiceRunningProvider).valueOrNull ?? false;
    final pendingCount = ref.watch(pendingPacketsCountProvider);
    final availableOffline = ref.watch(availableOfflineSpendProvider);
    final readiness = ref.watch(offlineReadinessProvider);
    final peersCount = (ref.watch(nearbyPeersProvider).valueOrNull ?? []).length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Relay Pay'),
            if (user != null)
              Text(user.upiId, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Permissions',
            icon: const Icon(Icons.verified_user_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PermissionsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(offlineWalletProvider.notifier).refresh();
          await ref.read(packetRepositoryImplProvider).uploadAllPending();
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const SimulatedMoneyBanner(),
            const SizedBox(height: AppSpacing.md),
            RelayCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Offline Wallet Spendable', style: Theme.of(context).textTheme.bodyMedium),
                      StatusPill(
                        label: isOnline ? 'Online' : 'Offline',
                        color: isOnline ? c.success : c.pendingAmber,
                        icon: isOnline ? Icons.wifi : Icons.wifi_off,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '₹${availableOffline.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontSize: 34,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      StatusPill(
                        label: serviceRunning ? 'Mesh Service On' : 'Mesh Service Off',
                        color: serviceRunning ? c.meshTeal : c.danger,
                        icon: Icons.bluetooth_searching,
                      ),
                      StatusPill(
                        label: '$peersCount Nearby',
                        color: c.primary,
                        icon: Icons.radar,
                      ),
                      if (pendingCount > 0)
                        StatusPill(
                          label: '$pendingCount Pending',
                          color: c.pendingAmber,
                          icon: Icons.hourglass_top,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (readiness != OfflineReadiness.ready)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: RelayCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Prepare Device for Offline Payments', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Pin the bank RSA public key and register your Android Keystore ECDSA key while online.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      RelayButton(
                        label: readiness == OfflineReadiness.checking ? 'Preparing...' : 'Prepare Offline Keys',
                        loading: readiness == OfflineReadiness.checking,
                        onPressed: () => ref.read(offlineReadinessControllerProvider).prepareNow(),
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.qr_code_scanner_rounded,
                    label: 'Scan QR',
                    color: c.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.send_rounded,
                    label: 'Pay Contact',
                    color: c.meshTeal,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const UsersScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.sms_outlined,
                    label: 'Gateway Mode',
                    color: c.pendingAmber,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const GatewayScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.sync_rounded,
                    label: 'Sync & Relay',
                    color: c.success,
                    onTap: () => ref.read(packetRepositoryImplProvider).uploadAllPending(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return RelayCard(
      onTap: onTap,
      child: Column(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/repositories/ble_transport.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../payment/receive_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Reflect actual offline-readiness status immediately on open, rather
    // than leaving the card showing "unknown" until the user taps something.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(offlineReadinessControllerProvider).refreshStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bleState = ref.watch(bleAdapterStateProvider);
    final isOnline = ref.watch(isOnlineProvider);
    final connectedDeviceId = ref.watch(connectedDeviceIdProvider);
    final pendingCount = ref.watch(pendingPacketsCountProvider);
    final user = ref.watch(authControllerProvider).session?.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(packetsStreamProvider);
          ref.read(offlineReadinessControllerProvider).refreshStatus();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text('Hi, ${user.name.split(' ').first} 👋', style: Theme.of(context).textTheme.titleLarge),
              ),
            Row(
              children: [
                Expanded(
                  child: _StatusCard(
                    icon: Icons.bluetooth_rounded,
                    label: 'Bluetooth',
                    value: bleState.when(
                      data: (s) => _bleLabel(s),
                      loading: () => 'Checking…',
                      error: (_, __) => 'Unknown',
                    ),
                    color: bleState.maybeWhen(
                      data: (s) => s == BleAdapterState.on ? AppColors.success : AppColors.danger,
                      orElse: () => AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatusCard(
                    icon: Icons.wifi_rounded,
                    label: 'Internet',
                    value: isOnline.when(
                      data: (on) => on ? 'Connected' : 'Offline',
                      loading: () => 'Checking…',
                      error: (_, __) => 'Unknown',
                    ),
                    color: isOnline.maybeWhen(
                      data: (on) => on ? AppColors.success : AppColors.warning,
                      orElse: () => AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatusCard(
                    icon: Icons.smartphone_rounded,
                    label: 'Connected device',
                    value: connectedDeviceId ?? 'None',
                    color: connectedDeviceId != null ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatusCard(
                    icon: Icons.inbox_rounded,
                    label: 'Pending packets',
                    value: '$pendingCount',
                    color: pendingCount > 0 ? AppColors.warning : AppColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildBackendCard(context, ref),
            const SizedBox(height: 12),
            _buildOfflineReadinessCard(context, ref),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Send a payment', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Pick who to pay from the Users tab — the payment amount and '
                      'remarks are entered on the next screen.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.send_rounded),
                        label: const Text('Choose a recipient'),
                        onPressed: () => ref.read(selectedTabIndexProvider.notifier).state = 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ready to receive a payment?', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Keep this screen open nearby so a sender\'s phone can find and connect to you over Bluetooth.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.bluetooth_searching_rounded),
                        label: const Text('Start receiving'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ReceiveScreen()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (pendingCount > 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$pendingCount packet${pendingCount == 1 ? '' : 's'} waiting to upload.',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref.read(packetRepositoryProvider).uploadAllPending(),
                        child: const Text('Retry now'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _bleLabel(BleAdapterState state) {
    switch (state) {
      case BleAdapterState.on:
        return 'On';
      case BleAdapterState.off:
        return 'Off';
      case BleAdapterState.unauthorized:
        return 'Permission needed';
      case BleAdapterState.unsupported:
        return 'Unsupported';
      default:
        return 'Unknown';
    }
  }

  Widget _buildBackendCard(BuildContext context, WidgetRef ref) {
    final result = ref.watch(backendTestResultProvider);
    final testing = ref.watch(backendTestingProvider);
    final baseUrl = ref.watch(dioClientProvider).baseUrl;

    Color statusColor;
    IconData statusIcon;
    String statusText;
    if (result == null) {
      statusColor = AppColors.textSecondary;
      statusIcon = Icons.help_outline_rounded;
      statusText = 'Not checked yet';
    } else if (result.reachable) {
      statusColor = AppColors.success;
      statusIcon = Icons.check_circle_rounded;
      statusText = result.message;
    } else {
      statusColor = AppColors.danger;
      statusIcon = Icons.error_rounded;
      statusText = result.message;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(statusIcon, color: statusColor, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Backend', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(baseUrl, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text(statusText, style: TextStyle(fontSize: 12.5, color: statusColor)),
                ],
              ),
            ),
            TextButton(
              onPressed: testing ? null : () => ref.read(backendTestControllerProvider).check(),
              child: testing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Check'),
            ),
          ],
        ),
      ),
    );
  }

  /// Whether this device has the bank's public key cached, i.e. can create
  /// encrypted payment packets even with zero internet. Added after a real
  /// bug: this used to fail silently on a fresh device that had never
  /// successfully reached the backend while online — offline packet
  /// creation would just fail with no clear way to know why, or to fix it
  /// ahead of time.
  Widget _buildOfflineReadinessCard(BuildContext context, WidgetRef ref) {
    final readiness = ref.watch(offlineReadinessProvider);

    Color statusColor;
    IconData statusIcon;
    String statusText;
    switch (readiness) {
      case OfflineReadiness.ready:
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle_rounded;
        statusText = 'Ready — this device can create payments with zero internet.';
        break;
      case OfflineReadiness.notReady:
        statusColor = AppColors.warning;
        statusIcon = Icons.warning_amber_rounded;
        statusText = 'Not ready yet — connect to the internet once and tap Prepare.';
        break;
      case OfflineReadiness.checking:
        statusColor = AppColors.textSecondary;
        statusIcon = Icons.hourglass_empty_rounded;
        statusText = 'Checking…';
        break;
      case OfflineReadiness.unknown:
        statusColor = AppColors.textSecondary;
        statusIcon = Icons.help_outline_rounded;
        statusText = 'Not checked yet';
        break;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(statusIcon, color: statusColor, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Offline payments', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(statusText, style: TextStyle(fontSize: 12.5, color: statusColor)),
                ],
              ),
            ),
            TextButton(
              onPressed: readiness == OfflineReadiness.checking
                  ? null
                  : () => ref.read(offlineReadinessControllerProvider).prepareNow(),
              child: readiness == OfflineReadiness.checking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Prepare'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatusCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 12),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 2),
            Text(value, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
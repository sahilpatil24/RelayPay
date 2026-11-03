import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/repositories/ble_transport.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../payment/receive_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        onRefresh: () async => ref.invalidate(packetsStreamProvider),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/core_providers.dart';
import '../../widgets/relay_components.dart';

class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  bool _ble = false;
  bool _sms = false;
  bool _notif = false;
  bool _battery = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final perms = ref.read(permissionServiceProvider);
    final native = ref.read(nativeRelayBridgeProvider);
    final ble = await perms.hasBlePermissions();
    final sms = await perms.hasSmsPermissions();
    final notif = await perms.hasNotificationPermission();
    final bat = await native.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() {
        _ble = ble;
        _sms = sms;
        _notif = notif;
        _battery = bat;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final perms = ref.read(permissionServiceProvider);
    final native = ref.read(nativeRelayBridgeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions & Background Setup')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _PermTile(
            title: 'Bluetooth & Nearby Devices',
            subtitle: 'Required for balanced BLE mesh scan, advertising, and GATT relay.',
            granted: _ble,
            onTap: () async {
              await perms.requestBlePermissions();
              await _refresh();
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _PermTile(
            title: 'SMS & Phone State',
            subtitle: 'Required for cellular multipart SMS fallback and Gateway Mode. On Android 13+, enable "Allow restricted settings" in App Info if blocked.',
            granted: _sms,
            onTap: () async {
              await perms.requestSmsPermissions();
              await _refresh();
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _PermTile(
            title: 'Notifications',
            subtitle: 'Shows the persistent Relay Pay Mesh foreground service status.',
            granted: _notif,
            onTap: () async {
              await perms.requestNotificationPermission();
              await _refresh();
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _PermTile(
            title: 'Unrestricted Battery',
            subtitle: 'Prevents Android Doze from killing the background mesh & auto-upload service.',
            granted: _battery,
            onTap: () async {
              await native.requestIgnoreBatteryOptimizations();
              await Future.delayed(const Duration(milliseconds: 500));
              await _refresh();
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          RelayButton(
            label: 'Open Android App Info (Restricted Settings)',
            icon: Icons.settings_applications_outlined,
            outlined: true,
            onPressed: () => native.openAppSettings(),
          ),
        ],
      ),
    );
  }
}

class _PermTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onTap;

  const _PermTile({
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return RelayCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          StatusPill(
            label: granted ? 'Granted' : 'Enable',
            color: granted ? c.success : c.pendingAmber,
            icon: granted ? Icons.check_circle_outline : Icons.arrow_forward,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/local/hive_boxes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/relay_components.dart';
import '../permissions/permissions_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _urlCtrl = TextEditingController();
  final _gwPhoneCtrl = TextEditingController();
  String? _pinnedSha;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = await ref.read(nativeRelayBridgeProvider).getConfig();
    if (mounted) {
      setState(() {
        _urlCtrl.text = (cfg['baseUrl'] as String?) ?? 'http://10.0.2.2:8081';
        _gwPhoneCtrl.text = (cfg['gatewayPhone'] as String?) ?? '';
        _pinnedSha = cfg['pinnedRsaSha256'] as String?;
      });
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _gwPhoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final running = ref.watch(foregroundServiceRunningProvider).valueOrNull ?? false;
    final c = context.relayColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const SimulatedMoneyBanner(),
          const SizedBox(height: AppSpacing.lg),
          RelayCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('System')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).setMode(s.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          RelayCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Backend & Gateway', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(labelText: 'Spring Boot Server URL'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _gwPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'SMS Gateway Phone Number'),
                ),
                const SizedBox(height: AppSpacing.md),
                RelayButton(
                  label: 'Save Configuration',
                  onPressed: () async {
                    final url = _urlCtrl.text.trim();
                    final phone = _gwPhoneCtrl.text.trim();
                    ref.read(dioClientProvider).setBaseUrl(url);
                    await HiveBoxes.settings.put('server_base_url', url);
                    await ref.read(nativeRelayBridgeProvider).setConfig(baseUrl: url, gatewayPhone: phone);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved')));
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
                Text('Security & Background Service', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Pinned Server RSA SHA-256: ${_pinnedSha ?? "Not pinned yet"}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mesh Foreground Service'),
                  subtitle: Text(running ? 'Running (balanced BLE scan + auto-upload)' : 'Stopped'),
                  value: running,
                  onChanged: (v) async {
                    final native = ref.read(nativeRelayBridgeProvider);
                    if (v) {
                      await native.startForegroundService();
                    } else {
                      await native.stopForegroundService();
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                RelayButton(
                  label: 'Permissions & Battery Guide',
                  icon: Icons.security_outlined,
                  outlined: true,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PermissionsScreen()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                RelayButton(
                  label: 'Reset Pinned Server Key',
                  outlined: true,
                  onPressed: () async {
                    await ref.read(packetRepositoryImplProvider).resetPinnedServerKey();
                    await _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          RelayButton(
            label: 'Sign Out',
            icon: Icons.logout,
            outlined: true,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}

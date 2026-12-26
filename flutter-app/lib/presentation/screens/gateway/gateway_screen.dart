import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/relay_components.dart';

class GatewayScreen extends ConsumerStatefulWidget {
  const GatewayScreen({super.key});

  @override
  ConsumerState<GatewayScreen> createState() => _GatewayScreenState();
}

class _GatewayScreenState extends ConsumerState<GatewayScreen> {
  bool _gatewayMode = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = await ref.read(nativeRelayBridgeProvider).getConfig();
    if (mounted) {
      setState(() => _gatewayMode = (cfg['gatewayMode'] as bool?) ?? false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final packets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
    final smsRelayed = packets.where((p) => p.route == DeliveryRoute.sms && p.direction == PacketDirection.relayed).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('SMS Gateway Mode')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          RelayCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable Gateway Mode'),
              subtitle: const Text(
                'Listen for incoming RP1:... multipart SMS packets, upload them to the bank server, and reply with RPR1:... signed receipts.',
              ),
              value: _gatewayMode,
              onChanged: (v) async {
                setState(() => _gatewayMode = v);
                await ref.read(nativeRelayBridgeProvider).setConfig(gatewayMode: v);
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Gateway SMS Queue (${smsRelayed.length})', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (smsRelayed.isEmpty)
            const EmptyStateView(
              icon: Icons.sms_outlined,
              title: 'No SMS packets relayed yet',
              subtitle: 'When another phone sends a payment via SMS to this number, it appears here.',
            )
          else
            ...smsRelayed.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: RelayCard(
                  child: Row(
                    children: [
                      Icon(Icons.sms_rounded, color: c.pendingAmber),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(p.txId, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      ),
                      StatusPill(
                        label: p.status.name.toUpperCase(),
                        color: p.status == PacketStatus.settled ? c.success : c.pendingAmber,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/mesh_packet.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/relay_components.dart';

class MeshRadarScreen extends ConsumerStatefulWidget {
  const MeshRadarScreen({super.key});

  @override
  ConsumerState<MeshRadarScreen> createState() => _MeshRadarScreenState();
}

class _MeshRadarScreenState extends ConsumerState<MeshRadarScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radarCtrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _radarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final peers = ref.watch(nearbyPeersProvider).valueOrNull ?? [];
    final running = ref.watch(foregroundServiceRunningProvider).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesh Radar'),
        actions: [
          IconButton(
            tooltip: 'Relay now',
            icon: const Icon(Icons.sync),
            onPressed: () => ref.read(nativeRelayBridgeProvider).triggerUploadAndRelay(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          RelayCard(
            child: Column(
              children: [
                SizedBox(
                  height: 180,
                  width: 180,
                  child: AnimatedBuilder(
                    animation: _radarCtrl,
                    builder: (_, __) {
                      return CustomPaint(
                        painter: _RadarPainter(
                          progress: _radarCtrl.value,
                          color: running ? c.meshTeal : c.textSecondary,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.bluetooth_searching_rounded, size: 32, color: running ? c.meshTeal : c.textSecondary),
                              const SizedBox(height: 4),
                              Text('${peers.length} nearby', style: Theme.of(context).textTheme.titleMedium),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                StatusPill(
                  label: running ? 'Balanced BLE Scan + GATT Active' : 'Foreground Service Stopped',
                  color: running ? c.meshTeal : c.pendingAmber,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Nearby Relay Pay Devices', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (peers.isEmpty)
            const EmptyStateView(
              icon: Icons.radar_rounded,
              title: 'No Relay Pay nodes in range',
              subtitle: 'Keep Bluetooth on. Nearby phones running Relay Pay appear here automatically.',
            )
          else
            ...peers.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: RelayCard(
                  child: Row(
                    children: [
                      Icon(Icons.smartphone_rounded, color: c.meshTeal),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name, style: Theme.of(context).textTheme.titleMedium),
                            Text(p.deviceId, style: Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      StatusPill(label: '${p.rssi} dBm', color: c.primary),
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

class _RadarPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RadarPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;
    for (var i = 0; i < 3; i++) {
      final t = (progress + i / 3) % 1.0;
      final paint = Paint()
        ..color = color.withValues(alpha: (1.0 - t) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, maxR * t, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.progress != progress || old.color != color;
}

/// Face-to-Face receiver verification view: shows "Payer says ₹X", expiry countdown,
/// and "Payment promised" (never "Paid" until bank receipt arrives).
class FaceToFacePromiseScreen extends StatefulWidget {
  final MeshPacket packet;
  final FaceToFaceClaim claim;
  final bool verified;

  const FaceToFacePromiseScreen({
    super.key,
    required this.packet,
    required this.claim,
    required this.verified,
  });

  @override
  State<FaceToFacePromiseScreen> createState() => _FaceToFacePromiseScreenState();
}

class _FaceToFacePromiseScreenState extends State<FaceToFacePromiseScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final remSec = ((widget.claim.expiresAt - DateTime.now().millisecondsSinceEpoch) / 1000)
        .ceil()
        .clamp(0, 999999);

    return Scaffold(
      appBar: AppBar(title: const Text('Face-to-Face Handover')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SimulatedMoneyBanner(),
            const SizedBox(height: AppSpacing.lg),
            RelayCard(
              child: Column(
                children: [
                  StatusPill(
                    label: widget.verified ? 'Payment promised' : 'Unverified Claim',
                    color: widget.verified ? c.pendingAmber : c.danger,
                    icon: widget.verified ? Icons.handshake_outlined : Icons.warning_amber_rounded,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Payer says ₹${widget.claim.amount}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontSize: 32,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    widget.verified
                        ? 'Server-issued key certificate & payer ECDSA signature verified. Status is "Payment promised" — NOT "Paid" until the bank confirms.'
                        : 'Signature or server key certificate failed verification!',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const Divider(height: AppSpacing.xxl),
                  Text(
                    'Expires in ${remSec ~/ 60}m ${remSec % 60}s',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: remSec == 0 ? c.danger : c.pendingAmber,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SelectableText('txId: ${widget.claim.txId}', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

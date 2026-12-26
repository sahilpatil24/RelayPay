import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/core_providers.dart';
import '../../providers/payment_provider.dart';
import '../../widgets/relay_components.dart';
import 'receipt_screen.dart';

class DeliveryTrackerScreen extends ConsumerWidget {
  const DeliveryTrackerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(paymentControllerProvider);
    final c = context.relayColors;
    final pkt = state.packet;

    return Scaffold(
      appBar: AppBar(title: const Text('Delivery Tracker')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeliveryTrackerWidget(
                stage: state.stage,
                smsSent: state.smsSent,
                blePeersRelayed: state.blePeersRelayed,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (pkt != null)
                RelayCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Transaction ID', style: Theme.of(context).textTheme.bodyMedium),
                          StatusPill(
                            label: state.stage == DeliveryStage.settled
                                ? 'Settled'
                                : state.stage == DeliveryStage.rejected
                                    ? 'Rejected'
                                    : 'Pending',
                            color: state.stage == DeliveryStage.settled
                                ? c.success
                                : state.stage == DeliveryStage.rejected
                                    ? c.danger
                                    : c.pendingAmber,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        pkt.txId,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      ),
                      if (state.errorMessage != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(state.errorMessage!, style: TextStyle(color: c.danger)),
                      ],
                    ],
                  ),
                ),
              const Spacer(),
              if (pkt != null) ...[
                RelayButton(
                  label: 'Show Face-to-Face Promise QR',
                  icon: Icons.qr_code_2_rounded,
                  outlined: true,
                  onPressed: () async {
                    final repo = ref.read(packetRepositoryImplProvider);
                    final cert = repo.getCachedKeyCert();
                    if (cert == null) return;
                    final claim = await repo.createFaceToFaceClaim(
                      packet: pkt,
                      receiverUpiId: pkt.localCounterparty ?? '',
                      amount: pkt.localAmount ?? 0.0,
                    );
                    if (!context.mounted) return;
                    final payload = jsonEncode({
                      'packet': pkt.toWireJson(),
                      'cert': cert.toJson(),
                      'claim': claim.toJson(),
                    });
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Face-to-Face Promise QR'),
                        content: SizedBox(
                          width: 240,
                          height: 260,
                          child: Column(
                            children: [
                              QrImageView(data: payload, size: 210, backgroundColor: Colors.white),
                              const SizedBox(height: 8),
                              const Text(
                                'Receiver verifies your key cert & sees "Payment promised".',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                RelayButton(
                  label: 'View Receipt',
                  icon: Icons.receipt_long_outlined,
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => ReceiptScreen(txId: pkt.txId)),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

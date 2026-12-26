import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/mesh_packet.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/relay_components.dart';

class ReceiptScreen extends ConsumerWidget {
  final String txId;
  const ReceiptScreen({super.key, required this.txId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.relayColors;
    final packets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
    final pkt = packets.where((p) => p.txId == txId).firstOrNull;

    if (pkt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Receipt')),
        body: const EmptyStateView(
          icon: Icons.receipt_long_outlined,
          title: 'Receipt not found',
          subtitle: 'This transaction is not in local storage.',
        ),
      );
    }

    final receipt = pkt.receipt;
    final receiptVerified = receipt != null &&
        ref.read(cryptoServiceProvider).verifySignedReceipt(receipt);

    final Color statusColor = switch (pkt.status) {
      PacketStatus.settled => c.success,
      PacketStatus.rejected => c.danger,
      PacketStatus.expired => c.textSecondary,
      PacketStatus.pending => c.pendingAmber,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Receipt'),
        actions: [
          IconButton(
            tooltip: 'Poll receipt now',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(packetRepositoryImplProvider).pollPendingReceipts(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const SimulatedMoneyBanner(),
          const SizedBox(height: AppSpacing.lg),
          RelayCard(
            child: Column(
              children: [
                StatusPill(
                  label: pkt.status == PacketStatus.pending
                      ? 'Pending Bank Receipt'
                      : pkt.status.name.toUpperCase(),
                  color: statusColor,
                  icon: pkt.status == PacketStatus.settled
                      ? Icons.verified_rounded
                      : pkt.status == PacketStatus.pending
                          ? Icons.hourglass_top_rounded
                          : Icons.error_outline,
                ),
                const SizedBox(height: AppSpacing.md),
                if (pkt.localAmount != null)
                  Text(
                    '₹${pkt.localAmount!.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontSize: 38,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  pkt.status == PacketStatus.pending
                      ? 'Waiting for a server-signed receipt over HTTP, SMS, or BLE.'
                      : receiptVerified
                          ? 'Cryptographically verified by Bank RSA-2048 signature.'
                          : 'Receipt signature could not be verified.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const Divider(height: AppSpacing.xxl),
                _Detail('Transaction ID', pkt.txId),
                _Detail('Direction', pkt.direction.name.toUpperCase()),
                _Detail('Route', pkt.route.name.toUpperCase()),
                _Detail('Hops', '${pkt.hopCount} / ${pkt.maxHops}'),
                _Detail('Created', DateFormat('dd MMM, HH:mm:ss').format(DateTime.fromMillisecondsSinceEpoch(pkt.createdAt))),
                _Detail('Expires', DateFormat('dd MMM, HH:mm:ss').format(DateTime.fromMillisecondsSinceEpoch(pkt.expiresAt))),
                if (pkt.localCounterparty != null) _Detail('Counterparty', pkt.localCounterparty!),
                if (pkt.lastError != null) _Detail('Reason', pkt.lastError!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  final String label;
  final String value;
  const _Detail(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

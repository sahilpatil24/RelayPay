import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../widgets/relay_components.dart';
import '../payment/receipt_screen.dart';

enum HistoryFilter { all, sent, received, relayed }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final myUpi = ref.watch(authControllerProvider).session?.user.upiId ?? '';
    final localPackets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
    final syncedAsync = ref.watch(syncedTransactionsProvider);

    // Merge local Room packets + synced backend transactions (so receivers see incoming amounts)
    final Map<String, _HistoryItem> byTx = {};
    for (final p in localPackets) {
      byTx[p.txId] = _HistoryItem(
        txId: p.txId,
        direction: p.direction,
        route: p.route.name.toUpperCase(),
        time: DateTime.fromMillisecondsSinceEpoch(p.createdAt),
        status: p.status == PacketStatus.pending ? 'Pending' : p.status.name.toUpperCase(),
        statusColor: switch (p.status) {
          PacketStatus.settled => c.success,
          PacketStatus.rejected => c.danger,
          PacketStatus.expired => c.textSecondary,
          PacketStatus.pending => c.pendingAmber,
        },
        amount: p.localAmount,
        counterparty: p.localCounterparty,
        hasLocalPacket: true,
      );
    }

    for (final s in syncedAsync.valueOrNull ?? []) {
      final isSent = s.senderUpiId == myUpi;
      final dir = isSent ? PacketDirection.sent : PacketDirection.received;
      final existing = byTx[s.txId];
      byTx[s.txId] = _HistoryItem(
        txId: s.txId,
        direction: dir,
        route: s.route.toUpperCase(),
        time: s.settledAt,
        status: s.status,
        statusColor: s.status == 'SETTLED' ? c.success : c.danger,
        amount: s.amount,
        counterparty: isSent ? s.receiverUpiId : s.senderUpiId,
        hasLocalPacket: existing?.hasLocalPacket ?? false,
      );
    }

    final items = byTx.values.where((item) {
      return switch (_filter) {
        HistoryFilter.all => true,
        HistoryFilter.sent => item.direction == PacketDirection.sent,
        HistoryFilter.received => item.direction == PacketDirection.received,
        HistoryFilter.relayed => item.direction == PacketDirection.relayed,
      };
    }).toList()
      ..sort((a, b) => b.time.compareTo(a.time));

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Sync transactions',
            icon: const Icon(Icons.sync),
            onPressed: () => ref.invalidate(syncedTransactionsProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: Row(
              children: HistoryFilter.values.map((f) {
                final selected = _filter == f;
                final label = f.name[0].toUpperCase() + f.name.substring(1);
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const EmptyStateView(
                    icon: Icons.history_rounded,
                    title: 'No transactions yet',
                    subtitle: 'Payments you send, receive, or relay over BLE/SMS will appear here.',
                  )
                : RefreshIndicator(
                    onRefresh: () async => ref.invalidate(syncedTransactionsProvider),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                      itemBuilder: (_, i) {
                        final item = items[i];
                        return RelayCard(
                          onTap: item.hasLocalPacket
                              ? () => Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => ReceiptScreen(txId: item.txId)),
                                  )
                              : null,
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: item.statusColor.withValues(alpha: 0.14),
                                child: Icon(
                                  switch (item.direction) {
                                    PacketDirection.sent => Icons.north_east_rounded,
                                    PacketDirection.received => Icons.south_west_rounded,
                                    PacketDirection.relayed => Icons.hub_rounded,
                                  },
                                  color: item.statusColor,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.counterparty ??
                                          '${item.direction.name.toUpperCase()} • ${item.txId.substring(0, 8)}',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.route} • ${DateFormat('dd MMM, HH:mm').format(item.time)}',
                                      style: Theme.of(context).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (item.amount != null)
                                    Text(
                                      '₹${item.amount!.toStringAsFixed(2)}',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                    ),
                                  const SizedBox(height: 4),
                                  StatusPill(label: item.status, color: item.statusColor),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HistoryItem {
  final String txId;
  final PacketDirection direction;
  final String route;
  final DateTime time;
  final String status;
  final Color statusColor;
  final double? amount;
  final String? counterparty;
  final bool hasLocalPacket;

  _HistoryItem({
    required this.txId,
    required this.direction,
    required this.route,
    required this.time,
    required this.status,
    required this.statusColor,
    this.amount,
    this.counterparty,
    required this.hasLocalPacket,
  });
}

import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/mesh_packet.dart';
import '../../providers/core_providers.dart';
import '../../providers/dashboard_provider.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packetsAsync = ref.watch(packetsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction history'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            tooltip: 'Retry pending uploads',
            onPressed: () => ref.read(packetRepositoryProvider).uploadAllPending(),
          ),
        ],
      ),
      body: packetsAsync.when(
        data: (packets) {
          if (packets.isEmpty) {
            return const Center(child: Text('No transactions yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: packets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _PacketTile(packet: packets[index]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load history: $e')),
      ),
    );
  }
}

class _PacketTile extends ConsumerWidget {
  final MeshPacket packet;
  const _PacketTile({required this.packet});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateLabel = DateFormat('MMM d, h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(packet.localCreatedAt),
    );
    final statusColor = AppTheme.statusColor(packet.status.name);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Packet ${packet.packetId.substring(0, 8)}…',
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(packet.status),
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(dateLabel, style: Theme.of(context).textTheme.bodyMedium),
            if (packet.uploadAttempts > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${packet.uploadAttempts} upload attempt${packet.uploadAttempts == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            if (packet.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  packet.lastError!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ),
            if (packet.status == PacketStatus.failed) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    await ref.read(packetRepositoryProvider).updateStatus(packet.packetId, PacketStatus.pending);
                    await ref.read(packetRepositoryProvider).uploadPacket(packet);
                  },
                  child: const Text('Retry'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _statusLabel(PacketStatus status) {
    switch (status) {
      case PacketStatus.pending:
        return 'Pending';
      case PacketStatus.received:
        return 'Received';
      case PacketStatus.uploaded:
        return 'Uploading';
      case PacketStatus.completed:
        return 'Completed';
      case PacketStatus.failed:
        return 'Failed';
    }
  }
}

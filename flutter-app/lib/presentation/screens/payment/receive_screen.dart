import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/result.dart';
import '../../../domain/entities/mesh_packet.dart';
import '../../providers/core_providers.dart';
import '../../widgets/pulsing_icon.dart';

enum _ReceiveState { starting, listening, unavailable, error }

class ReceiveScreen extends ConsumerStatefulWidget {
  const ReceiveScreen({super.key});

  @override
  ConsumerState<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends ConsumerState<ReceiveScreen> {
  _ReceiveState _state = _ReceiveState.starting;
  String? _errorMessage;
  StreamSubscription<MeshPacket>? _sub;
  final List<MeshPacket> _received = [];

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final transport = ref.read(bleTransportProvider);

    if (!await transport.hasRequiredPermissions()) {
      final granted = await transport.requestRequiredPermissions();
      if (!granted) {
        setState(() {
          _state = _ReceiveState.error;
          _errorMessage = 'Bluetooth permissions were denied. Enable them in Settings to receive a payment.';
        });
        return;
      }
    }

    try {
      final stream = transport.startReceiving();
      setState(() => _state = _ReceiveState.listening);
      _sub = stream.listen(
        (packet) async {
          final result = await ref.read(packetRepositoryProvider).storeReceivedPacket(packet);
          result.when(
            success: (stored) {
              setState(() => _received.insert(0, stored));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Packet received and stored.'), backgroundColor: AppColors.success),
                );
              }
            },
            failure: (f) {
              if (mounted && f.type != FailureType.duplicatePacket) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(f.message), backgroundColor: AppColors.danger),
                );
              }
            },
          );
        },
        onError: (Object e) {
          // Now surfaces as a persistent error screen instead of only a
          // transient snackbar — previously, if advertising failed
          // asynchronously (unsupported hardware, Bluetooth off), the UI
          // would keep showing "Waiting for nearby senders…" as if it
          // were working, with only a snackbar flashing by.
          if (!mounted) return;
          setState(() {
            _state = _ReceiveState.error;
            _errorMessage = 'Receive error: $e';
          });
        },
      );
    } catch (e) {
      setState(() {
        _state = _ReceiveState.unavailable;
        _errorMessage = 'Could not start receiving: $e';
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    ref.read(bleTransportProvider).stopReceiving();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receiving')),
      body: SafeArea(
        child: switch (_state) {
          _ReceiveState.starting => const Center(child: CircularProgressIndicator()),
          _ReceiveState.error || _ReceiveState.unavailable => _buildMessage(
              icon: _state == _ReceiveState.error ? Icons.lock_outline : Icons.construction_rounded,
              color: _state == _ReceiveState.error ? AppColors.danger : AppColors.warning,
              message: _errorMessage ?? 'Something went wrong.',
            ),
          _ReceiveState.listening => _buildListening(),
        },
      ),
    );
  }

  Widget _buildMessage({required IconData icon, required Color color, required String message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _buildListening() {
    return Column(
      children: [
        const SizedBox(height: 24),
        const PulsingIcon(icon: Icons.bluetooth_audio_rounded, color: AppColors.success, size: 32),
        const SizedBox(height: 4),
        Text('Waiting for nearby senders…', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Keep this screen open.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 20),
        Expanded(
          child: _received.isEmpty
              ? const Center(child: Text('No packets received yet.'))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _received.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final packet = _received[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.mark_email_read_rounded, color: AppColors.success),
                        title: Text('Packet ${packet.packetId.substring(0, 8)}…'),
                        subtitle: const Text('Stored locally — will upload automatically when online.'),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
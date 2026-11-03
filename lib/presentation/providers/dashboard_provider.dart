import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/repositories/ble_transport.dart';
import 'core_providers.dart';

final bleAdapterStateProvider = StreamProvider<BleAdapterState>((ref) {
  return ref.watch(bleTransportProvider).adapterState;
});

final isOnlineProvider = StreamProvider<bool>((ref) {
  final connectivity = ref.watch(connectivityServiceProvider);
  return connectivity.onStatusChanged;
});

final packetsStreamProvider = StreamProvider<List<MeshPacket>>((ref) {
  return ref.watch(packetRepositoryProvider).watchAllPackets();
});

final pendingPacketsCountProvider = Provider<int>((ref) {
  final packets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
  return packets.where((p) => p.status == PacketStatus.pending || p.status == PacketStatus.received).length;
});

/// Currently-connected BLE peer's device id, if any (surfaced on the
/// dashboard). Set by the payment/transfer flow when a connection succeeds.
final connectedDeviceIdProvider = StateProvider<String?>((ref) => null);

/// Which bottom-nav tab is active. Lets the Dashboard's "Send a payment"
/// button jump straight to the Users tab instead of leaving Payment
/// undiscoverable.
final selectedTabIndexProvider = StateProvider<int>((ref) => 0);

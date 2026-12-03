import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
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

/// Result of the last manual "Check backend" tap on the Dashboard. Null
/// means "not checked yet this session" — distinct from a failed check.
final backendTestResultProvider = StateProvider<ConnectionTestResult?>((ref) => null);

final backendTestingProvider = StateProvider<bool>((ref) => false);

class BackendTestController {
  final Ref _ref;
  BackendTestController(this._ref);

  Future<void> check() async {
    _ref.read(backendTestingProvider.notifier).state = true;
    final result = await _ref.read(dioClientProvider).testConnection();
    _ref.read(backendTestResultProvider.notifier).state = result;
    _ref.read(backendTestingProvider.notifier).state = false;
  }
}

final backendTestControllerProvider = Provider((ref) => BackendTestController(ref));

enum OfflineReadiness { unknown, checking, ready, notReady }

final offlineReadinessProvider = StateProvider<OfflineReadiness>((ref) => OfflineReadiness.unknown);

class OfflineReadinessController {
  final Ref _ref;
  OfflineReadinessController(this._ref);

  /// Checks current status without attempting a fetch — call this on
  /// Dashboard open so the card reflects reality immediately.
  void refreshStatus() {
    final ready = _ref.read(packetRepositoryImplProvider).isReadyForOfflinePayments;
    _ref.read(offlineReadinessProvider.notifier).state = ready ? OfflineReadiness.ready : OfflineReadiness.notReady;
  }

  /// Explicitly fetches and caches the bank's public key — call this while
  /// online, e.g. after switching to a new device or a fresh install, so
  /// offline packet creation works later without any surprise failures.
  Future<void> prepareNow() async {
    _ref.read(offlineReadinessProvider.notifier).state = OfflineReadiness.checking;
    final success = await _ref.read(packetRepositoryImplProvider).primePublicKeyCache();
    _ref.read(offlineReadinessProvider.notifier).state =
        success ? OfflineReadiness.ready : OfflineReadiness.notReady;
  }
}

final offlineReadinessControllerProvider = Provider((ref) => OfflineReadinessController(ref));
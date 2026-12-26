import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../data/native/native_relay_bridge.dart';
import '../../domain/entities/mesh_packet.dart';
import 'core_providers.dart';

final isOnlineProvider = StreamProvider<bool>((ref) {
  return ref.watch(connectivityServiceProvider).onStatusChanged;
});

final packetsStreamProvider = StreamProvider<List<MeshPacket>>((ref) {
  return ref.watch(packetRepositoryProvider).watchAllPackets();
});

final pendingPacketsCountProvider = Provider<int>((ref) {
  final packets = ref.watch(packetsStreamProvider).valueOrNull ?? [];
  return packets.where((p) => p.status == PacketStatus.pending).length;
});

final nearbyPeersProvider = StreamProvider<List<NearbyBlePeer>>((ref) async* {
  final native = ref.watch(nativeRelayBridgeProvider);
  yield await native.getNearbyPeers();
  await for (final _ in native.events) {
    yield await native.getNearbyPeers();
  }
});

final foregroundServiceRunningProvider = StreamProvider<bool>((ref) async* {
  final native = ref.watch(nativeRelayBridgeProvider);
  yield await native.isServiceRunning();
  await for (final ev in native.events) {
    if (ev['type'] == 'service_state') {
      yield (ev['running'] as bool?) ?? false;
    }
  }
});

final selectedTabIndexProvider = StateProvider<int>((ref) => 0);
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

  void refreshStatus() {
    final ready = _ref.read(packetRepositoryImplProvider).isReadyForOfflinePayments;
    _ref.read(offlineReadinessProvider.notifier).state =
        ready ? OfflineReadiness.ready : OfflineReadiness.notReady;
  }

  Future<void> prepareNow() async {
    _ref.read(offlineReadinessProvider.notifier).state = OfflineReadiness.checking;
    final success = await _ref.read(packetRepositoryImplProvider).primePublicKeyAndCert();
    _ref.read(offlineReadinessProvider.notifier).state =
        success ? OfflineReadiness.ready : OfflineReadiness.notReady;
  }
}

final offlineReadinessControllerProvider = Provider((ref) => OfflineReadinessController(ref));

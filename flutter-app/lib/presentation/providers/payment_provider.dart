// import 'dart:async';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import '../../core/utils/result.dart';
// import '../../domain/entities/mesh_packet.dart';
// import '../../domain/repositories/ble_transport.dart';
// import 'core_providers.dart';
// import 'dashboard_provider.dart';
//
// enum PaymentStep { idle, checkingPermissions, creatingPacket, scanning, connecting, sending, success, error }
//
// class PaymentState {
//   final PaymentStep step;
//   final String? errorMessage;
//   final MeshPacket? packet;
//   final List<DiscoveredPeer> discoveredPeers;
//
//   const PaymentState({
//     this.step = PaymentStep.idle,
//     this.errorMessage,
//     this.packet,
//     this.discoveredPeers = const [],
//   });
//
//   PaymentState copyWith({
//     PaymentStep? step,
//     String? errorMessage,
//     MeshPacket? packet,
//     List<DiscoveredPeer>? discoveredPeers,
//     bool clearError = false,
//   }) {
//     return PaymentState(
//       step: step ?? this.step,
//       errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
//       packet: packet ?? this.packet,
//       discoveredPeers: discoveredPeers ?? this.discoveredPeers,
//     );
//   }
// }
//
// class PaymentController extends StateNotifier<PaymentState> {
//   final Ref _ref;
//   StreamSubscription<DiscoveredPeer>? _scanSub;
//
//   PaymentController(this._ref) : super(const PaymentState());
//
//   void _startScanning() {
//     _scanSub?.cancel();
//     final seen = <String>{};
//     _scanSub = _ref.read(bleTransportProvider).scanForPeers().listen(
//       (peer) {
//         if (seen.add(peer.deviceId)) {
//           state = state.copyWith(discoveredPeers: [...state.discoveredPeers, peer]);
//         }
//       },
//       onError: (_) {
//         // Scan errors (e.g. Bluetooth turned off mid-scan) surface via
//         // bleAdapterStateProvider on the dashboard — no need to duplicate here.
//       },
//     );
//   }
//
//   void stopScanning() {
//     _scanSub?.cancel();
//     _scanSub = null;
//   }
//
//   @override
//   void dispose() {
//     _scanSub?.cancel();
//     super.dispose();
//   }
//
//   Future<void> startPayment({
//     required String senderUpiId,
//     required String receiverUpiId,
//     required double amount,
//     String? remarks,
//   }) async {
//     state = state.copyWith(step: PaymentStep.checkingPermissions, clearError: true);
//
//     final transport = _ref.read(bleTransportProvider);
//
//     if (!await transport.hasRequiredPermissions()) {
//       final granted = await transport.requestRequiredPermissions();
//       if (!granted) {
//         state = state.copyWith(
//           step: PaymentStep.error,
//           errorMessage: 'Bluetooth permissions were denied. Enable them in Settings to send a payment.',
//         );
//         return;
//       }
//     }
//
//     state = state.copyWith(step: PaymentStep.creatingPacket);
//     final createResult = await _ref.read(packetRepositoryProvider).createEncryptedPacket(
//           senderUpiId: senderUpiId,
//           receiverUpiId: receiverUpiId,
//           amount: amount,
//           remarks: remarks,
//         );
//
//     final packet = createResult.when(
//       success: (p) => p,
//       failure: (f) {
//         state = state.copyWith(step: PaymentStep.error, errorMessage: f.message);
//         return null;
//       },
//     );
//     if (packet == null) return;
//
//     state = state.copyWith(step: PaymentStep.scanning, packet: packet, discoveredPeers: []);
//     _startScanning();
//   }
//
//   Future<void> sendToPeer(DiscoveredPeer peer) async {
//     final packet = state.packet;
//     if (packet == null) return;
//
//     stopScanning();
//     state = state.copyWith(step: PaymentStep.connecting);
//     final transport = _ref.read(bleTransportProvider);
//
//     // connectionStateFor establishes the connection as a side effect of
//     // subscribing; we wait briefly for a "connected" event before writing.
//     final connected = await transport.connectionStateFor(peer.deviceId).firstWhere(
//           (s) => s == BlePeerConnectionState.connected || s == BlePeerConnectionState.failed,
//           orElse: () => BlePeerConnectionState.failed,
//         );
//
//     if (connected != BlePeerConnectionState.connected) {
//       state = state.copyWith(
//         step: PaymentStep.error,
//         errorMessage: 'Could not connect to ${peer.name ?? peer.deviceId}. The device may be out of range or turned off Bluetooth.',
//       );
//       return;
//     }
//
//     _ref.read(connectedDeviceIdProvider.notifier).state = peer.deviceId;
//     state = state.copyWith(step: PaymentStep.sending);
//
//     final sendResult = await transport.sendPacket(deviceId: peer.deviceId, packet: packet);
//     sendResult.when(
//       success: (_) => state = state.copyWith(step: PaymentStep.success),
//       failure: (f) => state = state.copyWith(step: PaymentStep.error, errorMessage: f.message),
//     );
//   }
//
//   void reset() {
//     stopScanning();
//     state = const PaymentState();
//   }
// }
//
// final paymentControllerProvider =
//     StateNotifierProvider.autoDispose<PaymentController, PaymentState>((ref) => PaymentController(ref));

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/repositories/ble_transport.dart';
import 'core_providers.dart';
import 'dashboard_provider.dart';

enum PaymentStep {
  idle,
  checkingPermissions,
  creatingPacket,
  uploadingDirectly, // sender is online — skip the mesh entirely
  scanning,
  connecting,
  sending,
  success,
  error,
}

class PaymentState {
  final PaymentStep step;
  final String? errorMessage;
  final MeshPacket? packet;
  final List<DiscoveredPeer> discoveredPeers;

  const PaymentState({
    this.step = PaymentStep.idle,
    this.errorMessage,
    this.packet,
    this.discoveredPeers = const [],
  });

  PaymentState copyWith({
    PaymentStep? step,
    String? errorMessage,
    MeshPacket? packet,
    List<DiscoveredPeer>? discoveredPeers,
    bool clearError = false,
  }) {
    return PaymentState(
      step: step ?? this.step,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      packet: packet ?? this.packet,
      discoveredPeers: discoveredPeers ?? this.discoveredPeers,
    );
  }
}

class PaymentController extends StateNotifier<PaymentState> {
  final Ref _ref;
  StreamSubscription<DiscoveredPeer>? _scanSub;

  PaymentController(this._ref) : super(const PaymentState());

  void _startScanning() {
    _scanSub?.cancel();
    final seen = <String>{};
    _scanSub = _ref.read(bleTransportProvider).scanForPeers().listen(
          (peer) {
        if (seen.add(peer.deviceId)) {
          state = state.copyWith(discoveredPeers: [...state.discoveredPeers, peer]);
        }
      },
      onError: (_) {},
    );
  }

  void stopScanning() {
    _scanSub?.cancel();
    _scanSub = null;
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    super.dispose();
  }

  Future<void> startPayment({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    String? remarks,
  }) async {
    state = state.copyWith(step: PaymentStep.checkingPermissions, clearError: true);

    // If the sender is already online, there's no reason to relay through
    // the mesh at all — go straight to the backend, same as any normal
    // UPI app. The mesh is a fallback for when this ISN'T possible, not
    // the default path.
    final isOnline = await _ref.read(connectivityServiceProvider).isOnline;

    state = state.copyWith(step: PaymentStep.creatingPacket);
    final createResult = await _ref.read(packetRepositoryProvider).createEncryptedPacket(
      senderUpiId: senderUpiId,
      receiverUpiId: receiverUpiId,
      amount: amount,
      remarks: remarks,
    );

    final packet = createResult.when(
      success: (p) => p,
      failure: (f) {
        state = state.copyWith(step: PaymentStep.error, errorMessage: f.message);
        return null;
      },
    );
    if (packet == null) return;

    if (isOnline) {
      state = state.copyWith(step: PaymentStep.uploadingDirectly, packet: packet);
      final uploadResult = await _ref.read(packetRepositoryProvider).uploadPacket(packet);
      uploadResult.when(
        success: (result) {
          if (result.isInvalid) {
            state = state.copyWith(
              step: PaymentStep.error,
              errorMessage: result.reason ?? 'The bank rejected this payment.',
            );
          } else {
            state = state.copyWith(step: PaymentStep.success);
          }
        },
        failure: (f) {
          // Direct upload failed (e.g. connectivity dropped mid-flight) —
          // fall back to the mesh rather than losing the payment entirely.
          state = state.copyWith(step: PaymentStep.scanning, discoveredPeers: []);
          _startScanning();
        },
      );
      return;
    }

    // Offline — fall back to the Bluetooth mesh.
    final transport = _ref.read(bleTransportProvider);
    if (!await transport.hasRequiredPermissions()) {
      final granted = await transport.requestRequiredPermissions();
      if (!granted) {
        state = state.copyWith(
          step: PaymentStep.error,
          errorMessage: 'Bluetooth permissions were denied. Enable them in Settings to send a payment.',
        );
        return;
      }
    }

    state = state.copyWith(step: PaymentStep.scanning, packet: packet, discoveredPeers: []);
    _startScanning();
  }

  Future<void> sendToPeer(DiscoveredPeer peer) async {
    final packet = state.packet;
    if (packet == null) return;

    stopScanning();
    state = state.copyWith(step: PaymentStep.connecting);
    final transport = _ref.read(bleTransportProvider);

    final connected = await transport.connectionStateFor(peer.deviceId).firstWhere(
          (s) => s == BlePeerConnectionState.connected || s == BlePeerConnectionState.failed,
      orElse: () => BlePeerConnectionState.failed,
    );

    if (connected != BlePeerConnectionState.connected) {
      state = state.copyWith(
        step: PaymentStep.error,
        errorMessage: 'Could not connect to ${peer.name ?? peer.deviceId}. The device may be out of range or turned off Bluetooth.',
      );
      return;
    }

    _ref.read(connectedDeviceIdProvider.notifier).state = peer.deviceId;
    state = state.copyWith(step: PaymentStep.sending);

    final sendResult = await transport.sendPacket(deviceId: peer.deviceId, packet: packet);
    sendResult.when(
      success: (_) => state = state.copyWith(step: PaymentStep.success),
      failure: (f) => state = state.copyWith(step: PaymentStep.error, errorMessage: f.message),
    );
  }

  void reset() {
    stopScanning();
    state = const PaymentState();
  }
}

final paymentControllerProvider =
StateNotifierProvider.autoDispose<PaymentController, PaymentState>((ref) => PaymentController(ref));
import '../../core/utils/result.dart';
import '../entities/mesh_packet.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/result.dart';
import '../entities/mesh_packet.dart';

enum BleAdapterState { unknown, off, turningOn, on, turningOff, unauthorized, unsupported }

enum BlePeerConnectionState { disconnected, connecting, connected, timedOut, failed }

class DiscoveredPeer {
  final String deviceId;
  final String? name;
  final int rssi;

  const DiscoveredPeer({required this.deviceId, this.name, required this.rssi});
}

/// Combines the Central role (scan + connect + write — used to SEND a packet)
/// and the Peripheral role (advertise + GATT server — used to RECEIVE a packet)
/// behind one interface so the rest of the app doesn't care which underlying
/// plugin backs which half. See [BleTransportImpl] for why two plugins are used.
abstract class BleTransport {
  Stream<BleAdapterState> get adapterState;

  Future<bool> hasRequiredPermissions();

  /// Requests Bluetooth + location (Android <12) permissions. Returns false if
  /// the user denied — caller should show the "permission denied" edge-case UI.
  Future<bool> requestRequiredPermissions();

  // --- Sender / Central role ---

  Stream<DiscoveredPeer> scanForPeers();

  Future<void> stopScan();

  Stream<BlePeerConnectionState> connectionStateFor(String deviceId);

  /// Sends one [MeshPacket] to [deviceId] over the app's custom GATT
  /// characteristic, chunked per [BleProtocolConstants.chunkPayloadSize].
  /// Returns failure with [FailureType.deviceDisconnected],
  /// [FailureType.connectionTimeout], or [FailureType.uploadFailed] as appropriate.
  Future<Result<void>> sendPacket({
    required String deviceId,
    required MeshPacket packet,
  });

  // --- Receiver / Peripheral role ---

  /// Starts advertising this device and listening for inbound packets.
  /// Emits a validated [MeshPacket] each time a transfer completes and its
  /// checksum verifies; corrupted transfers are dropped (never emitted) and
  /// logged internally as [FailureType.packetCorrupted].
  Stream<MeshPacket> startReceiving();

  Future<void> stopReceiving();
}

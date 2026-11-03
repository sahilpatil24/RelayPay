import 'dart:async';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart' hide Result;
import '../../core/constants/app_constants.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/repositories/ble_transport.dart';
import 'ble_protocol.dart';


/// NOTE ON PACKAGE VERSIONS: flutter_reactive_ble and flutter_ble_peripheral
/// both change their public API between versions faster than most plugins.
/// The Central-role code below (scanning/connecting/writing via
/// FlutterReactiveBle) is the part I'm most confident matches the pubspec
/// version pinned (5.3.1). The Peripheral-role section (GATT server /
/// advertising) is the highest-risk part of this whole app to get exactly
/// right against your installed plugin version — check
/// `flutter_ble_peripheral`'s current README for the exact
/// BleService/BleCharacteristic/onWriteRequest API before relying on it, and
/// treat that section as a first draft to verify against the real package,
/// not a guarantee.
class BleTransportImpl implements BleTransport {
  final FlutterReactiveBle _ble = FlutterReactiveBle();
  final PermissionService _permissionService;

  final _uuidService = Uuid.parse(BleProtocolConstants.serviceUuid);
  final _uuidTransferChar = Uuid.parse(BleProtocolConstants.transferCharacteristicUuid);
  final _uuidAckChar = Uuid.parse(BleProtocolConstants.ackCharacteristicUuid);

  StreamSubscription<ConnectionStateUpdate>? _connectionSub;
  final _reassembler = BleFrameReassembler();
  final _receivedController = StreamController<MeshPacket>.broadcast();

  BleTransportImpl(this._permissionService);

  @override
  Stream<BleAdapterState> get adapterState => _ble.statusStream.map(_mapStatus);

  BleAdapterState _mapStatus(BleStatus status) {
    switch (status) {
      case BleStatus.ready:
        return BleAdapterState.on;
      case BleStatus.poweredOff:
        return BleAdapterState.off;
      case BleStatus.unauthorized:
        return BleAdapterState.unauthorized;
      case BleStatus.unsupported:
        return BleAdapterState.unsupported;
      case BleStatus.locationServicesDisabled:
        return BleAdapterState.off; // treated as "can't scan" from the app's POV
      default:
        return BleAdapterState.unknown;
    }
  }

  @override
  Future<bool> hasRequiredPermissions() => _permissionService.hasAllPermissions();

  @override
  Future<bool> requestRequiredPermissions() => _permissionService.requestAll();

  // --- Central / Sender role ---

  @override
  Stream<DiscoveredPeer> scanForPeers() {
    return _ble.scanForDevices(withServices: [_uuidService], scanMode: ScanMode.lowLatency).map(
          (device) => DiscoveredPeer(deviceId: device.id, name: device.name, rssi: device.rssi),
        );
  }

  @override
  Future<void> stopScan() async {
    // flutter_reactive_ble stops scanning automatically when the
    // scanForDevices() stream subscription is cancelled by the caller.
  }

  @override
  Stream<BlePeerConnectionState> connectionStateFor(String deviceId) {
    final controller = StreamController<BlePeerConnectionState>.broadcast();
    controller.add(BlePeerConnectionState.connecting);

    _connectionSub = _ble
        .connectToDevice(id: deviceId, connectionTimeout: BleProtocolConstants.connectionTimeout)
        .listen(
      (update) {
        switch (update.connectionState) {
          case DeviceConnectionState.connecting:
            controller.add(BlePeerConnectionState.connecting);
            break;
          case DeviceConnectionState.connected:
            controller.add(BlePeerConnectionState.connected);
            break;
          case DeviceConnectionState.disconnecting:
          case DeviceConnectionState.disconnected:
            controller.add(BlePeerConnectionState.disconnected);
            break;
        }
      },
      onError: (Object e) {
        controller.add(BlePeerConnectionState.failed);
      },
    );

    return controller.stream;
  }

  @override
  Future<Result<void>> sendPacket({required String deviceId, required MeshPacket packet}) async {
    final transferChar = QualifiedCharacteristic(
      serviceId: _uuidService,
      characteristicId: _uuidTransferChar,
      deviceId: deviceId,
    );
    final ackChar = QualifiedCharacteristic(
      serviceId: _uuidService,
      characteristicId: _uuidAckChar,
      deviceId: deviceId,
    );

    try {
      final frames = BleFrame.framesFor(packet);

      // Listen for the peer's ACK/NACK before we start writing, so we don't
      // miss a fast reply.
      final ackCompleter = Completer<bool>();
      final ackSub = _ble.subscribeToCharacteristic(ackChar).listen((data) {
        if (data.isEmpty || ackCompleter.isCompleted) return;
        final type = data[0];
        if (type == BleFrame.typeAck) {
          ackCompleter.complete(true);
        } else if (type == BleFrame.typeNack) {
          ackCompleter.complete(false);
        }
      });

      for (final frame in frames) {
        await _ble
            .writeCharacteristicWithResponse(transferChar, value: frame)
            .timeout(BleProtocolConstants.transferTimeout);
      }

      final delivered = await ackCompleter.future.timeout(
        BleProtocolConstants.transferTimeout,
        onTimeout: () => false,
      );
      await ackSub.cancel();

      if (!delivered) {
        return Result.failure(
          const AppFailure(FailureType.packetCorrupted, 'Receiver rejected the packet (checksum mismatch or no ack).'),
        );
      }
      return Result.success(null);
    } on TimeoutException {
      return Result.failure(const AppFailure(FailureType.connectionTimeout, 'BLE transfer timed out.'));
    } catch (e) {
      return Result.failure(AppFailure(FailureType.deviceDisconnected, 'BLE transfer failed: $e', cause: e));
    }
  }

  // --- Peripheral / Receiver role ---
  //
  // flutter_reactive_ble cannot advertise a GATT server, so the receiver side
  // needs a peripheral-capable plugin. The shape below (advertise + register
  // a writable characteristic + a write-request callback + a notifiable ack
  // characteristic) is what flutter_ble_peripheral exposes at a conceptual
  // level; verify the exact method/class names against the version you add
  // to pubspec.yaml — this is the one part of the app I could not
  // cross-check against a live SDK.

  @override
  Stream<MeshPacket> startReceiving() {
    // Real implementation sketch (pseudocode-accurate, verify exact API):
    //
    //   final peripheral = FlutterBlePeripheral();
    //   await peripheral.start(AdvertiseData(
    //     serviceUuid: BleProtocolConstants.serviceUuid,
    //     localName: 'UPI-Mesh-${deviceShortId}',
    //   ));
    //   peripheral.onWriteRequest.listen((request) {
    //     if (request.characteristicUuid == transferCharacteristicUuid) {
    //       final packet = _reassembler.handleFrame(Uint8List.fromList(request.value));
    //       if (packet != null) {
    //         peripheral.notify(ackCharacteristicUuid, BleFrame.buildAck(packet.packetId));
    //         _receivedController.add(packet);
    //       }
    //     }
    //   }, onError: (_) {
    //     // FormatException from the reassembler = corrupted transfer.
    //     peripheral.notify(ackCharacteristicUuid, BleFrame.buildNack(currentPacketId));
    //     _reassembler.reset();
    //   });
    //
    // Left as a documented gap rather than shipped-but-wrong code — see class doc.
    throw UnimplementedError(
      'Peripheral GATT server wiring needs to be finalized against your installed '
      'flutter_ble_peripheral version. See the inline sketch in this method and '
      'the class-level doc comment for what to wire up.',
    );
  }

  @override
  Future<void> stopReceiving() async {
    _reassembler.reset();
  }

  Future<void> dispose() async {
    await _connectionSub?.cancel();
    await _receivedController.close();
  }
}

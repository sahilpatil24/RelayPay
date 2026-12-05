import 'dart:async';
import 'package:universal_ble/universal_ble.dart' as uble;
import '../../core/constants/app_constants.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/repositories/ble_transport.dart';
import 'ble_protocol.dart';

/// Built against universal_ble ^2.1.1's documented API (pub.dev, verified
/// publisher navideck.com) as of this writing — a single package covering
/// both the Central/sender role (scan, connect, write) AND the
/// Peripheral/receiver role (advertise, GATT server), which is why this
/// replaces the earlier two-plugin approach (flutter_reactive_ble +
/// flutter_ble_peripheral — the latter is now deprecated/merged into this
/// package upstream). Imported with an `uble` prefix throughout specifically
/// to avoid a repeat of the earlier `Result` name-collision bug.
class BleTransportImpl implements BleTransport {
  final PermissionService _permissionService;

  final String _serviceUuid = BleProtocolConstants.serviceUuid;
  final String _transferCharUuid = BleProtocolConstants.transferCharacteristicUuid;
  final String _ackCharUuid = BleProtocolConstants.ackCharacteristicUuid;

  final Map<String, uble.BleDevice> _discoveredDevices = {};

  final _reassembler = BleFrameReassembler();
  final _receivedController = StreamController<MeshPacket>.broadcast();
  bool _isAdvertising = false;

  BleTransportImpl(this._permissionService);

  @override
  Stream<BleAdapterState> get adapterState {
    final controller = StreamController<BleAdapterState>.broadcast();
    uble.UniversalBle.getBluetoothAvailabilityState().then((s) => controller.add(_mapAvailability(s)));
    uble.UniversalBle.onAvailabilityChange = (state) => controller.add(_mapAvailability(state));
    return controller.stream;
  }

  BleAdapterState _mapAvailability(uble.AvailabilityState state) {
    switch (state) {
      case uble.AvailabilityState.poweredOn:
        return BleAdapterState.on;
      case uble.AvailabilityState.poweredOff:
        return BleAdapterState.off;
      case uble.AvailabilityState.unauthorized:
        return BleAdapterState.unauthorized;
      case uble.AvailabilityState.unsupported:
        return BleAdapterState.unsupported;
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
    final controller = StreamController<DiscoveredPeer>.broadcast();
    final sub = uble.UniversalBle.scanStream.listen((device) {
      _discoveredDevices[device.deviceId] = device;
      controller.add(DiscoveredPeer(deviceId: device.deviceId, name: device.name, rssi: device.rssi ?? 0));
    });
    uble.UniversalBle.startScan(
      scanFilter: uble.ScanFilter(withServices: [_serviceUuid]),
    );
    controller.onCancel = () {
      sub.cancel();
      uble.UniversalBle.stopScan();
    };
    return controller.stream;
  }

  @override
  Future<void> stopScan() async {
    await uble.UniversalBle.stopScan();
  }

  @override
  Stream<BlePeerConnectionState> connectionStateFor(String deviceId) {
    final controller = StreamController<BlePeerConnectionState>.broadcast();
    final device = _discoveredDevices[deviceId];
    if (device == null) {
      controller.add(BlePeerConnectionState.failed);
      controller.close();
      return controller.stream;
    }

    controller.add(BlePeerConnectionState.connecting);
    final sub = device.connectionStream.listen(
      (isConnected) => controller.add(isConnected ? BlePeerConnectionState.connected : BlePeerConnectionState.disconnected),
      onError: (_) => controller.add(BlePeerConnectionState.failed),
    );
    device.connect().catchError((_) => controller.add(BlePeerConnectionState.failed));
    controller.onCancel = () => sub.cancel();
    return controller.stream;
  }

  Future<T> _withBusyRetry<T>(Future<T> Function() operation, {int maxAttempts = 4}) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        return await operation();
      } catch (e) {
        final isBusy = e.toString().contains('writeRequestBusy') ||
            e.toString().contains('WRITE_REQUEST_BUSY') ||
            e.toString().toLowerCase().contains('busy');
        if (!isBusy || attempt == maxAttempts - 1) rethrow;
        await Future.delayed(Duration(milliseconds: 200 * (attempt + 1)));
      }
    }
    throw StateError('unreachable');
  }

  @override
  Future<Result<void>> sendPacket({required String deviceId, required MeshPacket packet}) async {
    final device = _discoveredDevices[deviceId];
    if (device == null) {
      return Result.failure(const AppFailure(FailureType.deviceDisconnected, 'Device is no longer available.'));
    }

    try {
      // Negotiate enough MTU for the protocol's largest 185-byte chunk frame.
      // ATT reserves three bytes, so the connection MTU must be at least 188.
      late final int negotiatedMtu;
      try {
        negotiatedMtu = await device.requestMtu(517);
        await Future.delayed(const Duration(milliseconds: 200));
      } catch (e) {
        return Result.failure(AppFailure(
          FailureType.unsupportedMtu,
          'Could not negotiate a BLE MTU for this transfer: $e',
          cause: e,
        ));
      }
      if (negotiatedMtu < BleProtocolConstants.minimumTransferMtu) {
        return Result.failure(AppFailure(
          FailureType.unsupportedMtu,
          'This BLE connection negotiated an MTU of $negotiatedMtu bytes; '
          'at least ${BleProtocolConstants.minimumTransferMtu} bytes are required. '
          'Reconnect and try another nearby device.',
        ));
      }

      await device.discoverServices();
      await Future.delayed(const Duration(milliseconds: 300));

      final transferChar = await device.getCharacteristic(_transferCharUuid, service: _serviceUuid);
      final ackChar = await device.getCharacteristic(_ackCharUuid, service: _serviceUuid);

      final ackCompleter = Completer<bool>();
      await _withBusyRetry(() => ackChar.notifications.subscribe());
      final ackSub = ackChar.onValueReceived.listen((data) {
        if (data.isEmpty || ackCompleter.isCompleted) return;
        if (data[0] == BleFrame.typeAck) {
          ackCompleter.complete(true);
        } else if (data[0] == BleFrame.typeNack) {
          ackCompleter.complete(false);
        }
      });

      final frames = BleFrame.framesFor(packet);
      for (final frame in frames) {
        await _withBusyRetry(
          () => transferChar.write(frame, withResponse: false).timeout(BleProtocolConstants.transferTimeout),
        );
        await Future.delayed(const Duration(milliseconds: 40));
      }

      bool? delivered;
      try {
        delivered = await ackCompleter.future.timeout(BleProtocolConstants.transferTimeout);
      } on TimeoutException {
        delivered = null;
      }
      await ackSub.cancel();

      if (delivered == null) {
        return Result.failure(
          const AppFailure(
            FailureType.connectionTimeout,
            'No response from the receiver. It may have lost the connection, or the Receiving screen closed mid-transfer.',
          ),
        );
      }
      if (delivered == false) {
        return Result.failure(
          const AppFailure(
            FailureType.packetCorrupted,
            'Receiver rejected the packet — a chunk was lost or corrupted in transit. Try again.',
          ),
        );
      }
      return Result.success(null);
    } on TimeoutException {
      return Result.failure(const AppFailure(FailureType.connectionTimeout, 'BLE transfer timed out.'));
    } catch (e) {
      return Result.failure(AppFailure(FailureType.deviceDisconnected, 'BLE transfer failed: $e', cause: e));
    } finally {
      try {
        await device.disconnect();
      } catch (_) {
        // A peer can disconnect itself while the transfer is completing.
      }
    }
  }

  // --- Peripheral / Receiver role ---

  @override
  Stream<MeshPacket> startReceiving() {
    _startAdvertisingAndListening();
    return _receivedController.stream;
  }

  Future<void> _withServiceAddRetry(Future<void> Function() operation, {int maxAttempts = 3}) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        await operation();
        return;
      } catch (e) {
        if (attempt == maxAttempts - 1) rethrow;
        await Future.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
  }

  Future<void> _startAdvertisingAndListening() async {
    try {
      final readiness = await uble.UniversalBlePeripheral.getAvailabilityState();
      if (readiness != uble.PeripheralReadinessState.ready) {
        _receivedController.addError(
          StateError('Bluetooth peripheral mode is not ready ($readiness). Check Bluetooth is on and permissions are granted.'),
        );
        return;
      }

      try {
        await uble.UniversalBlePeripheral.clearServices();
      } catch (_) {}

      await _withServiceAddRetry(() => uble.UniversalBlePeripheral.addService(
        uble.BlePeripheralService(
          uuid: _serviceUuid,
          primary: true,
          characteristics: [
            uble.BlePeripheralCharacteristic(
              uuid: _transferCharUuid,
              properties: [uble.CharacteristicProperty.write, uble.CharacteristicProperty.writeWithoutResponse],
              permissions: [uble.PeripheralAttributePermission.writeable],
            ),
            uble.BlePeripheralCharacteristic(
              uuid: _ackCharUuid,
              properties: [uble.CharacteristicProperty.notify, uble.CharacteristicProperty.read],
              permissions: [uble.PeripheralAttributePermission.readable],
            ),
          ],
        ),
      ));

      uble.UniversalBlePeripheral.setWriteRequestHandlers((deviceId, characteristicId, offset, value) {
        if (characteristicId.toLowerCase() != _transferCharUuid.toLowerCase() || value == null) {
          return uble.PeripheralWriteRequestResult();
        }
        try {
          final packet = _reassembler.handleFrame(value);
          if (packet != null) {
            try {
              uble.UniversalBlePeripheral.updateCharacteristicValue(
                characteristicId: _ackCharUuid,
                value: BleFrame.buildAck(packet.packetId),
                deviceId: deviceId,
              );
            } catch (_) {}
            _receivedController.add(packet);
          }
        } on FormatException {
          final failedId = _reassembler.packetId ?? '';
          try {
            uble.UniversalBlePeripheral.updateCharacteristicValue(
              characteristicId: _ackCharUuid,
              value: BleFrame.buildNack(failedId),
              deviceId: deviceId,
            );
          } catch (_) {}
          _reassembler.reset();
        } catch (_) {
          _reassembler.reset();
        }
        return uble.PeripheralWriteRequestResult();
      });

      await uble.UniversalBlePeripheral.startAdvertising(
        services: [_serviceUuid],
      );
      _isAdvertising = true;
    } catch (e) {
      _receivedController.addError(StateError('Could not start receiving: $e'));
    }
  }

//disconnect + split error messages

  @override
  Future<void> stopReceiving() async {
    if (_isAdvertising) {
      try {
        await uble.UniversalBlePeripheral.stopAdvertising();
      } catch (_) {}
      _isAdvertising = false;
    }
    try {
      await uble.UniversalBlePeripheral.clearServices();
    } catch (_) {}
    _reassembler.reset();
  }

  Future<void> dispose() async {
    await _receivedController.close();
  }
}

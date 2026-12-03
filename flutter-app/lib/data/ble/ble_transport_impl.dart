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

  /// Scanning only hands us BleDevice objects transiently through a stream,
  /// but sendPacket() is called later by deviceId string — so discovered
  /// devices are cached here to call instance methods (connect,
  /// discoverServices, getCharacteristic) on them when needed.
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

  /// Android's BLE stack allows only ONE GATT operation in flight per
  /// connection at a time — issuing a second one before the first has
  /// fully settled at the hardware level (even if awaited correctly in
  /// Dart) gets rejected with WRITE_REQUEST_BUSY. This wraps any single
  /// GATT operation (a characteristic write, a notification subscribe)
  /// with a short retry-with-backoff specifically for that error, rather
  /// than failing the whole transfer on the first busy signal.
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
      await device.discoverServices();
      // Give Android's BLE stack a moment to fully settle after service
      // discovery before the first GATT operation — issuing one
      // immediately is a common trigger for WRITE_REQUEST_BUSY even when
      // everything is correctly awaited in Dart.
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
        // withResponse:false deliberately — "with response" depends on the
        // peripheral sending a GATT-level ack for every single chunk, which
        // depends on universal_ble's Android peripheral implementation
        // handling it correctly and promptly. That's the least mature part
        // of this whole plugin ecosystem, and a stalled/dropped GATT ack
        // was hanging every transfer until the 30s timeout fired with no
        // useful error. We don't need it anyway — BleFrame's own ACK/NACK
        // (over the separate ack characteristic) is our real delivery
        // confirmation. The small delay below keeps chunk writes from
        // outrunning the peripheral's buffer, since "without response"
        // writes get no automatic flow control; if a chunk is still lost,
        // the receiver's checksum catches it safely (NACK, not corruption).
        await _withBusyRetry(
          () => transferChar.write(frame, withResponse: false).timeout(BleProtocolConstants.transferTimeout),
        );
        await Future.delayed(const Duration(milliseconds: 30));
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

  @override
  Stream<MeshPacket> startReceiving() {
    _startAdvertisingAndListening();
    return _receivedController.stream;
  }

  /// "service-add-failed / Service add timed out" is a documented,
  /// intermittently-flaky Android GATT-server registration failure —
  /// commonly triggered by leftover native state from a previous
  /// advertise/service session that wasn't fully torn down (e.g. rapidly
  /// reopening the Receiving screen during testing). It's transient, not
  /// permanent, so retry with backoff instead of surfacing it as a hard
  /// failure on the first attempt.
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
      // Deliberately NOT gating on caps.supportsPeripheralMode here. Some
      // capability checks on Android internally use
      // BluetoothAdapter.isMultipleAdvertisementSupported(), which checks
      // something stricter than plain single-advertisement support and is
      // documented to return false on real hardware that can advertise fine
      // (see AltBeacon/android-beacon-library#266). Rather than trust a
      // pre-check that can false-negative, let the actual startAdvertising()
      // call below be the real test — if the hardware genuinely can't
      // advertise, that call fails with a specific error instead of a
      // generic "not supported" guess before we've even tried.

      final readiness = await uble.UniversalBlePeripheral.getAvailabilityState();
      if (readiness != uble.PeripheralReadinessState.ready) {
        _receivedController.addError(
          StateError('Bluetooth peripheral mode is not ready ($readiness). Check Bluetooth is on and permissions are granted.'),
        );
        return;
      }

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
            uble.UniversalBlePeripheral.updateCharacteristicValue(
              characteristicId: _ackCharUuid,
              value: BleFrame.buildAck(packet.packetId),
              deviceId: deviceId,
            );
            _receivedController.add(packet);
          }
        } on FormatException {
          // Corrupted transfer — NACK the sender and drop it silently rather
          // than crashing or accepting a bad packet.
          final failedId = _reassembler.packetId ?? '';
          uble.UniversalBlePeripheral.updateCharacteristicValue(
            characteristicId: _ackCharUuid,
            value: BleFrame.buildNack(failedId),
            deviceId: deviceId,
          );
          _reassembler.reset();
        }
        return uble.PeripheralWriteRequestResult();
      });

      // No localName here deliberately — flags (3B) + our 128-bit service UUID
      // (18B) + a name would blow past the 31-byte legacy BLE advertising
      // packet limit, which can silently drop the service UUID itself from
      // the broadcast. Since scanForPeers() filters by service UUID, that
      // would mean the sender never finds this device at all, at any range —
      // that's the bug this fixes. The name isn't needed: DiscoveredPeer
      // already falls back to showing the raw device ID when name is null.
      await uble.UniversalBlePeripheral.startAdvertising(
        services: [_serviceUuid],
      );
      _isAdvertising = true;
    } catch (e) {
      // Any real failure — including startAdvertising() itself throwing —
      // now surfaces as a proper stream error instead of becoming an
      // unhandled async exception that's easy to miss in logs.
      _receivedController.addError(StateError('Could not start receiving: $e'));
    }
  }

  @override
  Future<void> stopReceiving() async {
    if (_isAdvertising) {
      await uble.UniversalBlePeripheral.stopAdvertising();
      _isAdvertising = false;
    }
    _reassembler.reset();
  }

  Future<void> dispose() async {
    await _receivedController.close();
  }
}
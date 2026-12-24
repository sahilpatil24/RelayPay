import 'dart:async';
import 'package:flutter/services.dart';
import '../../domain/entities/mesh_packet.dart';

class NearbyBlePeer {
  final String deviceId;
  final String name;
  final int rssi;
  final int lastSeen;

  const NearbyBlePeer({
    required this.deviceId,
    required this.name,
    required this.rssi,
    required this.lastSeen,
  });

  factory NearbyBlePeer.fromMap(Map<dynamic, dynamic> map) => NearbyBlePeer(
        deviceId: map['deviceId'] as String,
        name: (map['name'] as String?) ?? 'Relay Pay Node',
        rssi: (map['rssi'] as num).toInt(),
        lastSeen: (map['lastSeen'] as num).toInt(),
      );
}

class NativeRelayBridge {
  static const _channel = MethodChannel('com.yourorg.upi_mesh_app/relay');
  static const _events = EventChannel('com.yourorg.upi_mesh_app/relay_events');

  Stream<Map<String, dynamic>>? _eventStream;

  Stream<Map<String, dynamic>> get events {
    _eventStream ??= _events.receiveBroadcastStream().map(
          (e) => Map<String, dynamic>.from(e as Map),
        );
    return _eventStream!;
  }

  Future<String> getOrCreatePublicKey() async =>
      (await _channel.invokeMethod<String>('getOrCreatePublicKey'))!;

  Future<String> signCanonical(String payload) async =>
      (await _channel.invokeMethod<String>('signCanonical', {'payload': payload}))!;

  Future<void> startForegroundService() async =>
      await _channel.invokeMethod('startForegroundService');

  Future<void> stopForegroundService() async =>
      await _channel.invokeMethod('stopForegroundService');

  Future<bool> isServiceRunning() async =>
      (await _channel.invokeMethod<bool>('isServiceRunning')) ?? false;

  Future<List<NearbyBlePeer>> getNearbyPeers() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getNearbyPeers') ?? const [];
    return list.map((e) => NearbyBlePeer.fromMap(e as Map)).toList();
  }

  Future<void> triggerUploadAndRelay() async =>
      await _channel.invokeMethod('triggerUploadAndRelay');

  Future<void> savePacket(MeshPacket packet) async =>
      await _channel.invokeMethod('savePacket', packet.toNativeMap());

  Future<void> updatePacket({
    required String txId,
    String? route,
    String? status,
    String? lastError,
    String? receiptJson,
  }) async {
    await _channel.invokeMethod('updatePacket', {
      'txId': txId,
      'route': route,
      'status': status,
      'lastError': lastError,
      'receiptJson': receiptJson,
    });
  }

  Future<List<MeshPacket>> getAllPackets() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getAllPackets') ?? const [];
    return list.map((e) => MeshPacket.fromNativeMap(e as Map)).toList();
  }

  Future<bool> isCellularAvailable() async =>
      (await _channel.invokeMethod<bool>('isCellularAvailable')) ?? false;

  Future<bool> sendMultipartSms({
    required String phone,
    required String text,
    required String txId,
  }) async =>
      (await _channel.invokeMethod<bool>('sendMultipartSms', {
        'phone': phone,
        'text': text,
        'txId': txId,
      })) ??
      false;

  Future<void> setConfig({
    String? baseUrl,
    bool? gatewayMode,
    String? gatewayPhone,
    String? pinnedRsaBase64,
    String? pinnedRsaSha256,
    bool clearPinnedRsa = false,
  }) async {
    await _channel.invokeMethod('setConfig', {
      if (baseUrl != null) 'baseUrl': baseUrl,
      if (gatewayMode != null) 'gatewayMode': gatewayMode,
      if (gatewayPhone != null) 'gatewayPhone': gatewayPhone,
      if (pinnedRsaBase64 != null) 'pinnedRsaBase64': pinnedRsaBase64,
      if (pinnedRsaSha256 != null) 'pinnedRsaSha256': pinnedRsaSha256,
      if (clearPinnedRsa) 'clearPinnedRsa': true,
    });
  }

  Future<Map<String, dynamic>> getConfig() async {
    final map = await _channel.invokeMethod<Map<dynamic, dynamic>>('getConfig') ?? const {};
    return Map<String, dynamic>.from(map);
  }

  Future<bool> isIgnoringBatteryOptimizations() async =>
      (await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations')) ?? false;

  Future<void> requestIgnoreBatteryOptimizations() async =>
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');

  Future<void> openAppSettings() async =>
      await _channel.invokeMethod('openAppSettings');
}

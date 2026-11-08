import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// The permissions that actually gate BLE central + peripheral use on
  /// Android 12+ (API 31+), which is what "Nearby devices" in system
  /// Settings represents. These are the only ones required for
  /// hasAllPermissions()/requestAll() to succeed.
  List<Permission> get _requiredBlePermissions => [
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
    Permission.bluetoothAdvertise,
  ];

  /// Pre-Android-12 devices need location permission for BLE scan results
  /// to come back at all. Requested best-effort, but NOT required — on
  /// Android 12+ the manifest caps ACCESS_FINE_LOCATION at
  /// maxSdkVersion="30", so the OS never grants it there and it would
  /// otherwise block the real (granted) Bluetooth permissions forever.
  Permission get _legacyLocationPermission => Permission.location;

  Future<bool> hasAllPermissions() async {
    for (final permission in _requiredBlePermissions) {
      final status = await permission.status;
      if (!status.isGranted) return false;
    }
    return true;
  }

  /// Returns true only if the user granted every REQUIRED permission. If
  /// anything is permanently denied, caller should route to [openAppSettings].
  Future<bool> requestAll() async {
    // Best-effort — result intentionally ignored; see doc comment above.
    await _legacyLocationPermission.request();

    final statuses = await _requiredBlePermissions.request();
    return statuses.values.every((s) => s.isGranted);
  }

  Future<bool> isPermanentlyDenied() async {
    for (final permission in _requiredBlePermissions) {
      if (await permission.isPermanentlyDenied) return true;
    }
    return false;
  }

  Future<void> openSettings() => openAppSettings();
}
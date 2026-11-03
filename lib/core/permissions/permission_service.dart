import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// Android 12+ needs BLUETOOTH_SCAN/CONNECT/ADVERTISE. Android <12 needs
  /// location instead. iOS needs Bluetooth usage description (Info.plist) —
  /// permission_handler surfaces it as Permission.bluetooth there.
  List<Permission> get _blePermissions => [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.bluetoothAdvertise,
        Permission.location, // covers pre-Android-12 devices; harmless no-op elsewhere
      ];

  Future<bool> hasAllPermissions() async {
    for (final permission in _blePermissions) {
      final status = await permission.status;
      if (!status.isGranted) return false;
    }
    return true;
  }

  /// Returns true only if the user granted everything. If anything is
  /// permanently denied, caller should route to [openAppSettings].
  Future<bool> requestAll() async {
    final statuses = await _blePermissions.request();
    return statuses.values.every((s) => s.isGranted);
  }

  Future<bool> isPermanentlyDenied() async {
    for (final permission in _blePermissions) {
      if (await permission.isPermanentlyDenied) return true;
    }
    return false;
  }

  Future<void> openSettings() => openAppSettings();
}

import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  List<Permission> get _requiredBlePermissions => [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.bluetoothAdvertise,
      ];

  Future<bool> hasBlePermissions() async {
    for (final permission in _requiredBlePermissions) {
      if (!(await permission.status).isGranted) return false;
    }
    return true;
  }

  Future<bool> requestBlePermissions() async {
    await Permission.location.request();
    final statuses = await _requiredBlePermissions.request();
    return statuses.values.every((s) => s.isGranted);
  }

  Future<bool> hasSmsPermissions() async {
    final sms = await Permission.sms.status;
    final phone = await Permission.phone.status;
    return sms.isGranted && phone.isGranted;
  }

  Future<bool> requestSmsPermissions() async {
    final statuses = await [Permission.sms, Permission.phone].request();
    return statuses.values.every((s) => s.isGranted);
  }

  Future<bool> hasNotificationPermission() async => (await Permission.notification.status).isGranted;

  Future<bool> requestNotificationPermission() async => (await Permission.notification.request()).isGranted;

  Future<bool> hasCameraPermission() async => (await Permission.camera.status).isGranted;

  Future<bool> requestCameraPermission() async => (await Permission.camera.request()).isGranted;

  Future<bool> hasAllPermissions() => hasBlePermissions();

  Future<bool> requestAll() async {
    await requestNotificationPermission();
    final bleOk = await requestBlePermissions();
    await requestSmsPermissions();
    return bleOk;
  }

  Future<bool> isPermanentlyDenied() async {
    for (final permission in _requiredBlePermissions) {
      if (await permission.isPermanentlyDenied) return true;
    }
    return false;
  }

  Future<void> openSettings() => openAppSettings();
}

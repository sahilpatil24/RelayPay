import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  final Connectivity _connectivity = Connectivity();

  Future<bool> get isOnline async {
    final result = await _connectivity.checkConnectivity();
    return !result.contains(ConnectivityResult.none);
  }

  /// Emits `true` whenever the device transitions from offline to online —
  /// this is the trigger for "automatically upload pending packets when
  /// internet is available".
  Stream<bool> get onConnectivityRestored {
    ConnectivityResult? previous;
    return _connectivity.onConnectivityChanged.map((results) {
      final isOnlineNow = !results.contains(ConnectivityResult.none);
      final wasOffline = previous == null || previous == ConnectivityResult.none;
      previous = results.isNotEmpty ? results.first : ConnectivityResult.none;
      return isOnlineNow && wasOffline;
    }).where((restored) => restored);
  }

  Stream<bool> get onStatusChanged =>
      _connectivity.onConnectivityChanged.map((results) => !results.contains(ConnectivityResult.none));
}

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

  /// Emits the CURRENT status immediately, then every subsequent change.
  /// Without the initial emit, a UI subscribing to this (e.g. the Dashboard's
  /// "Internet" card) stays stuck on a loading state forever if connectivity
  /// simply never changes after app start — connectivity_plus's own
  /// onConnectivityChanged only fires on transitions, not the current state.
  Stream<bool> get onStatusChanged async* {
    final current = await _connectivity.checkConnectivity();
    yield !current.contains(ConnectivityResult.none);
    yield* _connectivity.onConnectivityChanged.map(
          (results) => !results.contains(ConnectivityResult.none),
    );
  }
}
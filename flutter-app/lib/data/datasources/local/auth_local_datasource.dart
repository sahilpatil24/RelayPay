import 'dart:convert';
import '../../local/hive_boxes.dart';
import '../../../domain/entities/app_user.dart';

class AuthLocalDataSource {
  static const _sessionKey = 'current_session';

  Future<void> saveSession(Session session) async {
    await HiveBoxes.session.put(_sessionKey, jsonEncode(session.toJson()));
  }

  /// Edge case: app restart — reads whatever was last persisted.
  Session? readSession() {
    final raw = HiveBoxes.session.get(_sessionKey) as String?;
    if (raw == null) return null;
    try {
      return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Corrupted local record — treat as logged out rather than crashing.
      return null;
    }
  }

  Future<void> clearSession() async {
    await HiveBoxes.session.delete(_sessionKey);
  }
}

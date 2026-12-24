import 'package:hive_flutter/hive_flutter.dart';
import '../../core/constants/app_constants.dart';

class HiveBoxes {
  HiveBoxes._();

  static late Box session;
  static late Box transactions;
  static late Box serverKeyCache;
  static late Box settings;

  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    await Hive.initFlutter();
    session = await Hive.openBox(HiveBoxNames.session);
    transactions = await Hive.openBox(HiveBoxNames.transactions);
    serverKeyCache = await Hive.openBox(HiveBoxNames.serverKeyCache);
    settings = await Hive.openBox(HiveBoxNames.settings);
    _initialized = true;
  }
}

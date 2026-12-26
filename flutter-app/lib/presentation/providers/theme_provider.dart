import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/local/hive_boxes.dart';

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(_load());

  static ThemeMode _load() {
    final v = HiveBoxes.settings.get('theme_mode') as String?;
    return switch (v) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await HiveBoxes.settings.put('theme_mode', mode.name);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(),
);

final onboardingCompleteProvider = StateProvider<bool>(
  (ref) => (HiveBoxes.settings.get('onboarding_done') as bool?) ?? false,
);

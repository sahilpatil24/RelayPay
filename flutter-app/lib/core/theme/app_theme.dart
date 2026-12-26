import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class RelayColors extends ThemeExtension<RelayColors> {
  final Color canvas;
  final Color surfaceElevated;
  final Color primary;
  final Color meshTeal;
  final Color pendingAmber;
  final Color success;
  final Color danger;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;

  const RelayColors({
    required this.canvas,
    required this.surfaceElevated,
    required this.primary,
    required this.meshTeal,
    required this.pendingAmber,
    required this.success,
    required this.danger,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  static const light = RelayColors(
    canvas: Color(0xFFF6F8FC),
    surfaceElevated: Color(0xFFFFFFFF),
    primary: Color(0xFF1D4ED8),
    meshTeal: Color(0xFF0D9488),
    pendingAmber: Color(0xFFD97706),
    success: Color(0xFF16A34A),
    danger: Color(0xFFDC2626),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF64748B),
    border: Color(0xFFE2E8F0),
  );

  static const dark = RelayColors(
    canvas: Color(0xFF0B0F19),
    surfaceElevated: Color(0xFF131A2A),
    primary: Color(0xFF60A5FA),
    meshTeal: Color(0xFF2DD4BF),
    pendingAmber: Color(0xFFFBBF24),
    success: Color(0xFF4ADE80),
    danger: Color(0xFFF87171),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    border: Color(0xFF1E293B),
  );

  @override
  RelayColors copyWith({
    Color? canvas,
    Color? surfaceElevated,
    Color? primary,
    Color? meshTeal,
    Color? pendingAmber,
    Color? success,
    Color? danger,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
  }) =>
      RelayColors(
        canvas: canvas ?? this.canvas,
        surfaceElevated: surfaceElevated ?? this.surfaceElevated,
        primary: primary ?? this.primary,
        meshTeal: meshTeal ?? this.meshTeal,
        pendingAmber: pendingAmber ?? this.pendingAmber,
        success: success ?? this.success,
        danger: danger ?? this.danger,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        border: border ?? this.border,
      );

  @override
  RelayColors lerp(ThemeExtension<RelayColors>? other, double t) {
    if (other is! RelayColors) return this;
    return RelayColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      meshTeal: Color.lerp(meshTeal, other.meshTeal, t)!,
      pendingAmber: Color.lerp(pendingAmber, other.pendingAmber, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

extension RelayColorsContext on BuildContext {
  RelayColors get relayColors =>
      Theme.of(this).extension<RelayColors>() ?? RelayColors.light;
}

class AppColors {
  AppColors._();
  static const Color primary = Color(0xFF1D4ED8);
  static const Color accent = Color(0xFF0D9488);
  static const Color surface = Color(0xFFF6F8FC);
  static const Color surfaceElevated = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color danger = Color(0xFFDC2626);
  static const Color warning = Color(0xFFD97706);
  static const Color success = Color(0xFF16A34A);
  static const Color divider = Color(0xFFE2E8F0);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light, RelayColors.light);
  static ThemeData get dark => _build(Brightness.dark, RelayColors.dark);

  static ThemeData _build(Brightness brightness, RelayColors tokens) {
    final scheme = ColorScheme.fromSeed(
      seedColor: tokens.primary,
      brightness: brightness,
      primary: tokens.primary,
      surface: tokens.canvas,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvas,
      extensions: [tokens],
      textTheme: TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: tokens.textPrimary, letterSpacing: -0.5),
        titleLarge: TextStyle(fontWeight: FontWeight.w700, color: tokens.textPrimary),
        titleMedium: TextStyle(fontWeight: FontWeight.w600, color: tokens.textPrimary),
        bodyLarge: TextStyle(color: tokens.textPrimary),
        bodyMedium: TextStyle(color: tokens.textSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tokens.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 52),
          backgroundColor: tokens.primary,
          foregroundColor: brightness == Brightness.dark ? const Color(0xFF0B0F19) : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          foregroundColor: tokens.primary,
          side: BorderSide(color: tokens.primary, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.primary, width: 1.6),
        ),
      ),
    );
  }
}

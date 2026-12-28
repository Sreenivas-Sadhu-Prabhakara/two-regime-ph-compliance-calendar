import 'package:flutter/material.dart';

import '../domain/calendar.dart';

/// The look of the app: an accountant's desk tool, read many rows at a time,
/// so plain cards, strong status colours, and nothing decorative.
class AppTheme {
  AppTheme._();

  /// The one accent colour (indigo), as on the docs page.
  static const Color accent = Color(0xFF3949AB);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(vertical: 4)),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Ink for a status, readable on the card in both themes.
  static Color standingInk(Standing s, ColorScheme c) {
    final dark = c.brightness == Brightness.dark;
    return switch (s) {
      Standing.overdue || Standing.filedLate =>
        dark ? const Color(0xFFFF8A80) : const Color(0xFFB42318),
      Standing.dateNotSet || Standing.dueToday || Standing.dueSoon =>
        dark ? const Color(0xFFFFCC80) : const Color(0xFF8A4B00),
      Standing.filedOnTime =>
        dark ? const Color(0xFF7BDCA0) : const Color(0xFF15703A),
      _ => c.onSurfaceVariant,
    };
  }
}

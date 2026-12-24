import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';

/// Distinct Teal, Emerald & Warm-Amber design system for Material Ledger.
abstract final class AppTheme {
  static const Color tealAccent = Color(0xFF0D9488);
  static const Color amberGold = Color(0xFFF59E0B);
  static const Color successGreen = Color(0xFF10B981);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color infoCyan = Color(0xFF06B6D4);

  static Color parseColor(String hex, [Color fallback = tealAccent]) {
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (clean.length == 8) {
      final parsed = int.tryParse(clean, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  static Color contrastText(Color bg) =>
      bg.computeLuminance() > 0.5 ? const Color(0xFF0F172A) : Colors.white;

  static Color scaffoldBg(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return const Color(0xFFFDFBF7);
      case 'obsidian_gold':
        return const Color(0xFF090B0E);
      default:
        return const Color(0xFF081414);
    }
  }

  static Color cardBg(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return Colors.white;
      case 'obsidian_gold':
        return const Color(0xFF13161B);
      default:
        return const Color(0xFF0F2020);
    }
  }

  static Color surfaceSubtle(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return const Color(0xFFF5F3EE);
      case 'obsidian_gold':
        return const Color(0xFF1B1F26);
      default:
        return const Color(0xFF152A2A);
    }
  }

  static Color border(BuildContext context, AppPreferences prefs) {
    if (!prefs.isDark) return const Color(0xFFD6D3CD);
    return prefs.themeMode == 'obsidian_gold' ? const Color(0xFF2B313C) : const Color(0xFF213C3B);
  }

  static Color textPrimary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1C1917);

  static Color textSecondary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFF9FB3B3) : const Color(0xFF57534E);

  static double scaled(double base, AppPreferences prefs) =>
      (base * prefs.fontScale).clamp(9.0, 28.0);

  static double rowHeight(AppPreferences prefs) {
    switch (prefs.uiDensity) {
      case 'compact':
        return 34.0;
      case 'comfortable':
        return 46.0;
      default:
        return 40.0;
    }
  }

  static EdgeInsets cellPadding(AppPreferences prefs) {
    switch (prefs.uiDensity) {
      case 'compact':
        return const EdgeInsets.symmetric(horizontal: 8, vertical: 4);
      case 'comfortable':
        return const EdgeInsets.symmetric(horizontal: 12, vertical: 9);
      default:
        return const EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    }
  }

  static ThemeData buildTheme(AppPreferences prefs) {
    final accent = parseColor(prefs.accentColorHex);
    final isDark = prefs.isDark;
    final radius = prefs.borderRadius;
    final surface = isDark
        ? (prefs.themeMode == 'obsidian_gold' ? const Color(0xFF13161B) : const Color(0xFF0F2020))
        : Colors.white;

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: accent,
        onPrimary: contrastText(accent),
        secondary: amberGold,
        onSecondary: const Color(0xFF0F172A),
        error: dangerRed,
        onError: Colors.white,
        surface: surface,
        onSurface: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1C1917),
      ),
      scaffoldBackgroundColor: isDark
          ? (prefs.themeMode == 'obsidian_gold' ? const Color(0xFF090B0E) : const Color(0xFF081414))
          : const Color(0xFFFDFBF7),
      cardTheme: CardThemeData(
        color: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius))),
      ),
    );
  }
}


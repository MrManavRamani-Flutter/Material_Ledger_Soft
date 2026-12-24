import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';

/// Multi-theme design system for Material Ledger with eye-friendly Slate, Obsidian,
/// Nordic, Espresso, and Light palettes plus live font & density scaling.
abstract final class AppTheme {
  static const Color indigoAccent = Color(0xFF6366F1);
  static const Color tealAccent = Color(0xFF0D9488);
  static const Color amberGold = Color(0xFFF59E0B);
  static const Color successGreen = Color(0xFF10B981);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color infoCyan = Color(0xFF06B6D4);

  static const Map<String, String> themeLabels = {
    'slate_dark': 'Midnight Slate (Default)',
    'obsidian_gold': 'Obsidian Charcoal',
    'nordic_blue': 'Nordic Deep Blue',
    'espresso_dark': 'Warm Espresso Dark',
    'warm_light': 'Warm Paper Light',
    'soft_light': 'Soft Porcelain Light',
    'teal_dark': 'Classic Emerald Dark',
  };

  static const List<String> accentPalette = [
    '#6366F1', // Indigo
    '#3B82F6', // Royal Blue
    '#0EA5E9', // Sky Blue
    '#06B6D4', // Cyan
    '#8B5CF6', // Violet
    '#EC4899', // Pink
    '#F43F5E', // Rose
    '#EA580C', // Burnt Orange
    '#D97706', // Amber Gold
    '#10B981', // Emerald
    '#0D9488', // Teal
    '#64748B', // Cool Slate
  ];

  static Color parseColor(String hex, [Color fallback = indigoAccent]) {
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
        return const Color(0xFFFAF8F5);
      case 'soft_light':
        return const Color(0xFFF1F5F9);
      case 'obsidian_gold':
        return const Color(0xFF090B0E);
      case 'nordic_blue':
        return const Color(0xFF0B1120);
      case 'espresso_dark':
        return const Color(0xFF14110F);
      case 'teal_dark':
        return const Color(0xFF081414);
      case 'slate_dark':
      default:
        return const Color(0xFF0F172A);
    }
  }

  static Color cardBg(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
      case 'soft_light':
        return Colors.white;
      case 'obsidian_gold':
        return const Color(0xFF13161B);
      case 'nordic_blue':
        return const Color(0xFF162033);
      case 'espresso_dark':
        return const Color(0xFF1F1A17);
      case 'teal_dark':
        return const Color(0xFF0F2020);
      case 'slate_dark':
      default:
        return const Color(0xFF1E293B);
    }
  }

  static Color surfaceSubtle(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return const Color(0xFFF2EFE9);
      case 'soft_light':
        return const Color(0xFFE2E8F0);
      case 'obsidian_gold':
        return const Color(0xFF1B1F26);
      case 'nordic_blue':
        return const Color(0xFF1E2B42);
      case 'espresso_dark':
        return const Color(0xFF2A231F);
      case 'teal_dark':
        return const Color(0xFF152A2A);
      case 'slate_dark':
      default:
        return const Color(0xFF263348);
    }
  }

  static Color border(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return const Color(0xFFDDD7CE);
      case 'soft_light':
        return const Color(0xFFCBD5E1);
      case 'obsidian_gold':
        return const Color(0xFF2B313C);
      case 'nordic_blue':
        return const Color(0xFF2A3B57);
      case 'espresso_dark':
        return const Color(0xFF3D332D);
      case 'teal_dark':
        return const Color(0xFF213C3B);
      case 'slate_dark':
      default:
        return const Color(0xFF334155);
    }
  }

  static Color textPrimary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);

  static Color textSecondary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

  static double scaled(double base, AppPreferences prefs) =>
      (base * prefs.fontScale).clamp(9.0, 26.0);

  static double rowHeight(AppPreferences prefs) {
    switch (prefs.uiDensity) {
      case 'compact':
        return 32.0;
      case 'comfortable':
        return 44.0;
      default:
        return 38.0;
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
    final textCol = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final subCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    Color resolveCard() {
      switch (prefs.themeMode) {
        case 'warm_light':
        case 'soft_light':
          return Colors.white;
        case 'obsidian_gold':
          return const Color(0xFF13161B);
        case 'nordic_blue':
          return const Color(0xFF162033);
        case 'espresso_dark':
          return const Color(0xFF1F1A17);
        case 'teal_dark':
          return const Color(0xFF0F2020);
        default:
          return const Color(0xFF1E293B);
      }
    }

    Color resolveScaffold() {
      switch (prefs.themeMode) {
        case 'warm_light':
          return const Color(0xFFFAF8F5);
        case 'soft_light':
          return const Color(0xFFF1F5F9);
        case 'obsidian_gold':
          return const Color(0xFF090B0E);
        case 'nordic_blue':
          return const Color(0xFF0B1120);
        case 'espresso_dark':
          return const Color(0xFF14110F);
        case 'teal_dark':
          return const Color(0xFF081414);
        default:
          return const Color(0xFF0F172A);
      }
    }

    Color resolveBorder() {
      switch (prefs.themeMode) {
        case 'warm_light':
          return const Color(0xFFDDD7CE);
        case 'soft_light':
          return const Color(0xFFCBD5E1);
        case 'obsidian_gold':
          return const Color(0xFF2B313C);
        case 'nordic_blue':
          return const Color(0xFF2A3B57);
        case 'espresso_dark':
          return const Color(0xFF3D332D);
        case 'teal_dark':
          return const Color(0xFF213C3B);
        default:
          return const Color(0xFF334155);
      }
    }

    final surface = resolveCard();
    final scaffold = resolveScaffold();
    final borderCol = resolveBorder();
    double s(double base) => scaled(base, prefs);

    final baseTextTheme = TextTheme(
      headlineSmall: TextStyle(fontSize: s(18), fontWeight: FontWeight.w800, color: textCol),
      titleLarge: TextStyle(fontSize: s(16), fontWeight: FontWeight.w700, color: textCol),
      titleMedium: TextStyle(fontSize: s(14), fontWeight: FontWeight.w700, color: textCol),
      titleSmall: TextStyle(fontSize: s(12.5), fontWeight: FontWeight.w600, color: textCol),
      bodyLarge: TextStyle(fontSize: s(13), color: textCol),
      bodyMedium: TextStyle(fontSize: s(12), color: textCol),
      bodySmall: TextStyle(fontSize: s(11), color: subCol),
      labelLarge: TextStyle(fontSize: s(12), fontWeight: FontWeight.w600, color: textCol),
      labelMedium: TextStyle(fontSize: s(11), fontWeight: FontWeight.w600, color: subCol),
      labelSmall: TextStyle(fontSize: s(10), color: subCol),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: accent,
        onPrimary: contrastText(accent),
        secondary: amberGold,
        onSecondary: const Color(0xFF0F172A),
        error: dangerRed,
        onError: Colors.white,
        surface: surface,
        onSurface: textCol,
      ),
      scaffoldBackgroundColor: scaffold,
      textTheme: baseTextTheme,
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderCol),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderCol),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        contentPadding: cellPadding(prefs),
        hintStyle: TextStyle(fontSize: s(12), color: subCol),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: borderCol),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: TextStyle(fontSize: s(12), fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: TextStyle(fontSize: s(12), fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          side: BorderSide(color: borderCol),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: TextStyle(fontSize: s(12), fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(TextStyle(fontSize: s(12), fontWeight: FontWeight.w600)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius))),
        ),
      ),
      dividerTheme: DividerThemeData(color: borderCol, thickness: 1),
    );
  }
}

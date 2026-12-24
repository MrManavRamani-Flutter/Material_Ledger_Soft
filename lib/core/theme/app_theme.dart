import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';

/// Multi-theme design system for Material Ledger with 8 curated palettes,
/// responsive viewport scaling, and live typography/density controls.
abstract final class AppTheme {
  static const Color indigoAccent = Color(0xFF6366F1);
  static const Color tealAccent = Color(0xFF0D9488);
  static const Color amberGold = Color(0xFFF59E0B);
  static const Color successGreen = Color(0xFF10B981);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color infoCyan = Color(0xFF06B6D4);

  static const Map<String, String> themeLabels = {
    'slate_dark': 'Midnight Slate (Default)',
    'charcoal_violet': 'Charcoal Violet',
    'nordic_blue': 'Nordic Sapphire',
    'obsidian_gold': 'Obsidian Amber',
    'espresso_dark': 'Warm Espresso',
    'crimson_night': 'Crimson Night',
    'warm_light': 'Warm Paper Light',
    'soft_light': 'Soft Porcelain Light',
  };

  static const List<String> accentPalette = [
    '#6366F1', // Indigo
    '#3B82F6', // Royal Blue
    '#0EA5E9', // Sky Blue
    '#06B6D4', // Cyan
    '#8B5CF6', // Violet
    '#A855F7', // Purple
    '#EC4899', // Pink
    '#F43F5E', // Rose
    '#EA580C', // Burnt Orange
    '#F59E0B', // Amber Gold
    '#64748B', // Cool Slate
    '#475569', // Steel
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

  /// Responsive multiplier so small windows automatically scale typography down cleanly.
  static double viewportFactor(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 820) return 0.84;
    if (w < 1050) return 0.91;
    if (w < 1260) return 0.96;
    return 1.0;
  }

  static bool isCompactScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 1050;

  static Color scaffoldBg(BuildContext context, AppPreferences prefs) {
    switch (prefs.themeMode) {
      case 'warm_light':
        return const Color(0xFFFAF8F5);
      case 'soft_light':
        return const Color(0xFFF1F5F9);
      case 'charcoal_violet':
        return const Color(0xFF111118);
      case 'nordic_blue':
        return const Color(0xFF0B1120);
      case 'obsidian_gold':
        return const Color(0xFF090B0E);
      case 'espresso_dark':
        return const Color(0xFF14110F);
      case 'crimson_night':
        return const Color(0xFF120D10);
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
      case 'charcoal_violet':
        return const Color(0xFF1B1B26);
      case 'nordic_blue':
        return const Color(0xFF162033);
      case 'obsidian_gold':
        return const Color(0xFF13161B);
      case 'espresso_dark':
        return const Color(0xFF1F1A17);
      case 'crimson_night':
        return const Color(0xFF1E151B);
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
      case 'charcoal_violet':
        return const Color(0xFF252534);
      case 'nordic_blue':
        return const Color(0xFF1E2B42);
      case 'obsidian_gold':
        return const Color(0xFF1B1F26);
      case 'espresso_dark':
        return const Color(0xFF2A231F);
      case 'crimson_night':
        return const Color(0xFF2B1D26);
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
      case 'charcoal_violet':
        return const Color(0xFF333347);
      case 'nordic_blue':
        return const Color(0xFF2A3B57);
      case 'obsidian_gold':
        return const Color(0xFF2B313C);
      case 'espresso_dark':
        return const Color(0xFF3D332D);
      case 'crimson_night':
        return const Color(0xFF3F2A37);
      case 'slate_dark':
      default:
        return const Color(0xFF334155);
    }
  }

  static Color textPrimary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);

  static Color textSecondary(BuildContext context, AppPreferences prefs) =>
      prefs.isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

  static double scaled(double base, AppPreferences prefs, [BuildContext? context]) {
    final vp = context != null ? viewportFactor(context) : 1.0;
    return (base * prefs.fontScale * vp).clamp(8.5, 26.0);
  }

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
        return const EdgeInsets.symmetric(horizontal: 10, vertical: 10);
      case 'comfortable':
        return const EdgeInsets.symmetric(horizontal: 14, vertical: 14);
      default:
        return const EdgeInsets.symmetric(horizontal: 12, vertical: 12);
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
        case 'charcoal_violet':
          return const Color(0xFF1B1B26);
        case 'nordic_blue':
          return const Color(0xFF162033);
        case 'obsidian_gold':
          return const Color(0xFF13161B);
        case 'espresso_dark':
          return const Color(0xFF1F1A17);
        case 'crimson_night':
          return const Color(0xFF1E151B);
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
        case 'charcoal_violet':
          return const Color(0xFF111118);
        case 'nordic_blue':
          return const Color(0xFF0B1120);
        case 'obsidian_gold':
          return const Color(0xFF090B0E);
        case 'espresso_dark':
          return const Color(0xFF14110F);
        case 'crimson_night':
          return const Color(0xFF120D10);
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
        case 'charcoal_violet':
          return const Color(0xFF333347);
        case 'nordic_blue':
          return const Color(0xFF2A3B57);
        case 'obsidian_gold':
          return const Color(0xFF2B313C);
        case 'espresso_dark':
          return const Color(0xFF3D332D);
        case 'crimson_night':
          return const Color(0xFF3F2A37);
        default:
          return const Color(0xFF334155);
      }
    }

    final surface = resolveCard();
    final scaffold = resolveScaffold();
    final borderCol = resolveBorder();
    double s(double base) => scaled(base, prefs);

    final baseTextTheme = TextTheme(
      headlineSmall: TextStyle(fontSize: s(17), fontWeight: FontWeight.w800, color: textCol),
      titleLarge: TextStyle(fontSize: s(15), fontWeight: FontWeight.w700, color: textCol),
      titleMedium: TextStyle(fontSize: s(13.5), fontWeight: FontWeight.w700, color: textCol),
      titleSmall: TextStyle(fontSize: s(12), fontWeight: FontWeight.w600, color: textCol),
      bodyLarge: TextStyle(fontSize: s(12.5), color: textCol),
      bodyMedium: TextStyle(fontSize: s(11.8), color: textCol),
      bodySmall: TextStyle(fontSize: s(10.8), color: subCol),
      labelLarge: TextStyle(fontSize: s(11.8), fontWeight: FontWeight.w600, color: textCol),
      labelMedium: TextStyle(fontSize: s(10.8), fontWeight: FontWeight.w600, color: subCol),
      labelSmall: TextStyle(fontSize: s(9.8), color: subCol),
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
        filled: true,
        fillColor: surface,
        contentPadding: cellPadding(prefs),
        constraints: const BoxConstraints(minHeight: 40),
        hintStyle: TextStyle(fontSize: s(11.5), color: subCol),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: borderCol, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: borderCol, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: accent, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: TextStyle(fontSize: s(11.8), fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: TextStyle(fontSize: s(11.8), fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          side: BorderSide(color: borderCol),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: TextStyle(fontSize: s(11.8), fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: DividerThemeData(color: borderCol, thickness: 1),
    );
  }
}

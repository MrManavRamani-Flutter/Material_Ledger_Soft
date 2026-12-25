import '../core/database/schema/db_schema.dart';

/// Immutable preferences for Material Ledger with multi-theme & live scaling support.
class AppPreferences {
  static const List<String> validThemes = [
    'slate_dark',
    'charcoal_violet',
    'nordic_blue',
    'obsidian_gold',
    'espresso_dark',
    'crimson_night',
    'warm_light',
    'soft_light',
  ];

  final String companyName;
  final String companyAddress;
  final String companyPhone;
  final String companyGst;
  final String currencySymbol;
  final String themeMode;
  final String accentColorHex;
  final double fontScale;
  final String uiDensity; // 'compact', 'standard', 'comfortable'
  final double borderRadius;
  final String pdfFooterNote;
  final String shortcutBindingsJson;
  final bool showShortcutHints;
  final String rateLockPassword;

  const AppPreferences({
    this.companyName = 'Material Ledger',
    this.companyAddress = '',
    this.companyPhone = '',
    this.companyGst = '',
    this.currencySymbol = '₹',
    this.themeMode = 'slate_dark',
    this.accentColorHex = '#6366F1',
    this.fontScale = 0.95,
    this.uiDensity = 'standard',
    this.borderRadius = 8.0,
    this.pdfFooterNote = 'System Generated Material & Challan Statement',
    this.shortcutBindingsJson = '',
    this.showShortcutHints = true,
    this.rateLockPassword = '1234',
  });

  bool get isDark => themeMode != 'warm_light' && themeMode != 'soft_light';

  AppPreferences copyWith({
    String? companyName,
    String? companyAddress,
    String? companyPhone,
    String? companyGst,
    String? currencySymbol,
    String? themeMode,
    String? accentColorHex,
    double? fontScale,
    String? uiDensity,
    double? borderRadius,
    String? pdfFooterNote,
    String? shortcutBindingsJson,
    bool? showShortcutHints,
    String? rateLockPassword,
  }) {
    return AppPreferences(
      companyName: companyName ?? this.companyName,
      companyAddress: companyAddress ?? this.companyAddress,
      companyPhone: companyPhone ?? this.companyPhone,
      companyGst: companyGst ?? this.companyGst,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      themeMode: themeMode ?? this.themeMode,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      fontScale: fontScale ?? this.fontScale,
      uiDensity: uiDensity ?? this.uiDensity,
      borderRadius: borderRadius ?? this.borderRadius,
      pdfFooterNote: pdfFooterNote ?? this.pdfFooterNote,
      shortcutBindingsJson: shortcutBindingsJson ?? this.shortcutBindingsJson,
      showShortcutHints: showShortcutHints ?? this.showShortcutHints,
      rateLockPassword: rateLockPassword ?? this.rateLockPassword,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      SettingsCols.id: 1,
      SettingsCols.companyName: companyName,
      SettingsCols.companyAddress: companyAddress,
      SettingsCols.companyPhone: companyPhone,
      SettingsCols.companyGst: companyGst,
      SettingsCols.currencySymbol: currencySymbol,
      SettingsCols.themeMode: themeMode,
      SettingsCols.accentColorHex: accentColorHex,
      SettingsCols.fontScale: fontScale,
      SettingsCols.uiDensity: uiDensity,
      SettingsCols.borderRadius: borderRadius,
      SettingsCols.pdfFooterNote: pdfFooterNote,
      SettingsCols.shortcutBindings: shortcutBindingsJson,
      SettingsCols.showShortcutHints: showShortcutHints ? 1 : 0,
      SettingsCols.rateLockPassword: rateLockPassword,
    };
  }

  factory AppPreferences.fromMap(Map<String, dynamic> map) {
    const def = AppPreferences();
    final rawTheme = (map[SettingsCols.themeMode] ?? def.themeMode).toString();
    final safeTheme = validThemes.contains(rawTheme) ? rawTheme : def.themeMode;
    final rawAccent = (map[SettingsCols.accentColorHex] ?? def.accentColorHex).toString();
    // Migrate legacy green/teal accent if still stored from v1.1.0
    final safeAccent = (rawAccent.toUpperCase() == '#0D9488' && !validThemes.contains(rawTheme))
        ? def.accentColorHex
        : rawAccent;
    final rawDensity = (map[SettingsCols.uiDensity] ?? def.uiDensity).toString();
    final safeDensity = ['compact', 'standard', 'comfortable'].contains(rawDensity) ? rawDensity : def.uiDensity;

    final rawCompany = (map[SettingsCols.companyName] ?? def.companyName).toString().trim();
    final safeCompany = (rawCompany.isEmpty || rawCompany.toLowerCase() == 'all over task')
        ? def.companyName
        : rawCompany;

    return AppPreferences(
      companyName: safeCompany,
      companyAddress: (map[SettingsCols.companyAddress] ?? def.companyAddress).toString(),
      companyPhone: (map[SettingsCols.companyPhone] ?? def.companyPhone).toString(),
      companyGst: (map[SettingsCols.companyGst] ?? def.companyGst).toString(),
      currencySymbol: (map[SettingsCols.currencySymbol] ?? def.currencySymbol).toString(),
      themeMode: safeTheme,
      accentColorHex: safeAccent,
      fontScale: ((map[SettingsCols.fontScale] as num?)?.toDouble() ?? def.fontScale).clamp(0.80, 1.30),
      uiDensity: safeDensity,
      borderRadius: ((map[SettingsCols.borderRadius] as num?)?.toDouble() ?? def.borderRadius).clamp(4.0, 18.0),
      pdfFooterNote: (map[SettingsCols.pdfFooterNote] ?? def.pdfFooterNote).toString(),
      shortcutBindingsJson: (map[SettingsCols.shortcutBindings] ?? '').toString(),
      showShortcutHints: ((map[SettingsCols.showShortcutHints] as num?)?.toInt() ?? 1) == 1,
      rateLockPassword: (map[SettingsCols.rateLockPassword] ?? '').toString().trim().isEmpty
          ? def.rateLockPassword
          : (map[SettingsCols.rateLockPassword]).toString(),
    );
  }
}

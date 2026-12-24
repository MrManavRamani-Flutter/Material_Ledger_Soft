import '../core/database/schema/db_schema.dart';

/// Immutable OOP preferences for Material Ledger with a distinct Teal & Amber theme palette.
class AppPreferences {
  final String companyName;
  final String companyAddress;
  final String companyPhone;
  final String companyGst;
  final String currencySymbol;
  final String themeMode; // 'teal_dark', 'warm_light', 'obsidian_gold'
  final String accentColorHex;
  final double fontScale;
  final String uiDensity; // 'compact', 'standard', 'comfortable'
  final double borderRadius;
  final String pdfFooterNote;

  const AppPreferences({
    this.companyName = 'Material Ledger',
    this.companyAddress = '',
    this.companyPhone = '',
    this.companyGst = '',
    this.currencySymbol = '₹',
    this.themeMode = 'teal_dark',
    this.accentColorHex = '#0D9488',
    this.fontScale = 1.0,
    this.uiDensity = 'standard',
    this.borderRadius = 10.0,
    this.pdfFooterNote = 'System Generated Material & Challan Statement',
  });

  bool get isDark => themeMode != 'warm_light';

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
    };
  }

  factory AppPreferences.fromMap(Map<String, dynamic> map) {
    const def = AppPreferences();
    return AppPreferences(
      companyName: (map[SettingsCols.companyName] ?? def.companyName).toString(),
      companyAddress: (map[SettingsCols.companyAddress] ?? def.companyAddress).toString(),
      companyPhone: (map[SettingsCols.companyPhone] ?? def.companyPhone).toString(),
      companyGst: (map[SettingsCols.companyGst] ?? def.companyGst).toString(),
      currencySymbol: (map[SettingsCols.currencySymbol] ?? def.currencySymbol).toString(),
      themeMode: (map[SettingsCols.themeMode] ?? def.themeMode).toString(),
      accentColorHex: (map[SettingsCols.accentColorHex] ?? def.accentColorHex).toString(),
      fontScale: ((map[SettingsCols.fontScale] as num?)?.toDouble() ?? 1.0).clamp(0.85, 1.35),
      uiDensity: (map[SettingsCols.uiDensity] ?? def.uiDensity).toString(),
      borderRadius: ((map[SettingsCols.borderRadius] as num?)?.toDouble() ?? 10.0).clamp(4.0, 18.0),
      pdfFooterNote: (map[SettingsCols.pdfFooterNote] ?? def.pdfFooterNote).toString(),
    );
  }
}


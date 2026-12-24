import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/app_preferences.dart';
import '../../providers/material_state.dart';

/// Full-width responsive Theme, Font Size, UI Density & PDF Header Settings screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _companyCtrl;
  late TextEditingController _hexCtrl;
  late TextEditingController _footerCtrl;

  static const _palette = [
    '#0D9488', '#D97706', '#059669', '#0284C7',
    '#7C3AED', '#E11D48', '#4338CA', '#334155',
  ];

  @override
  void initState() {
    super.initState();
    final p = context.read<LedgerState>().prefs;
    _companyCtrl = TextEditingController(text: p.companyName);
    _hexCtrl = TextEditingController(text: p.accentColorHex);
    _footerCtrl = TextEditingController(text: p.pdfFooterNote);
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _hexCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _panel(
                  context,
                  prefs,
                  title: 'Theme Mode, Density & Live Resizing',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppDropdown<String>(
                        label: 'Theme Mode',
                        value: prefs.themeMode,
                        prefs: prefs,
                        items: const [
                          DropdownMenuItem(value: 'teal_dark', child: Text('Emerald Teal Dark')),
                          DropdownMenuItem(value: 'obsidian_gold', child: Text('Obsidian & Gold')),
                          DropdownMenuItem(value: 'warm_light', child: Text('Warm Cream Light')),
                        ],
                        onChanged: (v) {
                          if (v != null) state.updatePreferences(prefs.copyWith(themeMode: v));
                        },
                      ),
                      const SizedBox(height: 14),
                      AppDropdown<String>(
                        label: 'UI Density (Table Row & Input Size)',
                        value: prefs.uiDensity,
                        prefs: prefs,
                        items: const [
                          DropdownMenuItem(value: 'compact', child: Text('Compact')),
                          DropdownMenuItem(value: 'standard', child: Text('Standard')),
                          DropdownMenuItem(value: 'comfortable', child: Text('Comfortable')),
                        ],
                        onChanged: (v) {
                          if (v != null) state.updatePreferences(prefs.copyWith(uiDensity: v));
                        },
                      ),
                      const SizedBox(height: 16),
                      Text('Font Scale: ${(prefs.fontScale * 100).round()}%'),
                      Slider(
                        value: prefs.fontScale,
                        min: 0.85,
                        max: 1.35,
                        divisions: 10,
                        onChanged: (v) => state.updatePreferences(prefs.copyWith(fontScale: v)),
                      ),
                      Text('Corner Radius: ${prefs.borderRadius.round()} px'),
                      Slider(
                        value: prefs.borderRadius,
                        min: 4,
                        max: 18,
                        divisions: 14,
                        onChanged: (v) => state.updatePreferences(prefs.copyWith(borderRadius: v)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _panel(
                  context,
                  prefs,
                  title: 'Accent Color & PDF Branding',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final hex in _palette)
                            InkWell(
                              onTap: () {
                                _hexCtrl.text = hex;
                                state.updatePreferences(prefs.copyWith(accentColorHex: hex));
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppTheme.parseColor(hex),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: prefs.accentColorHex.toUpperCase() == hex ? Colors.white : Colors.transparent, width: 2.5),
                                ),
                              ),
                            ),
                          SizedBox(width: 140, child: AppTextField(label: 'Custom Hex', controller: _hexCtrl, prefs: prefs)),
                          ElevatedButton(
                            onPressed: () {
                              var h = _hexCtrl.text.trim();
                              if (!h.startsWith('#')) h = '#$h';
                              if (RegExp(r'^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$').hasMatch(h)) {
                                state.updatePreferences(prefs.copyWith(accentColorHex: h.toUpperCase()));
                              } else {
                                AppSnackBar.showError(context, message: 'Invalid 6-digit hex code.');
                              }
                            },
                            child: const Text('Apply'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      AppTextField(label: 'Company Name (PDF Header)', controller: _companyCtrl, prefs: prefs),
                      const SizedBox(height: 12),
                      AppTextField(label: 'PDF Footer Note', controller: _footerCtrl, prefs: prefs),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              const def = AppPreferences();
                              _companyCtrl.text = def.companyName;
                              _hexCtrl.text = def.accentColorHex;
                              _footerCtrl.text = def.pdfFooterNote;
                              await state.updatePreferences(def);
                              if (context.mounted) AppSnackBar.showSuccess(context, message: AppStrings.msgSettingsSaved);
                            },
                            child: const Text(AppStrings.btnResetDefaults),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: () async {
                              await state.updatePreferences(prefs.copyWith(
                                companyName: _companyCtrl.text.trim().isEmpty ? AppStrings.appTitle : _companyCtrl.text.trim(),
                                pdfFooterNote: _footerCtrl.text.trim(),
                              ));
                              if (context.mounted) AppSnackBar.showSuccess(context, message: AppStrings.msgSettingsSaved);
                            },
                            style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                            child: const Text(AppStrings.btnSave),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, AppPreferences prefs, {required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: AppTheme.scaled(16, prefs), fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

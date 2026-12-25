import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/app_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../providers/material_state.dart';
import 'shortcut_settings_panel.dart';

/// Full-width responsive Theme Studio, Font Size, UI Density & Business/PDF Settings screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _tab = 0; // 0 = Theme & Business, 1 = Keyboard Shortcuts
  late TextEditingController _companyCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _gstCtrl;
  late TextEditingController _currencyCtrl;
  late TextEditingController _hexCtrl;
  late TextEditingController _footerCtrl;
  late TextEditingController _ratePassCtrl;
  String _syncedHex = '';

  @override
  void initState() {
    super.initState();
    final p = context.read<LedgerState>().prefs;
    _companyCtrl = TextEditingController(text: p.companyName);
    _addressCtrl = TextEditingController(text: p.companyAddress);
    _phoneCtrl = TextEditingController(text: p.companyPhone);
    _gstCtrl = TextEditingController(text: p.companyGst);
    _currencyCtrl = TextEditingController(text: p.currencySymbol);
    _hexCtrl = TextEditingController(text: p.accentColorHex);
    _footerCtrl = TextEditingController(text: p.pdfFooterNote);
    _ratePassCtrl = TextEditingController(text: p.rateLockPassword);
    _syncedHex = p.accentColorHex;
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _gstCtrl.dispose();
    _currencyCtrl.dispose();
    _hexCtrl.dispose();
    _footerCtrl.dispose();
    _ratePassCtrl.dispose();
    super.dispose();
  }

  void _syncControllersFrom(AppPreferences p) {
    _companyCtrl.text = p.companyName;
    _addressCtrl.text = p.companyAddress;
    _phoneCtrl.text = p.companyPhone;
    _gstCtrl.text = p.companyGst;
    _currencyCtrl.text = p.currencySymbol;
    _hexCtrl.text = p.accentColorHex;
    _footerCtrl.text = p.pdfFooterNote;
    _ratePassCtrl.text = p.rateLockPassword;
    _syncedHex = p.accentColorHex;
  }

  Future<void> _saveSettings(LedgerState state, AppPreferences prefs) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'Save Settings?',
      message: 'Apply and save your company branding, PDF footer, and theme preferences.',
      confirmLabel: AppStrings.btnSave,
      icon: Icons.save_rounded,
      prefs: prefs,
    );
    if (!confirmed) return;
    await state.updatePreferences(prefs.copyWith(
      companyName: _companyCtrl.text.trim().isEmpty ? AppStrings.appTitle : _companyCtrl.text.trim(),
      companyAddress: _addressCtrl.text.trim(),
      companyPhone: _phoneCtrl.text.trim(),
      companyGst: _gstCtrl.text.trim(),
      currencySymbol: _currencyCtrl.text.trim().isEmpty ? '₹' : _currencyCtrl.text.trim(),
      pdfFooterNote: _footerCtrl.text.trim(),
      rateLockPassword: _ratePassCtrl.text.trim().isEmpty ? '1234' : _ratePassCtrl.text.trim(),
    ));
    if (mounted) AppSnackBar.showSuccess(context, message: AppStrings.msgSettingsSaved);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    if (_syncedHex != prefs.accentColorHex) {
      _hexCtrl.text = prefs.accentColorHex;
      _syncedHex = prefs.accentColorHex;
    }

    return AppShortcutScope(
      bindings: AppShortcuts.action(prefs, ShortcutAction.save, () => _saveSettings(state, prefs)),
      child: Column(
        children: [
        AppPageHeader(
          title: 'Theme Studio & Settings',
          subtitle: 'Customize appearance, typography scale, density, and PDF/company branding',
          icon: Icons.palette_rounded,
          prefs: prefs,
          actions: [
            if (_tab == 0) ...[
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await AppConfirmDialog.show(
                    context,
                    title: 'Reset to Defaults?',
                    message: 'This will restore the default Midnight Slate theme, Indigo accent, 95% font scale, and default branding.',
                    confirmLabel: AppStrings.btnResetDefaults,
                    confirmColor: AppTheme.amberGold,
                    icon: Icons.restart_alt_rounded,
                    prefs: prefs,
                  );
                  if (!ok) return;
                  const def = AppPreferences();
                  _syncControllersFrom(def);
                  await state.updatePreferences(def);
                  if (context.mounted) AppSnackBar.showSuccess(context, message: AppStrings.msgSettingsSaved);
                },
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: const Text(AppStrings.btnResetDefaults),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () => _saveSettings(state, prefs),
                icon: const Icon(Icons.save_rounded, size: 16),
                label: ShortcutButtonLabel(text: AppStrings.btnSave, action: ShortcutAction.save, prefs: prefs, onAccent: true),
                style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
              ),
            ],
          ],
          bottom: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, icon: Icon(Icons.palette_outlined, size: 16), label: Text('Theme & Business')),
              ButtonSegment(value: 1, icon: Icon(Icons.keyboard_rounded, size: 16), label: Text('Keyboard Shortcuts')),
            ],
            selected: {_tab},
            onSelectionChanged: (sel) => setState(() => _tab = sel.first),
          ),
        ),
        Expanded(
          child: _tab == 1
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: ShortcutSettingsPanel(),
                )
              : LayoutBuilder(
            builder: (ctx, constraints) {
              final narrow = constraints.maxWidth < 900;
              final leftPanel = _panel(
                context,
                prefs,
                title: 'Appearance, Density & Live Scaling',
                icon: Icons.tune_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppDropdown<String>(
                      label: 'Theme Palette',
                      value: AppTheme.themeLabels.containsKey(prefs.themeMode) ? prefs.themeMode : 'slate_dark',
                      prefs: prefs,
                      items: AppTheme.themeLabels.entries
                          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) state.updatePreferences(prefs.copyWith(themeMode: v));
                      },
                    ),
                    const SizedBox(height: 14),
                    AppDropdown<String>(
                      label: 'UI Density (Table Rows & Inputs)',
                      value: prefs.uiDensity,
                      prefs: prefs,
                      items: const [
                        DropdownMenuItem(value: 'compact', child: Text('Compact (Dense Excel View)')),
                        DropdownMenuItem(value: 'standard', child: Text('Standard (Balanced)')),
                        DropdownMenuItem(value: 'comfortable', child: Text('Comfortable (Spacious)')),
                      ],
                      onChanged: (v) {
                        if (v != null) state.updatePreferences(prefs.copyWith(uiDensity: v));
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Font Scale', style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppTheme.scaled(12, prefs, context))),
                        Text('${(prefs.fontScale * 100).round()}%', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                      ],
                    ),
                    Slider(
                      value: prefs.fontScale.clamp(0.80, 1.30),
                      min: 0.80,
                      max: 1.30,
                      divisions: 10,
                      onChanged: (v) => state.updatePreferences(prefs.copyWith(fontScale: double.parse(v.toStringAsFixed(2)))),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Corner Radius', style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppTheme.scaled(12, prefs, context))),
                        Text('${prefs.borderRadius.round()} px', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                      ],
                    ),
                    Slider(
                      value: prefs.borderRadius.clamp(4.0, 18.0),
                      min: 4,
                      max: 18,
                      divisions: 14,
                      onChanged: (v) => state.updatePreferences(prefs.copyWith(borderRadius: v.roundToDouble())),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        borderRadius: BorderRadius.circular(prefs.borderRadius),
                        border: Border.all(color: AppTheme.border(context, prefs)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Live Preview', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w700, color: AppTheme.textSecondary(context, prefs))),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppStatChip(label: 'Total', value: '${prefs.currencySymbol}16,500', color: accent, prefs: prefs),
                              AppStatusBadge(status: AppStrings.statusPaid, prefs: prefs),
                              AppStatusBadge(status: AppStrings.statusPartial, prefs: prefs),
                              AppStatusBadge(status: AppStrings.statusUnpaid, prefs: prefs),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );

              final rightPanel = _panel(
                context,
                prefs,
                title: 'Accent Colors & Business Branding',
                icon: Icons.color_lens_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Accent Color Palette', style: TextStyle(fontSize: AppTheme.scaled(12, prefs, context), fontWeight: FontWeight.w600, color: AppTheme.textSecondary(context, prefs))),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final hex in AppTheme.accentPalette)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              _hexCtrl.text = hex;
                              _syncedHex = hex;
                              state.updatePreferences(prefs.copyWith(accentColorHex: hex));
                            },
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppTheme.parseColor(hex),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: prefs.accentColorHex.toUpperCase() == hex.toUpperCase()
                                      ? (prefs.isDark ? Colors.white : Colors.black)
                                      : Colors.transparent,
                                  width: 2.2,
                                ),
                              ),
                              child: prefs.accentColorHex.toUpperCase() == hex.toUpperCase()
                                  ? Icon(Icons.check_rounded, size: 16, color: AppTheme.contrastText(AppTheme.parseColor(hex)))
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(width: 140, child: AppTextField(label: 'Custom Hex', controller: _hexCtrl, prefs: prefs)),
                        ElevatedButton(
                          onPressed: () {
                            var h = _hexCtrl.text.trim();
                            if (!h.startsWith('#')) h = '#$h';
                            if (RegExp(r'^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$').hasMatch(h)) {
                              final upper = h.toUpperCase();
                              _syncedHex = upper;
                              state.updatePreferences(prefs.copyWith(accentColorHex: upper));
                            } else {
                              AppSnackBar.showError(context, message: 'Invalid 6-digit hex code (e.g. #6366F1).');
                            }
                          },
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(flex: 3, child: AppTextField(label: 'Company Name (PDF Header)', controller: _companyCtrl, prefs: prefs)),
                        const SizedBox(width: 10),
                        Expanded(child: AppTextField(label: 'Currency', controller: _currencyCtrl, prefs: prefs)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: AppTextField(label: 'Phone', controller: _phoneCtrl, prefs: prefs)),
                        const SizedBox(width: 10),
                        Expanded(child: AppTextField(label: 'GSTIN', controller: _gstCtrl, prefs: prefs)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppTextField(label: 'Company Address', controller: _addressCtrl, prefs: prefs),
                    const SizedBox(height: 10),
                    AppTextField(label: 'PDF Footer Note', controller: _footerCtrl, prefs: prefs),
                    const SizedBox(height: 10),
                    AppTextField(
                      label: 'Rate Unlock Password (default: 1234)',
                      controller: _ratePassCtrl,
                      prefs: prefs,
                      hintText: 'Password required to unlock fixed rates',
                    ),
                  ],
                ),
              );

              return SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (narrow) ...[
                      leftPanel,
                      const SizedBox(height: 16),
                      rightPanel,
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: leftPanel),
                          const SizedBox(width: 16),
                          Expanded(child: rightPanel),
                        ],
                      ),
                    const SizedBox(height: 16),
                    _buildSecurityPanel(context, prefs),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
    );
  }

  Widget _buildSecurityPanel(BuildContext context, AppPreferences prefs) {
    final auth = context.watch<AuthProvider>();
    final timeout = auth.sessionTimeoutMinutes;
    return _panel(
      context,
      prefs,
      title: 'Security, Master Password & Auto-Lock',
      icon: Icons.security_rounded,
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            avatar: const Icon(Icons.person_outline, size: 16),
            label: Text(
              'Operator: ${auth.currentUser?.username ?? 'OMMAVTAR36'}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          DropdownButton<int>(
            value: const [-1, 0, 1, 5, 15, 30, 60].contains(timeout) ? timeout : 5,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: -1, child: Text('Auto-Lock: Never')),
              DropdownMenuItem(value: 0, child: Text('Auto-Lock: Immediate (Sleep)')),
              DropdownMenuItem(value: 1, child: Text('Auto-Lock: 1 min')),
              DropdownMenuItem(value: 5, child: Text('Auto-Lock: 5 min')),
              DropdownMenuItem(value: 15, child: Text('Auto-Lock: 15 min')),
              DropdownMenuItem(value: 30, child: Text('Auto-Lock: 30 min')),
              DropdownMenuItem(value: 60, child: Text('Auto-Lock: 60 min')),
            ],
            onChanged: (v) {
              if (v != null) auth.setSessionTimeoutMinutes(v);
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.key_rounded, size: 16),
            label: const Text('Change Master Password'),
            onPressed: () => _showChangePasswordDialog(context, auth),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: const Text('Logout'),
            onPressed: () => auth.logout(),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    AuthProvider auth,
  ) async {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Master Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: curCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current Password'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New Password (min 4 chars)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: confirmCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm New Password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (newCtrl.text.trim() != confirmCtrl.text.trim()) {
                AppSnackBar.showError(context, message: 'New passwords do not match.');
                return;
              }
              final ok = await auth.changeMasterPassword(
                curCtrl.text,
                newCtrl.text,
              );
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx);
                AppSnackBar.showSuccess(context, message: 'Master password updated.');
              } else {
                AppSnackBar.showError(
                  context,
                  message: 'Invalid current password or new password < 4 chars.',
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    curCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  Widget _panel(
    BuildContext context,
    AppPreferences prefs, {
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(fontSize: AppTheme.scaled(14, prefs), fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

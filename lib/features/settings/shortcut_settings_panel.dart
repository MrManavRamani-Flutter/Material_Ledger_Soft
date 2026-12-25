import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../models/app_preferences.dart';
import '../../providers/material_state.dart';

/// Full-featured Hotkeys & Keyboard Shortcuts Manager (like ProductionPulse).
class ShortcutSettingsPanel extends StatefulWidget {
  const ShortcutSettingsPanel({super.key});

  @override
  State<ShortcutSettingsPanel> createState() => _ShortcutSettingsPanelState();
}

class _ShortcutSettingsPanelState extends State<ShortcutSettingsPanel> {
  final _searchCtrl = TextEditingController();
  String _categoryFilter = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureShortcut(
    BuildContext context,
    LedgerState state,
    AppPreferences prefs,
    ShortcutAction action,
    Map<ShortcutAction, ShortcutBinding> currentMap,
  ) async {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    ShortcutBinding? captured = currentMap[action];

    final confirmed = await showDialog<ShortcutBinding>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            final conflict = captured == null
                ? null
                : currentMap.entries
                    .where((e) => e.key != action && e.value == captured)
                    .map((e) => e.key.label)
                    .firstOrNull;

            return KeyboardListener(
              focusNode: FocusNode()..requestFocus(),
              autofocus: true,
              onKeyEvent: (ev) {
                if (ev is! KeyDownEvent) return;
                final keyName = ShortcutBinding.nameForLogicalKey(ev.logicalKey);
                if (keyName == null) return;
                final hw = HardwareKeyboard.instance;
                setDlgState(() {
                  captured = ShortcutBinding(
                    keyName: keyName,
                    ctrl: hw.isControlPressed || hw.isMetaPressed,
                    shift: hw.isShiftPressed,
                    alt: hw.isAltPressed,
                  );
                });
              },
              child: AlertDialog(
                backgroundColor: AppTheme.cardBg(ctx, prefs),
                title: Text('Set Shortcut: ${action.label}'),
                content: SizedBox(
                  width: 400,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Press any key combination on your keyboard (e.g. Ctrl + S, F2, Alt + N).',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary(ctx, prefs)),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceSubtle(ctx, prefs),
                          borderRadius: BorderRadius.circular(prefs.borderRadius),
                          border: Border.all(color: accent, width: 1.5),
                        ),
                        child: Text(
                          captured?.displayLabel ?? 'Waiting for key...',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: accent),
                        ),
                      ),
                      if (conflict != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Warning: Already assigned to "$conflict".',
                          style: const TextStyle(color: AppTheme.amberGold, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: captured == null ? null : () => Navigator.pop(ctx, captured),
                    style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                    child: const Text('Apply'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed == null || !context.mounted) return;
    final next = Map<ShortcutAction, ShortcutBinding>.from(currentMap)..[action] = confirmed;
    await state.updatePreferences(prefs.copyWith(shortcutBindingsJson: AppShortcuts.encodeMap(next)));
    if (context.mounted) {
      AppSnackBar.showSuccess(context, message: 'Shortcut for "${action.label}" updated to ${confirmed.displayLabel}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final resolved = AppShortcuts.resolveAll(prefs);
    final customCount = ShortcutAction.values.where((a) => resolved[a] != ShortcutBinding.defaults[a]).length;

    final categories = ['All', 'Navigation', 'Lists & Registers', 'Forms & Data Entry'];
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = ShortcutAction.values.where((a) {
      if (_categoryFilter != 'All' && a.group != _categoryFilter) return false;
      if (q.isEmpty) return true;
      return a.label.toLowerCase().contains(q) ||
          a.group.toLowerCase().contains(q) ||
          resolved[a]!.displayLabel.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Toolbar: Highlight Toggle + Search + Category Pills + Reset All
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            borderRadius: BorderRadius.circular(prefs.borderRadius),
            border: Border.all(color: AppTheme.border(context, prefs)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.keyboard_rounded, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Text(
                        'Hotkeys & Keyboard Shortcuts Manager',
                        style: TextStyle(fontSize: AppTheme.scaled(14.5, prefs), fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$customCount Custom',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Highlight Keys on All Screens',
                            style: TextStyle(fontSize: AppTheme.scaled(12, prefs), fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 6),
                          Switch(
                            value: prefs.showShortcutHints,
                            activeThumbColor: accent,
                            onChanged: (v) => state.updatePreferences(prefs.copyWith(showShortcutHints: v)),
                          ),
                        ],
                      ),
                      OutlinedButton.icon(
                        onPressed: customCount == 0
                            ? null
                            : () async {
                                final ok = await AppConfirmDialog.show(
                                  context,
                                  title: 'Reset All Shortcuts?',
                                  message: 'Restore all keyboard shortcuts to their default Windows/macOS keys?',
                                  confirmLabel: 'Reset All',
                                  confirmColor: AppTheme.amberGold,
                                  icon: Icons.restart_alt_rounded,
                                  prefs: prefs,
                                );
                                if (!ok) return;
                                await state.updatePreferences(prefs.copyWith(shortcutBindingsJson: ''));
                                if (context.mounted) {
                                  AppSnackBar.showSuccess(context, message: 'All keyboard shortcuts reset to defaults.');
                                }
                              },
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        label: const Text('Reset All'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search action or key...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 16),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 15),
                                onPressed: () => setState(() => _searchCtrl.clear()),
                              )
                            : null,
                      ),
                    ),
                  ),
                  for (final cat in categories)
                    ChoiceChip(
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _categoryFilter == cat ? accent : AppTheme.textPrimary(context, prefs),
                        ),
                      ),
                      selected: _categoryFilter == cat,
                      checkmarkColor: accent,
                      selectedColor: accent.withValues(alpha: 0.18),
                      side: BorderSide(
                        color: _categoryFilter == cat ? accent : AppTheme.border(context, prefs),
                      ),
                      onSelected: (_) => setState(() => _categoryFilter = cat),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Full-Height Shortcuts Table
        Expanded(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              border: Border.all(color: AppTheme.border(context, prefs)),
            ),
            child: ExcelGridTable(
            prefs: prefs,
            emptyMessage: 'No shortcuts match your search.',
            columns: const [
              ExcelColumn(label: '#', flex: 5, align: TextAlign.center),
              ExcelColumn(label: 'Category', flex: 18),
              ExcelColumn(label: 'Action', flex: 33),
              ExcelColumn(label: 'Hotkey', flex: 16, align: TextAlign.center),
              ExcelColumn(label: 'Default', flex: 14, align: TextAlign.center),
              ExcelColumn(label: 'Manage', flex: 14, align: TextAlign.center),
            ],
            rows: [
              for (int idx = 0; idx < filtered.length; idx++)
                () {
                  final act = filtered[idx];
                  final binding = resolved[act]!;
                  final defBinding = ShortcutBinding.defaults[act]!;
                  final isDefault = binding == defBinding;
                  return [
                    Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
                    Text(act.group, style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
                    Text(act.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDefault ? 0.12 : 0.22),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: accent.withValues(alpha: 0.55)),
                      ),
                      child: Text(
                        binding.displayLabel,
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: AppTheme.textPrimary(context, prefs)),
                      ),
                    ),
                    Text(defBinding.displayLabel, style: TextStyle(color: AppTheme.textSecondary(context, prefs), fontSize: 11.5)),
                    Wrap(
                      spacing: 4,
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => _captureShortcut(context, state, prefs, act, resolved),
                          icon: const Icon(Icons.edit_outlined, size: 14),
                          label: const Text('Edit'),
                        ),
                        if (!isDefault)
                          IconButton(
                            tooltip: 'Reset to ${defBinding.displayLabel}',
                            icon: const Icon(Icons.restart_alt_rounded, size: 16),
                            onPressed: () async {
                              final next = Map<ShortcutAction, ShortcutBinding>.from(resolved)..[act] = defBinding;
                              await state.updatePreferences(prefs.copyWith(shortcutBindingsJson: AppShortcuts.encodeMap(next)));
                            },
                          ),
                      ],
                    ),
                  ];
                }(),
            ],
          ),
        ),
        ),
      ],
    );
  }
}

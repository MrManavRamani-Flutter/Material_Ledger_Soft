import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../models/app_preferences.dart';
import '../../providers/material_state.dart';

/// Settings panel allowing users to view, manually edit, and reset every keyboard shortcut.
class ShortcutSettingsPanel extends StatelessWidget {
  const ShortcutSettingsPanel({super.key});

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
                final ctrl = hw.isControlPressed || hw.isMetaPressed;
                final shift = hw.isShiftPressed;
                final alt = hw.isAltPressed;
                setDlgState(() {
                  captured = ShortcutBinding(
                    keyName: keyName,
                    ctrl: ctrl,
                    shift: shift,
                    alt: alt,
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
    final hasCustom = prefs.shortcutBindingsJson.trim().isNotEmpty;

    final groups = <String, List<ShortcutAction>>{};
    for (final a in ShortcutAction.values) {
      groups.putIfAbsent(a.group, () => []).add(a);
    }

    return Container(
      padding: const EdgeInsets.all(18),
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
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.keyboard_rounded, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'Keyboard Shortcuts (Windows / macOS)',
                    style: TextStyle(fontSize: AppTheme.scaled(14, prefs), fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: !hasCustom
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
                label: const Text('Reset All Shortcuts'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Click "Edit" on any shortcut to press a new key combination. Saved in database & included in JSON backups.',
            style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs), color: AppTheme.textSecondary(context, prefs)),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: SwitchListTile(
              dense: true,
              title: Text(
                'Highlight Shortcut Keys on All Screens',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTheme.scaled(12.5, prefs)),
              ),
              subtitle: Text(
                'Show key badges (Ctrl+S, Ctrl+N, Esc, etc.) on buttons and toolbars across the entire app.',
                style: TextStyle(fontSize: AppTheme.scaled(11, prefs), color: AppTheme.textSecondary(context, prefs)),
              ),
              value: prefs.showShortcutHints,
              activeThumbColor: accent,
              onChanged: (v) => state.updatePreferences(prefs.copyWith(showShortcutHints: v)),
            ),
          ),
          const SizedBox(height: 12),
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Text(g.key, style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 12.5)),
            ),
            for (final act in g.value)
              () {
                final binding = resolved[act]!;
                final isDefault = binding == ShortcutBinding.defaults[act];
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSubtle(context, prefs).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(prefs.borderRadius),
                    border: Border.all(color: AppTheme.border(context, prefs)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(act.label, style: TextStyle(fontSize: AppTheme.scaled(12, prefs), fontWeight: FontWeight.w600)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDefault ? AppTheme.cardBg(context, prefs) : accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: isDefault ? AppTheme.border(context, prefs) : accent),
                        ),
                        child: Text(
                          binding.displayLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                            color: isDefault ? null : accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _captureShortcut(context, state, prefs, act, resolved),
                        child: const Text('Edit'),
                      ),
                      if (!isDefault) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Reset to ${ShortcutBinding.defaults[act]!.displayLabel}',
                          icon: const Icon(Icons.restart_alt_rounded, size: 17),
                          onPressed: () async {
                            final next = Map<ShortcutAction, ShortcutBinding>.from(resolved)
                              ..[act] = ShortcutBinding.defaults[act]!;
                            await state.updatePreferences(prefs.copyWith(shortcutBindingsJson: AppShortcuts.encodeMap(next)));
                          },
                        ),
                      ],
                    ],
                  ),
                );
              }(),
          ],
        ],
      ),
    );
  }
}


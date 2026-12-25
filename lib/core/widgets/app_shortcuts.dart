import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Shared cross-platform keyboard shortcut helpers (Windows Ctrl + macOS Cmd/Ctrl).
abstract final class AppShortcuts {
  /// Binds a key with both Control (Windows/Linux) and Meta (macOS).
  static Map<ShortcutActivator, VoidCallback> mod(
    LogicalKeyboardKey key,
    VoidCallback action, {
    bool shift = false,
  }) {
    return {
      SingleActivator(key, control: true, shift: shift): action,
      SingleActivator(key, meta: true, shift: shift): action,
    };
  }

  /// Combines multiple shortcut maps into one.
  static Map<ShortcutActivator, VoidCallback> merge(
    List<Map<ShortcutActivator, VoidCallback>> parts,
  ) {
    final out = <ShortcutActivator, VoidCallback>{};
    for (final p in parts) {
      out.addAll(p);
    }
    return out;
  }

  /// Shows the Keyboard Shortcuts reference dialog (F1 or Ctrl+/).
  static Future<void> showHelpDialog(BuildContext context, AppPreferences prefs) {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    const sections = [
      (
        'Navigation (Global)',
        [
          ('Ctrl + 1', 'Challans & Ledger'),
          ('Ctrl + 2', 'Add Challan'),
          ('Ctrl + 3', 'Suppliers & Catalog'),
          ('Ctrl + 4', 'PDF Reports & Preview'),
          ('Ctrl + 5', 'Backup & Restore'),
          ('Ctrl + 6', 'Theme & Settings'),
          ('F1  /  Ctrl + /', 'Show Keyboard Shortcuts'),
        ],
      ),
      (
        'Lists & Registers',
        [
          ('Ctrl + F', 'Focus Search Box'),
          ('Ctrl + N', 'Add New (Challan / Supplier / Product)'),
          ('Ctrl + P', 'PDF Preview'),
          ('Ctrl + E', 'Export Excel / Edit'),
        ],
      ),
      (
        'Forms & Data Entry (No Mouse)',
        [
          ('Ctrl + S', 'Save / Update'),
          ('Ctrl + Enter', 'Add New Row (and focus it)'),
          ('Ctrl + N', 'Add New Row'),
          ('Tab / Shift + Tab', 'Move Next / Previous Field'),
          ('Up / Down + Enter', 'Select Product from Dropdown'),
          ('Esc', 'Close Dropdown / Go Back'),
        ],
      ),
    ];

    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx, prefs),
        title: Row(
          children: [
            Icon(Icons.keyboard_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            const Text('Keyboard Shortcuts (Windows / macOS)'),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final sec in sections) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 6),
                    child: Text(
                      sec.$1,
                      style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 13),
                    ),
                  ),
                  for (final item in sec.$2)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceSubtle(ctx, prefs),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: AppTheme.border(ctx, prefs)),
                            ),
                            child: Text(
                              item.$1,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(item.$2, style: const TextStyle(fontSize: 12.5))),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            child: const Text('Close (Esc)'),
          ),
        ],
      ),
    );
  }
}

/// Wraps a screen with keyboard shortcuts without interfering with text input.
class AppShortcutScope extends StatelessWidget {
  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;
  final bool autofocus;

  const AppShortcutScope({
    super.key,
    required this.bindings,
    required this.child,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(
        autofocus: autofocus,
        child: child,
      ),
    );
  }
}


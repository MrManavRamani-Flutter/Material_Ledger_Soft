import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// All customizable keyboard actions across Material Ledger.
enum ShortcutAction {
  navChallans('Navigation', 'Challans & Ledger'),
  navAddChallan('Navigation', 'Add Challan'),
  navSuppliers('Navigation', 'Suppliers & Catalog'),
  navReports('Navigation', 'PDF Reports & Preview'),
  navBackup('Navigation', 'Backup & Restore'),
  navSettings('Navigation', 'Theme & Settings'),
  showHelp('Navigation', 'Show Keyboard Shortcuts'),
  search('Lists & Registers', 'Focus Search Box'),
  newItem('Lists & Registers', 'Add New (Challan / Supplier / Product)'),
  pdfPreview('Lists & Registers', 'PDF Preview'),
  exportOrEdit('Lists & Registers', 'Export Excel / Edit Item'),
  save('Forms & Data Entry', 'Save / Update / Export Backup'),
  addRow('Forms & Data Entry', 'Add New Row (and focus it)'),
  openFile('Forms & Data Entry', 'Open / Choose Restore File'),
  back('Forms & Data Entry', 'Close Dialog / Go Back');

  final String group;
  final String label;
  const ShortcutAction(this.group, this.label);
}

/// Immutable, serializable keyboard shortcut binding.
class ShortcutBinding {
  final String keyName;
  final bool ctrl;
  final bool shift;
  final bool alt;

  const ShortcutBinding({
    required this.keyName,
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  static const Map<ShortcutAction, ShortcutBinding> defaults = {
    ShortcutAction.navChallans: ShortcutBinding(keyName: '1', ctrl: true),
    ShortcutAction.navAddChallan: ShortcutBinding(keyName: '2', ctrl: true),
    ShortcutAction.navSuppliers: ShortcutBinding(keyName: '3', ctrl: true),
    ShortcutAction.navReports: ShortcutBinding(keyName: '4', ctrl: true),
    ShortcutAction.navBackup: ShortcutBinding(keyName: '5', ctrl: true),
    ShortcutAction.navSettings: ShortcutBinding(keyName: '6', ctrl: true),
    ShortcutAction.showHelp: ShortcutBinding(keyName: 'F1'),
    ShortcutAction.search: ShortcutBinding(keyName: 'F', ctrl: true),
    ShortcutAction.newItem: ShortcutBinding(keyName: 'N', ctrl: true),
    ShortcutAction.pdfPreview: ShortcutBinding(keyName: 'P', ctrl: true),
    ShortcutAction.exportOrEdit: ShortcutBinding(keyName: 'E', ctrl: true),
    ShortcutAction.save: ShortcutBinding(keyName: 'S', ctrl: true),
    ShortcutAction.addRow: ShortcutBinding(keyName: 'Enter', ctrl: true),
    ShortcutAction.openFile: ShortcutBinding(keyName: 'O', ctrl: true),
    ShortcutAction.back: ShortcutBinding(keyName: 'Esc'),
  };

  static final Map<String, LogicalKeyboardKey> _keyMap = {
    'A': LogicalKeyboardKey.keyA,
    'B': LogicalKeyboardKey.keyB,
    'C': LogicalKeyboardKey.keyC,
    'D': LogicalKeyboardKey.keyD,
    'E': LogicalKeyboardKey.keyE,
    'F': LogicalKeyboardKey.keyF,
    'G': LogicalKeyboardKey.keyG,
    'H': LogicalKeyboardKey.keyH,
    'I': LogicalKeyboardKey.keyI,
    'J': LogicalKeyboardKey.keyJ,
    'K': LogicalKeyboardKey.keyK,
    'L': LogicalKeyboardKey.keyL,
    'M': LogicalKeyboardKey.keyM,
    'N': LogicalKeyboardKey.keyN,
    'O': LogicalKeyboardKey.keyO,
    'P': LogicalKeyboardKey.keyP,
    'Q': LogicalKeyboardKey.keyQ,
    'R': LogicalKeyboardKey.keyR,
    'S': LogicalKeyboardKey.keyS,
    'T': LogicalKeyboardKey.keyT,
    'U': LogicalKeyboardKey.keyU,
    'V': LogicalKeyboardKey.keyV,
    'W': LogicalKeyboardKey.keyW,
    'X': LogicalKeyboardKey.keyX,
    'Y': LogicalKeyboardKey.keyY,
    'Z': LogicalKeyboardKey.keyZ,
    '0': LogicalKeyboardKey.digit0,
    '1': LogicalKeyboardKey.digit1,
    '2': LogicalKeyboardKey.digit2,
    '3': LogicalKeyboardKey.digit3,
    '4': LogicalKeyboardKey.digit4,
    '5': LogicalKeyboardKey.digit5,
    '6': LogicalKeyboardKey.digit6,
    '7': LogicalKeyboardKey.digit7,
    '8': LogicalKeyboardKey.digit8,
    '9': LogicalKeyboardKey.digit9,
    'F1': LogicalKeyboardKey.f1,
    'F2': LogicalKeyboardKey.f2,
    'F3': LogicalKeyboardKey.f3,
    'F4': LogicalKeyboardKey.f4,
    'F5': LogicalKeyboardKey.f5,
    'F6': LogicalKeyboardKey.f6,
    'F7': LogicalKeyboardKey.f7,
    'F8': LogicalKeyboardKey.f8,
    'F9': LogicalKeyboardKey.f9,
    'F10': LogicalKeyboardKey.f10,
    'F11': LogicalKeyboardKey.f11,
    'F12': LogicalKeyboardKey.f12,
    'Enter': LogicalKeyboardKey.enter,
    'Esc': LogicalKeyboardKey.escape,
    'Tab': LogicalKeyboardKey.tab,
    'Space': LogicalKeyboardKey.space,
    '/': LogicalKeyboardKey.slash,
    '←': LogicalKeyboardKey.arrowLeft,
    '→': LogicalKeyboardKey.arrowRight,
    '↑': LogicalKeyboardKey.arrowUp,
    '↓': LogicalKeyboardKey.arrowDown,
  };

  static String? nameForLogicalKey(LogicalKeyboardKey key) {
    for (final e in _keyMap.entries) {
      if (e.value == key) return e.key;
    }
    return null;
  }

  LogicalKeyboardKey get logicalKey => _keyMap[keyName] ?? LogicalKeyboardKey.keyS;

  String get displayLabel {
    final parts = <String>[
      if (ctrl) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      keyName,
    ];
    return parts.join(' + ');
  }

  Map<ShortcutActivator, VoidCallback> toActivators(VoidCallback action) {
    final k = logicalKey;
    if (ctrl) {
      return {
        SingleActivator(k, control: true, shift: shift, alt: alt): action,
        SingleActivator(k, meta: true, shift: shift, alt: alt): action,
      };
    }
    return {
      SingleActivator(k, shift: shift, alt: alt): action,
    };
  }

  Map<String, dynamic> toJson() => {
        'k': keyName,
        if (ctrl) 'c': true,
        if (shift) 's': true,
        if (alt) 'a': true,
      };

  factory ShortcutBinding.fromJson(Map<String, dynamic> map, ShortcutBinding fallback) {
    final k = (map['k'] ?? '').toString();
    if (!_keyMap.containsKey(k)) return fallback;
    return ShortcutBinding(
      keyName: k,
      ctrl: map['c'] == true,
      shift: map['s'] == true,
      alt: map['a'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShortcutBinding &&
      other.keyName == keyName &&
      other.ctrl == ctrl &&
      other.shift == shift &&
      other.alt == alt;

  @override
  int get hashCode => Object.hash(keyName, ctrl, shift, alt);
}

/// Shared cross-platform keyboard shortcut helpers (Windows Ctrl + macOS Cmd/Ctrl).
abstract final class AppShortcuts {
  /// Parses custom shortcut map from [AppPreferences.shortcutBindingsJson], falling back to defaults.
  static Map<ShortcutAction, ShortcutBinding> resolveAll(AppPreferences prefs) {
    final result = Map<ShortcutAction, ShortcutBinding>.from(ShortcutBinding.defaults);
    final raw = prefs.shortcutBindingsJson.trim();
    if (raw.isEmpty) return result;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final action in ShortcutAction.values) {
          final entry = decoded[action.name];
          if (entry is Map) {
            result[action] = ShortcutBinding.fromJson(
              Map<String, dynamic>.from(entry),
              ShortcutBinding.defaults[action]!,
            );
          }
        }
      }
    } catch (_) {}
    return result;
  }

  static String encodeMap(Map<ShortcutAction, ShortcutBinding> map) {
    final out = <String, dynamic>{};
    for (final e in map.entries) {
      if (e.value != ShortcutBinding.defaults[e.key]) {
        out[e.key.name] = e.value.toJson();
      }
    }
    return out.isEmpty ? '' : jsonEncode(out);
  }

  /// Returns the display label for a specific action from current preferences.
  static String label(AppPreferences prefs, ShortcutAction action) {
    return resolveAll(prefs)[action]?.displayLabel ?? ShortcutBinding.defaults[action]!.displayLabel;
  }

  /// Binds a single [ShortcutAction] using the user's configured key in [prefs].
  static Map<ShortcutActivator, VoidCallback> action(
    AppPreferences prefs,
    ShortcutAction action,
    VoidCallback callback,
  ) {
    final binding = resolveAll(prefs)[action] ?? ShortcutBinding.defaults[action]!;
    return binding.toActivators(callback);
  }

  /// Binds a fixed key with both Control (Windows/Linux) and Meta (macOS).
  static Map<ShortcutActivator, VoidCallback> mod(
    LogicalKeyboardKey key,
    VoidCallback callback, {
    bool shift = false,
  }) {
    return {
      SingleActivator(key, control: true, shift: shift): callback,
      SingleActivator(key, meta: true, shift: shift): callback,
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

  /// Smoothly scrolls a form row into view when navigating with Up/Down arrows or adding a row.
  static void scrollRowIntoView(GlobalKey rowKey, {int delta = 1}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = rowKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          alignmentPolicy: delta < 0
              ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
              : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  /// Shows the live Keyboard Shortcuts reference dialog (F1 or Ctrl+/).
  static Future<void> showHelpDialog(BuildContext context, AppPreferences prefs) {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final resolved = resolveAll(prefs);
    final groups = <String, List<ShortcutAction>>{};
    for (final a in ShortcutAction.values) {
      groups.putIfAbsent(a.group, () => []).add(a);
    }

    return showDialog<void>(
      context: context,
      builder: (ctx) => CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(ctx)},
        child: Focus(
          autofocus: true,
          child: AlertDialog(
            backgroundColor: AppTheme.cardBg(ctx, prefs),
            title: Row(
              children: [
                Icon(Icons.keyboard_rounded, color: accent, size: 20),
                const SizedBox(width: 8),
                const Text('Keyboard Shortcuts (Customizable in Settings)'),
              ],
            ),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final g in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(
                          g.key,
                          style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 13),
                        ),
                      ),
                      for (final act in g.value)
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
                                  resolved[act]!.displayLabel,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(act.label, style: const TextStyle(fontSize: 12.5))),
                            ],
                          ),
                        ),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 4),
                      child: Text(
                        'Built-in Input Navigation',
                        style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 13),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 3),
                      child: Text('• Tab / Shift + Tab: Move between fields', style: TextStyle(fontSize: 12)),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 3),
                      child: Text('• Up / Down + Enter: Select Product from Autocomplete', style: TextStyle(fontSize: 12)),
                    ),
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
        ),
      ),
    );
  }
}

/// Reusable pill badge that highlights a live keyboard shortcut on buttons/toolbars.
class ShortcutKeyBadge extends StatelessWidget {
  final AppPreferences prefs;
  final ShortcutAction action;
  final bool onAccent;

  const ShortcutKeyBadge({
    super.key,
    required this.prefs,
    required this.action,
    this.onAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!prefs.showShortcutHints) return const SizedBox.shrink();
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final label = AppShortcuts.label(prefs, action);
    final contrast = AppTheme.contrastText(accent);
    final fg = onAccent ? contrast : AppTheme.textPrimary(context, prefs);
    final bg = onAccent
        ? contrast.withValues(alpha: 0.24)
        : accent.withValues(alpha: 0.16);
    final border = onAccent
        ? contrast.withValues(alpha: 0.55)
        : accent.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Button label that displays the action text alongside its highlighted shortcut badge.
class ShortcutButtonLabel extends StatelessWidget {
  final String text;
  final ShortcutAction action;
  final AppPreferences prefs;
  final bool onAccent;

  const ShortcutButtonLabel({
    super.key,
    required this.text,
    required this.action,
    required this.prefs,
    this.onAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!prefs.showShortcutHints) return Text(text);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text),
        const SizedBox(width: 7),
        ShortcutKeyBadge(prefs: prefs, action: action, onAccent: onAccent),
      ],
    );
  }
}

/// Horizontal hotkey hint strip shown below headers during data entry (like ProductionPulse).
class ShortcutHintStrip extends StatelessWidget {
  final AppPreferences prefs;
  final List<(String key, String label)> hints;

  const ShortcutHintStrip({
    super.key,
    required this.prefs,
    required this.hints,
  });

  @override
  Widget build(BuildContext context) {
    if (!prefs.showShortcutHints || hints.isEmpty) return const SizedBox.shrink();
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final h in hints)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: accent.withValues(alpha: 0.55), width: 0.9),
                  ),
                  child: Text(
                    h.$1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary(context, prefs),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  h.$2,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary(context, prefs),
                  ),
                ),
              ],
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
    this.autofocus = true,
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

/// Data-entry cell TextField with Up/Down row jumping, Ctrl/Alt+Left/Right column navigation, and Enter-to-next.
class AppCellTextField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final bool readOnly;
  final bool isDense;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<int>? onRowMove;
  final VoidCallback? onSubmitted;

  const AppCellTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.readOnly = false,
    this.isDense = false,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onChanged,
    this.onRowMove,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        if (onRowMove != null) const SingleActivator(LogicalKeyboardKey.arrowUp): () => onRowMove!(-1),
        if (onRowMove != null) const SingleActivator(LogicalKeyboardKey.arrowDown): () => onRowMove!(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, control: true): () => FocusScope.of(context).previousFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true): () => FocusScope.of(context).nextFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () => FocusScope.of(context).previousFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () => FocusScope.of(context).nextFocus(),
      },
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        readOnly: readOnly,
        textInputAction: TextInputAction.next,
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        onSubmitted: (_) => onSubmitted != null ? onSubmitted!() : FocusScope.of(context).nextFocus(),
        onChanged: onChanged,
        decoration: InputDecoration(hintText: hintText, isDense: isDense),
      ),
    );
  }
}

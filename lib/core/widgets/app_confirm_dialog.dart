import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Reusable confirmation dialog for Update, Delete, Restore, and Reset actions.
class AppConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final Color? confirmColor;
  final IconData icon;
  final AppPreferences prefs;

  const AppConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.prefs,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.confirmColor,
    this.icon = Icons.help_outline_rounded,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required AppPreferences prefs,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    Color? confirmColor,
    IconData icon = Icons.help_outline_rounded,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AppConfirmDialog(
        title: title,
        message: message,
        prefs: prefs,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        confirmColor: confirmColor,
        icon: icon,
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final accent = confirmColor ?? AppTheme.parseColor(prefs.accentColorHex);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () => Navigator.pop(context, true),
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () => Navigator.pop(context, true),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(context, false),
      },
      child: Focus(
        autofocus: true,
        child: AlertDialog(
      backgroundColor: AppTheme.cardBg(context, prefs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        side: BorderSide(color: AppTheme.border(context, prefs)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: AppTheme.scaled(14.5, prefs),
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(context, prefs),
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Text(
          message,
          style: TextStyle(
            fontSize: AppTheme.scaled(12.5, prefs),
            color: AppTheme.textSecondary(context, prefs),
            height: 1.45,
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: AppTheme.contrastText(accent),
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
    ),
    );
  }
}


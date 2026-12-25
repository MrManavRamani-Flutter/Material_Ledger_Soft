import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Password verification dialog required before unlocking/modifying a fixed rate.
class AppPasswordDialog {
  static Future<bool> verify(
    BuildContext context, {
    required AppPreferences prefs,
    String title = 'Unlock Fixed Rate',
    String message = 'Enter rate unlock password to modify the fixed rate.',
  }) async {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final ctrl = TextEditingController();
    bool obscure = true;
    String? error;

    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) {
            void submit() {
              if (ctrl.text.trim() == prefs.rateLockPassword) {
                Navigator.pop(ctx, true);
              } else {
                setDlgState(() => error = 'Incorrect password. Please try again.');
              }
            }

            return CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(ctx, false),
              },
              child: AlertDialog(
                backgroundColor: AppTheme.cardBg(ctx, prefs),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  side: BorderSide(color: AppTheme.border(ctx, prefs)),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.lock_rounded, color: accent, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(fontSize: AppTheme.scaled(14.5, prefs), fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                content: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        message,
                        style: TextStyle(fontSize: AppTheme.scaled(12, prefs), color: AppTheme.textSecondary(ctx, prefs)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ctrl,
                        autofocus: true,
                        obscureText: obscure,
                        onSubmitted: (_) => submit(),
                        onChanged: (_) {
                          if (error != null) setDlgState(() => error = null);
                        },
                        decoration: InputDecoration(
                          labelText: 'Password',
                          hintText: 'Enter password...',
                          errorText: error,
                          suffixIcon: IconButton(
                            icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                            onPressed: () => setDlgState(() => obscure = !obscure),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel (Esc)'),
                  ),
                  ElevatedButton(
                    onPressed: submit,
                    style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                    child: const Text('Unlock (Enter)'),
                  ),
                ],
              ),
            );
          },
        ),
      );
      return result == true;
    } finally {
      ctrl.dispose();
    }
  }
}


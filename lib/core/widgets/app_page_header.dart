import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Consistent responsive top header bar for screens with wrapping actions and optional 2nd-line content.
class AppPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> actions;
  final Widget? bottom;
  final AppPreferences prefs;

  const AppPageHeader({
    super.key,
    required this.title,
    required this.prefs,
    this.subtitle,
    this.icon,
    this.actions = const [],
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppTheme.isCompactScreen(context) ? 12 : 16,
        10,
        AppTheme.isCompactScreen(context) ? 12 : 16,
        10,
      ),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 17, color: accent),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: AppTheme.scaled(15, prefs, context),
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary(context, prefs),
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: AppTheme.scaled(11, prefs, context),
                            color: AppTheme.textSecondary(context, prefs),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (actions.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 10),
            bottom!,
          ],
        ],
      ),
    );
  }
}

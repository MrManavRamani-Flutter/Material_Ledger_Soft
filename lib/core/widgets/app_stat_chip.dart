import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Compact KPI / summary chip for toolbars and headers.
class AppStatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final AppPreferences prefs;

  const AppStatChip({
    super.key,
    required this.label,
    required this.value,
    required this.prefs,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textPrimary(context, prefs);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: AppTheme.scaled(11, prefs),
              color: AppTheme.textSecondary(context, prefs),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: AppTheme.scaled(11.5, prefs),
              color: c,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}


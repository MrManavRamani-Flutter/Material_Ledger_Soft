import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';
import '../constants/app_strings.dart';
import '../theme/app_theme.dart';

/// Color-coded payment status pill badge.
class AppStatusBadge extends StatelessWidget {
  final String status;
  final AppPreferences prefs;

  const AppStatusBadge({super.key, required this.status, required this.prefs});

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (status == AppStrings.statusPaid) {
      color = AppTheme.successGreen;
    } else if (status == AppStrings.statusPartial) {
      color = AppTheme.amberGold;
    } else {
      color = AppTheme.dangerRed;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: AppTheme.scaled(10.5, prefs),
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}


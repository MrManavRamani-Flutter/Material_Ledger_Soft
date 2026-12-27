import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';
import '../utils/date_parse_utils.dart';
import 'app_dropdown.dart';

enum DateFilterMode { all, single, month, range }

/// Immutable date filter state supporting All, Single Date, Month, and Date Range.
class DateFilterValue {
  final DateFilterMode mode;
  final DateTime? singleDate;
  final DateTime? month;
  final DateTimeRange? range;

  const DateFilterValue({
    this.mode = DateFilterMode.all,
    this.singleDate,
    this.month,
    this.range,
  });

  static const DateFilterValue all = DateFilterValue();

  bool get isActive => mode != DateFilterMode.all;

  bool matches(DateTime date) {
    final d = DateParseUtils.dateOnly(date);
    switch (mode) {
      case DateFilterMode.all:
        return true;
      case DateFilterMode.single:
        if (singleDate == null) return true;
        return d == DateParseUtils.dateOnly(singleDate!);
      case DateFilterMode.month:
        if (month == null) return true;
        return d.year == month!.year && d.month == month!.month;
      case DateFilterMode.range:
        if (range == null) return true;
        return !d.isBefore(DateParseUtils.dateOnly(range!.start)) &&
            !d.isAfter(DateParseUtils.dateOnly(range!.end));
    }
  }

  String label() {
    switch (mode) {
      case DateFilterMode.all:
        return 'All Dates';
      case DateFilterMode.single:
        return singleDate == null ? 'Pick Date' : DateFormat('dd-MM-yyyy').format(singleDate!);
      case DateFilterMode.month:
        return month == null ? 'Pick Month' : DateFormat('MMM yyyy').format(month!);
      case DateFilterMode.range:
        if (range == null) return 'Pick Range';
        return '${DateParseUtils.formatDmy(range!.start)} → ${DateParseUtils.formatDmy(range!.end)}';
    }
  }

  String cacheKey() =>
      '${mode.name}|${singleDate?.toIso8601String()}|${month?.year}-${month?.month}|${range?.start.toIso8601String()}-${range?.end.toIso8601String()}';
}

/// Reusable Date Filter Mode dropdown + Picker button (Single Date, Month, Range).
class DateFilterControls extends StatelessWidget {
  final DateFilterValue value;
  final ValueChanged<DateFilterValue> onChanged;
  final AppPreferences prefs;
  final bool compact;

  const DateFilterControls({
    super.key,
    required this.value,
    required this.onChanged,
    required this.prefs,
    this.compact = false,
  });

  Future<void> _pickForMode(BuildContext context, DateFilterMode mode) async {
    final now = DateTime.now();
    switch (mode) {
      case DateFilterMode.all:
        onChanged(DateFilterValue.all);
        return;
      case DateFilterMode.single:
        final picked = await showDatePicker(
          context: context,
          initialDate: value.singleDate ?? now,
          firstDate: DateTime(2015),
          lastDate: DateTime(2050),
        );
        if (picked != null) {
          onChanged(DateFilterValue(mode: DateFilterMode.single, singleDate: picked));
        } else if (value.mode != DateFilterMode.single) {
          onChanged(DateFilterValue(mode: DateFilterMode.single, singleDate: now));
        }
        return;
      case DateFilterMode.month:
        final picked = await showMonthPickerDialog(
          context,
          initial: value.month ?? now,
          prefs: prefs,
        );
        if (picked != null) {
          onChanged(DateFilterValue(mode: DateFilterMode.month, month: picked));
        } else if (value.mode != DateFilterMode.month) {
          onChanged(DateFilterValue(mode: DateFilterMode.month, month: DateTime(now.year, now.month)));
        }
        return;
      case DateFilterMode.range:
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2015),
          lastDate: DateTime(2050),
          initialDateRange: value.range,
        );
        if (picked != null) {
          onChanged(DateFilterValue(mode: DateFilterMode.range, range: picked));
        } else if (value.mode != DateFilterMode.range && value.range != null) {
          onChanged(DateFilterValue(mode: DateFilterMode.range, range: value.range));
        }
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        SizedBox(
          width: compact ? 138 : 150,
          child: AppDropdown<DateFilterMode>(
            label: 'Date Filter',
            value: value.mode,
            prefs: prefs,
            items: const [
              DropdownMenuItem(value: DateFilterMode.all, child: Text('All Dates')),
              DropdownMenuItem(value: DateFilterMode.single, child: Text('Single Date')),
              DropdownMenuItem(value: DateFilterMode.month, child: Text('Pick Month')),
              DropdownMenuItem(value: DateFilterMode.range, child: Text('Date Range')),
            ],
            onChanged: (m) {
              if (m != null) _pickForMode(context, m);
            },
          ),
        ),
        if (value.mode != DateFilterMode.all)
          OutlinedButton.icon(
            onPressed: () => _pickForMode(context, value.mode),
            icon: Icon(
              value.mode == DateFilterMode.month
                  ? Icons.calendar_view_month_rounded
                  : value.mode == DateFilterMode.single
                      ? Icons.today_rounded
                      : Icons.date_range_rounded,
              size: 16,
              color: accent,
            ),
            label: Text(value.label()),
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: BorderSide(color: accent),
            ),
          ),
      ],
    );
  }
}

/// Clean Month & Year picker dialog.
Future<DateTime?> showMonthPickerDialog(
  BuildContext context, {
  required DateTime initial,
  required AppPreferences prefs,
}) async {
  int year = initial.year;
  int selectedMonth = initial.month;
  final accent = AppTheme.parseColor(prefs.accentColorHex);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Select Month', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setDlg(() => year--),
                ),
                Text('$year', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent)),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setDlg(() => year++),
                ),
              ],
            ),
          ],
        ),
        content: SizedBox(
          width: 300,
          child: GridView.builder(
            shrinkWrap: true,
            itemCount: 12,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.2,
            ),
            itemBuilder: (_, idx) {
              final m = idx + 1;
              final isSel = m == selectedMonth;
              return ElevatedButton(
                onPressed: () => Navigator.pop(ctx, DateTime(year, m)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isSel ? accent : AppTheme.surfaceSubtle(ctx, prefs),
                  foregroundColor: isSel ? AppTheme.contrastText(accent) : AppTheme.textPrimary(ctx, prefs),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(months[idx], style: const TextStyle(fontWeight: FontWeight.w700)),
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ],
      ),
    ),
  );
}


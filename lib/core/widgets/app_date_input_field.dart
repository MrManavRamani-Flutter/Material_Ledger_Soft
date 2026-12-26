import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Auto-formats DD/MM/YYYY as the user types while preserving cursor position
/// when editing or deleting in the middle of the date.
class DateSlashTextFormatter extends TextInputFormatter {
  const DateSlashTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    final selEnd = newValue.selection.end.clamp(0, raw.length);

    // Count how many digits appear before the cursor in the new raw text
    int digitsBeforeCursor = 0;
    for (int i = 0; i < selEnd; i++) {
      final code = raw.codeUnitAt(i);
      if (code >= 48 && code <= 57) digitsBeforeCursor++;
    }

    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final clipped = digits.length > 8 ? digits.substring(0, 8) : digits;

    final buf = StringBuffer();
    int targetCursor = 0;
    int seenDigits = 0;

    for (int i = 0; i < clipped.length; i++) {
      if (i == 2 || i == 4) {
        buf.write('/');
        if (seenDigits <= digitsBeforeCursor && i == digitsBeforeCursor && raw.length >= oldValue.text.length) {
          targetCursor = buf.length;
        }
      }
      buf.write(clipped[i]);
      seenDigits++;
      if (seenDigits == digitsBeforeCursor) {
        targetCursor = buf.length;
      }
    }
    if (digitsBeforeCursor == 0) targetCursor = 0;

    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: targetCursor.clamp(0, formatted.length)),
    );
  }
}

/// Editable DD/MM/YYYY date input with auto-slash formatting and a calendar picker button beside it.
class AppDateInputField extends StatefulWidget {
  final String label;
  final DateTime value;
  final AppPreferences prefs;
  final ValueChanged<DateTime> onChanged;
  final bool autofocus;

  const AppDateInputField({
    super.key,
    required this.label,
    required this.value,
    required this.prefs,
    required this.onChanged,
    this.autofocus = false,
  });

  @override
  State<AppDateInputField> createState() => _AppDateInputFieldState();
}

class _AppDateInputFieldState extends State<AppDateInputField> {
  static final _fmt = DateFormat('dd/MM/yyyy');
  late final TextEditingController _ctrl;
  late DateTime _lastSynced;

  @override
  void initState() {
    super.initState();
    _lastSynced = widget.value;
    _ctrl = TextEditingController(text: _fmt.format(widget.value));
  }

  @override
  void didUpdateWidget(covariant AppDateInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.year != _lastSynced.year ||
        widget.value.month != _lastSynced.month ||
        widget.value.day != _lastSynced.day) {
      _lastSynced = widget.value;
      final text = _fmt.format(widget.value);
      if (_ctrl.text != text) {
        _ctrl.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _tryParseAndNotify(String text) {
    if (text.length != 10) return;
    final parts = text.split('/');
    if (parts.length != 3) return;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null || y < 2000 || y > 2099 || m < 1 || m > 12 || d < 1 || d > 31) return;
    final parsed = DateTime(y, m, d);
    if (parsed.year == y && parsed.month == m && parsed.day == d) {
      _lastSynced = parsed;
      widget.onChanged(parsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.parseColor(widget.prefs.accentColorHex);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: AppTheme.scaled(11.5, widget.prefs, context),
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary(context, widget.prefs),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 124,
              child: TextField(
                controller: _ctrl,
                autofocus: widget.autofocus,
                keyboardType: TextInputType.datetime,
                textInputAction: TextInputAction.next,
                inputFormatters: const [DateSlashTextFormatter()],
                onChanged: _tryParseAndNotify,
                onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                decoration: const InputDecoration(
                  hintText: 'DD/MM/YYYY',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Focus(
              skipTraversal: true,
              descendantsAreFocusable: false,
              child: IconButton(
                tooltip: 'Pick Date',
                icon: Icon(Icons.calendar_today_rounded, size: 17, color: accent),
                onPressed: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: widget.value,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2050),
                  );
                  if (p != null && mounted) {
                    _lastSynced = p;
                    _ctrl.text = _fmt.format(p);
                    widget.onChanged(p);
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}


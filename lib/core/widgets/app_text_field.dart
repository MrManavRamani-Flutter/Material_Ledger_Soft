import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

class AppTextField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final AppPreferences prefs;
  final String? hintText;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final bool readOnly;

  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.prefs,
    this.hintText,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.onChanged,
    this.readOnly = false,
  });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.parseColor(widget.prefs.accentColorHex);
    final border = AppTheme.border(context, widget.prefs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: AppTheme.scaled(12, widget.prefs),
            fontWeight: FontWeight.w600,
            color: _focused ? accent : AppTheme.textSecondary(context, widget.prefs),
          ),
        ),
        const SizedBox(height: 5),
        Focus(
          skipTraversal: true,
          onFocusChange: (f) => setState(() => _focused = f),
          child: TextFormField(
            controller: widget.controller,
            readOnly: widget.readOnly,
            keyboardType: widget.keyboardType,
            inputFormatters: widget.inputFormatters,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
            onChanged: widget.onChanged,
            style: TextStyle(
              fontSize: AppTheme.scaled(13, widget.prefs),
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary(context, widget.prefs),
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              filled: true,
              fillColor: AppTheme.surfaceSubtle(context, widget.prefs),
              contentPadding: AppTheme.cellPadding(widget.prefs),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.prefs.borderRadius),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.prefs.borderRadius),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.prefs.borderRadius),
                borderSide: BorderSide(color: accent, width: 1.8),
              ),
            ),
          ),
        ),
      ],
    );
  }
}


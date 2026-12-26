import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Inline `(unit)` pill shown inside the Product field once a product is selected.
class ProductUnitBadge extends StatelessWidget {
  final String unit;
  final AppPreferences prefs;
  final Color accent;

  const ProductUnitBadge({
    super.key,
    required this.unit,
    required this.prefs,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    if (unit.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Center(
        widthFactor: 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Text(
            '(${unit.trim()})',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared Autocomplete dropdown showing `PRODUCT (unit)` with Up/Down highlight.
Widget buildProductUnitOptionsView({
  required BuildContext context,
  required AutocompleteOnSelected<String> onSelected,
  required Iterable<String> options,
  required Map<String, String> unitMap,
  required AppPreferences prefs,
  required Color accent,
}) {
  final list = options.toList();
  return Align(
    alignment: Alignment.topLeft,
    child: Material(
      elevation: 6,
      color: AppTheme.cardBg(context, prefs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        side: BorderSide(color: AppTheme.border(context, prefs)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220, maxWidth: 380),
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 4),
          shrinkWrap: true,
          itemCount: list.length,
          itemBuilder: (ctx, idx) {
            final opt = list[idx];
            final unit = unitMap[opt.toUpperCase()] ?? '';
            final highlighted = AutocompleteHighlightedOption.of(ctx) == idx;
            return InkWell(
              onTap: () => onSelected(opt),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                color: highlighted ? accent.withValues(alpha: 0.16) : null,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        opt,
                        style: TextStyle(
                          fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                          fontSize: AppTheme.scaled(12, prefs),
                        ),
                      ),
                    ),
                    if (unit.isNotEmpty)
                      Text(
                        '($unit)',
                        style: TextStyle(
                          fontSize: AppTheme.scaled(11.5, prefs),
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}


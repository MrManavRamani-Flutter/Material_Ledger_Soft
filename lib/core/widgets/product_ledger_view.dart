import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../theme/app_theme.dart';
import '../utils/category_specs.dart';
import '../utils/date_parse_utils.dart';

/// Product-wise grouped ledger view matching the printed Ledger format:
/// Product Name -> Date | Ch No. | Qty | Rate | Amount -> Product Total -> Group Total.
class ProductLedgerView extends StatelessWidget {
  final List<MaterialEntry> items;
  final AppPreferences prefs;
  final String partyLabel;
  final ValueChanged<MaterialEntry>? onTapEntry;

  const ProductLedgerView({
    super.key,
    required this.items,
    required this.prefs,
    this.partyLabel = 'All Suppliers',
    this.onTapEntry,
  });

  static Map<String, List<MaterialEntry>> groupByProduct(List<MaterialEntry> items) {
    final map = <String, List<MaterialEntry>>{};
    for (final item in items) {
      final key = item.productName.trim().isEmpty ? 'UNNAMED PRODUCT' : item.productName.trim().toUpperCase();
      map.putIfAbsent(key, () => []).add(item);
    }
    final sortedKeys = map.keys.toList()..sort((a, b) => a.compareTo(b));
    final result = <String, List<MaterialEntry>>{};
    for (final k in sortedKeys) {
      final list = map[k]!
        ..sort((a, b) {
          final dc = DateParseUtils.dateOnly(a.date).compareTo(DateParseUtils.dateOnly(b.date));
          if (dc != 0) return dc;
          final cc = a.challanNo.trim().toLowerCase().compareTo(b.challanNo.trim().toLowerCase());
          if (cc != 0) return cc;
          return (a.id ?? 0).compareTo(b.id ?? 0);
        });
      result[k] = list;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.border(context, prefs);
    final headerBg = AppTheme.surfaceSubtle(context, prefs);
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final textPrimary = AppTheme.textPrimary(context, prefs);
    final textSecondary = AppTheme.textSecondary(context, prefs);

    final grouped = groupByProduct(items);
    final grandQty = items.fold<double>(0.0, (s, i) => s + i.qty);
    final grandAmt = items.fold<double>(0.0, (s, i) => s + i.amount);
    final qtyFmt = NumberFormat('#,##,##0.000');
    final amtFmt = NumberFormat('#,##,##0.00');
    final dateFmt = DateFormat('dd/MM/yyyy');

    final rows = <Widget>[];
    for (final entry in grouped.entries) {
      final prodName = entry.key;
      final prodItems = entry.value;
      final prodQty = prodItems.fold<double>(0.0, (s, i) => s + i.qty);
      final prodAmt = prodItems.fold<double>(0.0, (s, i) => s + i.amount);

      // Product Name Header Row
      rows.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.08),
            border: Border(
              top: BorderSide(color: borderColor, width: 1.2),
              bottom: BorderSide(color: borderColor.withValues(alpha: 0.6)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 24,
                child: Text(
                  prodName,
                  style: TextStyle(
                    fontSize: AppTheme.scaled(12, prefs, context),
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              const Spacer(flex: 76),
            ],
          ),
        ),
      );

      // Item Rows under this product
      for (final item in prodItems) {
        rows.add(
          InkWell(
            onTap: onTapEntry == null ? null : () => onTapEntry!(item),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.4))),
              ),
              child: Row(
                children: [
                  const Expanded(flex: 24, child: SizedBox.shrink()),
                  Expanded(
                    flex: 14,
                    child: Text(
                      dateFmt.format(item.date),
                      style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), color: textPrimary),
                    ),
                  ),
                  Expanded(
                    flex: 14,
                    child: Text(
                      item.challanNo.trim().isEmpty ? '-' : item.challanNo.trim(),
                      style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w600, color: textPrimary),
                    ),
                  ),
                  Expanded(
                    flex: 16,
                    child: Text(
                      qtyFmt.format(item.qty),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), color: textPrimary),
                    ),
                  ),
                  Expanded(
                    flex: 14,
                    child: Text(
                      CategorySpecs.formatRate(item.rate),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), color: textSecondary),
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Text(
                      amtFmt.format(item.amount),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w600, color: textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      // Product Total Row
      rows.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: headerBg.withValues(alpha: 0.6),
            border: Border(
              top: BorderSide(color: textPrimary.withValues(alpha: 0.35), width: 1.0),
              bottom: BorderSide(color: borderColor, width: 1.2),
            ),
          ),
          child: Row(
            children: [
              const Expanded(flex: 24, child: SizedBox.shrink()),
              const Expanded(flex: 14, child: SizedBox.shrink()),
              Expanded(
                flex: 14,
                child: Text(
                  'Product Total',
                  style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w800, color: textPrimary),
                ),
              ),
              Expanded(
                flex: 16,
                child: Text(
                  qtyFmt.format(prodQty),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w800, color: textPrimary),
                ),
              ),
              const Expanded(flex: 14, child: SizedBox.shrink()),
              Expanded(
                flex: 18,
                child: Text(
                  amtFmt.format(prodAmt),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w800, color: accent),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Ledger Header Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: headerBg,
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'M/s. : $partyLabel',
                style: TextStyle(fontSize: AppTheme.scaled(12, prefs, context), fontWeight: FontWeight.w800, color: textPrimary),
              ),
              Text(
                'LEDGER • ${grouped.length} product(s) • ${items.length} entries',
                style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w700, color: accent),
              ),
            ],
          ),
        ),
        // Sticky Table Column Headers
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: headerBg,
            border: Border(bottom: BorderSide(color: borderColor, width: 1.4)),
          ),
          child: Row(
            children: [
              Expanded(flex: 24, child: Text('Product Name', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
              Expanded(flex: 14, child: Text('DATE', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
              Expanded(flex: 14, child: Text('CH NO.', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
              Expanded(flex: 16, child: Text('Qty', textAlign: TextAlign.right, style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
              Expanded(flex: 14, child: Text('Rate', textAlign: TextAlign.right, style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
              Expanded(flex: 18, child: Text('Amount', textAlign: TextAlign.right, style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), fontWeight: FontWeight.w800))),
            ],
          ),
        ),
        // Scrollable Grouped Body
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'No entries match the active filters.',
                    style: TextStyle(fontSize: AppTheme.scaled(13, prefs, context), color: textSecondary),
                  ),
                )
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, idx) => rows[idx],
                ),
        ),
        // Pinned Group Total Footer
        if (items.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              border: Border(top: BorderSide(color: accent, width: 1.5)),
            ),
            child: Row(
              children: [
                const Expanded(flex: 24, child: SizedBox.shrink()),
                const Expanded(flex: 14, child: SizedBox.shrink()),
                Expanded(
                  flex: 14,
                  child: Text(
                    'Group Total',
                    style: TextStyle(fontSize: AppTheme.scaled(12.5, prefs, context), fontWeight: FontWeight.w900, color: textPrimary),
                  ),
                ),
                Expanded(
                  flex: 16,
                  child: Text(
                    qtyFmt.format(grandQty),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: AppTheme.scaled(12.5, prefs, context), fontWeight: FontWeight.w900, color: textPrimary),
                  ),
                ),
                const Expanded(flex: 14, child: SizedBox.shrink()),
                Expanded(
                  flex: 18,
                  child: Text(
                    '${prefs.currencySymbol}${amtFmt.format(grandAmt)}',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: AppTheme.scaled(12.5, prefs, context), fontWeight: FontWeight.w900, color: accent),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

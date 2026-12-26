import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';
import 'challan_form_screen.dart';

/// Full-screen Challan Details, Item Breakdown & Payment Manager (replaces modal dialog).
class ChallanDetailsScreen extends StatefulWidget {
  final String challanNo;
  final String supplierName;
  const ChallanDetailsScreen({super.key, required this.challanNo, required this.supplierName});

  @override
  State<ChallanDetailsScreen> createState() => _ChallanDetailsScreenState();
}

class _ChallanDetailsScreenState extends State<ChallanDetailsScreen> {
  final _payCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _payDate = DateTime.now();

  @override
  void dispose() {
    _payCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePayment(LedgerState state, double total, String cur) async {
    final amt = double.tryParse(_payCtrl.text.trim()) ?? total;
    final ok = await AppConfirmDialog.show(
      context,
      title: 'Confirm Payment Update?',
      message: 'Set total paid amount for Challan #${widget.challanNo} to $cur${amt.toStringAsFixed(2)}?',
      confirmLabel: 'Update Payment',
      icon: Icons.payments_rounded,
      prefs: state.prefs,
    );
    if (!ok || !mounted) return;
    await state.recordChallanPayment(
      challanNo: widget.challanNo,
      supplierName: widget.supplierName,
      paymentAmount: amt,
      paymentDate: _payDate,
      notes: _noteCtrl.text.trim(),
    );
    if (!mounted) return;
    AppSnackBar.showSuccess(context, message: 'Challan payment updated.');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    final items = state.items
        .where((i) =>
            i.challanNo.trim().toLowerCase() == widget.challanNo.trim().toLowerCase() &&
            i.supplierName.trim().toLowerCase() == widget.supplierName.trim().toLowerCase())
        .toList();
    final total = items.fold<double>(0.0, (s, i) => s + i.amount);
    final paid = items.fold<double>(0.0, (s, i) => s + i.paidAmount);
    final due = (total - paid).clamp(0.0, double.infinity);

    final summary = items.isNotEmpty
        ? ChallanSummary(
            challanNo: widget.challanNo,
            supplierName: widget.supplierName,
            date: items.first.date,
            items: items,
          )
        : null;

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () => _updatePayment(state, total, cur)),
        if (summary != null)
          AppShortcuts.action(
            prefs,
            ShortcutAction.exportOrEdit,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChallanFormScreen(existing: summary))),
          ),
        if (items.isNotEmpty)
          AppShortcuts.action(
            prefs,
            ShortcutAction.pdfPreview,
            () => MaterialPdfService.openPreviewDialog(
              context,
              title: 'Challan Invoice #${widget.challanNo}',
              subtitle: 'Supplier: ${widget.supplierName}',
              items: items,
              prefs: prefs,
            ),
          ),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text('Challan #${widget.challanNo.isEmpty ? "-" : widget.challanNo} • ${widget.supplierName}'),
        actions: [
          if (summary != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChallanFormScreen(existing: summary))),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: ShortcutButtonLabel(text: 'Edit Challan', action: ShortcutAction.exportOrEdit, prefs: prefs),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton.icon(
              onPressed: items.isEmpty
                  ? null
                  : () => MaterialPdfService.openPreviewDialog(
                        context,
                        title: 'Challan Invoice #${widget.challanNo}',
                        subtitle: 'Supplier: ${widget.supplierName}',
                        items: items,
                        prefs: prefs,
                      ),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
              label: ShortcutButtonLabel(text: AppStrings.btnPdfPreview, action: ShortcutAction.pdfPreview, prefs: prefs),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                AppStatChip(label: 'Items', value: '${items.length}', prefs: prefs),
                AppStatChip(label: 'Total', value: '$cur${fmt.format(total)}', color: accent, prefs: prefs),
                AppStatChip(label: 'Paid', value: '$cur${fmt.format(paid)}', color: AppTheme.successGreen, prefs: prefs),
                AppStatChip(label: 'Due', value: '$cur${fmt.format(due)}', color: AppTheme.dangerRed, prefs: prefs),
              ],
            ),
          ),
          // Items Table with Margin
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: () {
                  final showSpecs = items.any((m) => m.mm > 0 || m.mtr > 0 || m.itemType.isNotEmpty);
                  return ExcelGridTable(
                    prefs: prefs,
                    emptyMessage: 'No items found in this challan.',
                    columns: [
                      const ExcelColumn(label: '#', flex: 5, align: TextAlign.center),
                      const ExcelColumn(label: AppStrings.colDate, flex: 11),
                      const ExcelColumn(label: AppStrings.colCategory, flex: 11),
                      const ExcelColumn(label: AppStrings.colProduct, flex: 24),
                      if (showSpecs) const ExcelColumn(label: AppStrings.colSpecs, flex: 13),
                      const ExcelColumn(label: AppStrings.colQty, flex: 8, align: TextAlign.right),
                      const ExcelColumn(label: AppStrings.colRate, flex: 11, align: TextAlign.right),
                      const ExcelColumn(label: AppStrings.colAmount, flex: 13, align: TextAlign.right),
                      const ExcelColumn(label: AppStrings.colStatus, flex: 11, align: TextAlign.center),
                    ],
                    rows: [
                      for (int idx = 0; idx < items.length; idx++)
                        () {
                          final m = items[idx];
                          final specs = [
                            if (m.mm > 0) '${m.mm}mm',
                            if (m.mtr > 0) '${m.mtr}m',
                            if (m.itemType.isNotEmpty) m.itemType,
                          ].join(' • ');
                          return [
                            Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
                            Text(DateParseUtils.formatDmy(m.date)),
                            Text(m.category),
                            Text(m.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (showSpecs) Text(specs.isEmpty ? '-' : specs, style: TextStyle(color: AppTheme.textSecondary(context, prefs))),
                            Text('${m.qty}'),
                            Text('$cur${CategorySpecs.formatRate(m.rate)}'),
                            Text('$cur${m.amount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            AppStatusBadge(status: m.paymentStatus, prefs: prefs),
                          ];
                        }(),
                    ],
                  );
                }(),
              ),
            ),
          ),
          // Bottom Payment Update Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              border: Border(top: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 220,
                  child: AppTextField(
                    label: 'Set Total Paid Amount ($cur)',
                    controller: _payCtrl,
                    prefs: prefs,
                    hintText: total.toStringAsFixed(2),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: AppTextField(label: 'Payment Note', controller: _noteCtrl, prefs: prefs),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(context: context, initialDate: _payDate, firstDate: DateTime(2015), lastDate: DateTime(2050));
                    if (p != null && mounted) setState(() => _payDate = p);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 15),
                  label: Text(DateParseUtils.formatDmy(_payDate)),
                ),
                ElevatedButton.icon(
                  onPressed: () => _updatePayment(state, total, cur),
                  icon: const Icon(Icons.payments_rounded, size: 16),
                  label: ShortcutButtonLabel(text: 'Update Payment', action: ShortcutAction.save, prefs: prefs, onAccent: true),
                  style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}


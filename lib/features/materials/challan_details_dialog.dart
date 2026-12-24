import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../providers/material_state.dart';

class ChallanDetailsDialog extends StatefulWidget {
  final String challanNo;
  final String supplierName;
  const ChallanDetailsDialog({super.key, required this.challanNo, required this.supplierName});

  @override
  State<ChallanDetailsDialog> createState() => _ChallanDetailsDialogState();
}

class _ChallanDetailsDialogState extends State<ChallanDetailsDialog> {
  final _payCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _payDate = DateTime.now();

  @override
  void dispose() {
    _payCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final items = state.items.where((i) =>
        i.challanNo.trim().toLowerCase() == widget.challanNo.trim().toLowerCase() &&
        i.supplierName.trim().toLowerCase() == widget.supplierName.trim().toLowerCase()).toList();
    final total = items.fold<double>(0.0, (s, i) => s + i.amount);
    final paid = items.fold<double>(0.0, (s, i) => s + i.paidAmount);
    final due = (total - paid).clamp(0.0, double.infinity);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.receipt_long_rounded, color: accent),
          const SizedBox(width: 8),
          Expanded(child: Text('Challan #${widget.challanNo.isEmpty ? "-" : widget.challanNo} • ${widget.supplierName}')),
          OutlinedButton.icon(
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
            label: const Text(AppStrings.btnPdfPreview),
          ),
        ],
      ),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                children: [
                  Text('Total: ₹${NumberFormat('#,##,##0.00').format(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Paid: ₹${NumberFormat('#,##,##0.00').format(paid)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.successGreen)),
                  Text('Due: ₹${NumberFormat('#,##,##0.00').format(due)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.dangerRed)),
                ],
              ),
              const Divider(height: 20),
              for (final item in items)
                ListTile(
                  dense: true,
                  title: Text('${item.productName} (${item.category})', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${DateParseUtils.formatDmy(item.date)} • Qty ${item.qty} × ₹${item.rate}'),
                  trailing: Text('₹${item.amount.toStringAsFixed(2)} (${item.paymentStatus})', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'Set Total Paid Amount (₹)',
                      controller: _payCtrl,
                      prefs: prefs,
                      hintText: due.toStringAsFixed(2),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: AppTextField(label: 'Payment Note', controller: _noteCtrl, prefs: prefs)),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () async {
                      final p = await showDatePicker(context: context, initialDate: _payDate, firstDate: DateTime(2015), lastDate: DateTime(2050));
                      if (p != null && mounted) setState(() => _payDate = p);
                    },
                    child: Text(DateParseUtils.formatDmy(_payDate)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ElevatedButton(
          onPressed: () async {
            final amt = double.tryParse(_payCtrl.text.trim()) ?? total;
            final ok = await AppConfirmDialog.show(
              context,
              title: 'Confirm Payment Update?',
              message: 'Set total paid amount for Challan #${widget.challanNo} to ₹${amt.toStringAsFixed(2)}?',
              confirmLabel: 'Update Payment',
              icon: Icons.payments_rounded,
              prefs: prefs,
            );
            if (!ok || !context.mounted) return;
            await state.recordChallanPayment(
              challanNo: widget.challanNo,
              supplierName: widget.supplierName,
              paymentAmount: amt,
              paymentDate: _payDate,
              notes: _noteCtrl.text.trim(),
            );
            if (!context.mounted) return;
            AppSnackBar.showSuccess(context, message: 'Challan payment updated.');
          },
          style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
          child: const Text('Update Payment'),
        ),
      ],
    );
  }
}

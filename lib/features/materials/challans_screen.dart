import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';
import 'challan_details_dialog.dart';

/// Zero-horizontal-scroll Excel Challan Register.
class ChallansScreen extends StatelessWidget {
  const ChallansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final list = state.challans;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: Text('Challan Register (${list.length} Challans)', style: TextStyle(fontSize: AppTheme.scaled(16, prefs), fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: ExcelGridTable(
            prefs: prefs,
            emptyMessage: 'No challans recorded yet.',
            columns: const [
              ExcelColumn(label: AppStrings.colDate, flex: 10),
              ExcelColumn(label: AppStrings.colChallan, flex: 10),
              ExcelColumn(label: AppStrings.colSupplier, flex: 20),
              ExcelColumn(label: 'Items', flex: 7, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colAmount, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colPaid, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colDue, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colStatus, flex: 9, align: TextAlign.center),
              ExcelColumn(label: AppStrings.colAction, flex: 11, align: TextAlign.center),
            ],
            rows: list.map((ch) {
              final statusColor = ch.status == AppStrings.statusPaid
                  ? AppTheme.successGreen
                  : (ch.status == AppStrings.statusPartial ? AppTheme.amberGold : AppTheme.dangerRed);
              return [
                Text(DateParseUtils.formatDmy(ch.date)),
                Text('#${ch.challanNo.isEmpty ? "-" : ch.challanNo}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                Text(ch.supplierName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${ch.items.length}'),
                Text('₹${NumberFormat('#,##,##0.00').format(ch.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('₹${NumberFormat('#,##,##0.00').format(ch.paidAmount)}', style: const TextStyle(color: AppTheme.successGreen)),
                Text('₹${NumberFormat('#,##,##0.00').format(ch.remainingAmount)}', style: const TextStyle(color: AppTheme.dangerRed)),
                Text(ch.status, style: TextStyle(fontWeight: FontWeight.bold, color: statusColor)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: AppStrings.btnPdfPreview,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                      onPressed: () => MaterialPdfService.openPreviewDialog(
                        context,
                        title: 'Challan #${ch.challanNo}',
                        subtitle: 'Supplier: ${ch.supplierName}',
                        items: ch.items,
                        prefs: prefs,
                      ),
                    ),
                    TextButton(
                      onPressed: () => showDialog(
                        context: context,
                        builder: (_) => ChallanDetailsDialog(challanNo: ch.challanNo, supplierName: ch.supplierName),
                      ),
                      child: const Text('Manage'),
                    ),
                  ],
                ),
              ];
            }).toList(),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';
import 'challan_details_screen.dart';
import 'challan_form_screen.dart';

/// Zero-horizontal-scroll Excel Challan Register with Add, Update, Payment, PDF & Delete.
class ChallansScreen extends StatefulWidget {
  const ChallansScreen({super.key});

  @override
  State<ChallansScreen> createState() => _ChallansScreenState();
}

class _ChallansScreenState extends State<ChallansScreen> {
  final _searchCtrl = TextEditingController();
  String _statusFilter = 'All Status';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');
    final q = _searchCtrl.text.trim().toLowerCase();

    final list = state.challans.where((ch) {
      if (_statusFilter != 'All Status' && ch.status != _statusFilter) return false;
      if (q.isNotEmpty) {
        final matchHeader = ch.challanNo.toLowerCase().contains(q) || ch.supplierName.toLowerCase().contains(q);
        final matchItems = ch.items.any((i) => i.productName.toLowerCase().contains(q));
        if (!matchHeader && !matchItems) return false;
      }
      return true;
    }).toList();

    final sumTotal = list.fold<double>(0.0, (s, c) => s + c.totalAmount);
    final sumPaid = list.fold<double>(0.0, (s, c) => s + c.paidAmount);
    final sumDue = list.fold<double>(0.0, (s, c) => s + c.remainingAmount);

    return Column(
      children: [
        AppPageHeader(
          title: 'Challan Register',
          subtitle: 'Add, update, pay, print PDF, or delete supplier challans',
          icon: Icons.receipt_long_rounded,
          prefs: prefs,
          actions: [
            SizedBox(
              width: 220,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search Challan or Supplier...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 16),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 15),
                          onPressed: () => setState(() => _searchCtrl.clear()),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 150,
              child: AppDropdown<String>(
                label: '',
                value: _statusFilter,
                prefs: prefs,
                items: const [
                  DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                  DropdownMenuItem(value: AppStrings.statusUnpaid, child: Text(AppStrings.statusUnpaid)),
                  DropdownMenuItem(value: AppStrings.statusPartial, child: Text(AppStrings.statusPartial)),
                  DropdownMenuItem(value: AppStrings.statusPaid, child: Text(AppStrings.statusPaid)),
                ],
                onChanged: (v) => setState(() => _statusFilter = v ?? 'All Status'),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChallanFormScreen())),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add Challan'),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ],
          bottom: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              AppStatChip(label: 'Challans', value: '${list.length}', prefs: prefs),
              AppStatChip(label: 'Total', value: '$cur${fmt.format(sumTotal)}', color: accent, prefs: prefs),
              AppStatChip(label: 'Paid', value: '$cur${fmt.format(sumPaid)}', color: AppTheme.successGreen, prefs: prefs),
              AppStatChip(label: 'Due', value: '$cur${fmt.format(sumDue)}', color: AppTheme.dangerRed, prefs: prefs),
            ],
          ),
        ),
        Expanded(
          child: ExcelGridTable(
            prefs: prefs,
            emptyMessage: 'No challans match the active filters.',
            columns: const [
              ExcelColumn(label: AppStrings.colDate, flex: 10),
              ExcelColumn(label: AppStrings.colChallan, flex: 10),
              ExcelColumn(label: AppStrings.colSupplier, flex: 19),
              ExcelColumn(label: 'Items', flex: 6, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colAmount, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colPaid, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colDue, flex: 11, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colStatus, flex: 9, align: TextAlign.center),
              ExcelColumn(label: AppStrings.colAction, flex: 13, align: TextAlign.center),
            ],
            rows: list.map((ch) {
              return [
                Text(DateParseUtils.formatDmy(ch.date)),
                Text('#${ch.challanNo.isEmpty ? "-" : ch.challanNo}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                Text(ch.supplierName, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${ch.items.length}'),
                Text('$cur${fmt.format(ch.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('$cur${fmt.format(ch.paidAmount)}', style: const TextStyle(color: AppTheme.successGreen)),
                Text('$cur${fmt.format(ch.remainingAmount)}', style: const TextStyle(color: AppTheme.dangerRed)),
                AppStatusBadge(status: ch.status, prefs: prefs),
                Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  alignment: WrapAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Update Challan',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChallanFormScreen(existing: ch))),
                    ),
                    IconButton(
                      tooltip: 'Manage Payment',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      icon: Icon(Icons.payments_outlined, size: 15, color: accent),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ChallanDetailsScreen(challanNo: ch.challanNo, supplierName: ch.supplierName)),
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.btnPdfPreview,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                      onPressed: () => MaterialPdfService.openPreviewDialog(
                        context,
                        title: 'Challan #${ch.challanNo}',
                        subtitle: 'Supplier: ${ch.supplierName}',
                        items: ch.items,
                        prefs: prefs,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete Challan',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      icon: const Icon(Icons.delete_outline_rounded, size: 15, color: AppTheme.dangerRed),
                      onPressed: () async {
                        final ok = await AppConfirmDialog.show(
                          context,
                          title: 'Delete Challan #${ch.challanNo}?',
                          message: 'Move all ${ch.items.length} item(s) of Challan #${ch.challanNo} (${ch.supplierName}) to Trash?',
                          confirmLabel: 'Delete',
                          confirmColor: AppTheme.dangerRed,
                          icon: Icons.delete_outline_rounded,
                          prefs: prefs,
                        );
                        if (!ok || !context.mounted) return;
                        await state.deleteChallan(challanNo: ch.challanNo, supplierName: ch.supplierName);
                        if (context.mounted) AppSnackBar.showInfo(context, message: 'Challan #${ch.challanNo} moved to Trash.');
                      },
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

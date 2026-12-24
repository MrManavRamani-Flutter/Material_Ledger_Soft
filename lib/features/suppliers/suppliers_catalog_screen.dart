import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';
import 'supplier_form_screen.dart';
import 'supplier_product_batch_screen.dart';

/// Excel-format Suppliers & Product Catalog manager with dedicated multi-item entry screens.
class SuppliersCatalogScreen extends StatefulWidget {
  const SuppliersCatalogScreen({super.key});

  @override
  State<SuppliersCatalogScreen> createState() => _SuppliersCatalogScreenState();
}

class _SuppliersCatalogScreenState extends State<SuppliersCatalogScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: Row(
            children: [
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text('Suppliers (${state.suppliers.length})')),
                  ButtonSegment(value: 1, label: Text('Product Catalog (${state.products.length})')),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierProductBatchScreen())),
                icon: const Icon(Icons.playlist_add_rounded, size: 16),
                label: const Text(AppStrings.btnAddSupplierProducts),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  if (_tab == 0) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen()));
                  } else {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierProductBatchScreen()));
                  }
                },
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(_tab == 0 ? AppStrings.btnAddSupplier : AppStrings.btnAddProduct),
                style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _tab == 0 ? _buildSuppliersExcel(context, state, accent) : _buildProductsExcel(context, state, accent),
        ),
      ],
    );
  }

  Widget _buildSuppliersExcel(BuildContext context, LedgerState state, Color accent) {
    final prefs = state.prefs;
    return ExcelGridTable(
      prefs: prefs,
      emptyMessage: 'No suppliers added yet.',
      columns: const [
        ExcelColumn(label: AppStrings.colId, flex: 6),
        ExcelColumn(label: AppStrings.colSupplier, flex: 22),
        ExcelColumn(label: 'City', flex: 12),
        ExcelColumn(label: 'Phone', flex: 14),
        ExcelColumn(label: 'GSTIN', flex: 14),
        ExcelColumn(label: AppStrings.colPaid, flex: 11, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colDue, flex: 11, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colAction, flex: 10, align: TextAlign.center),
      ],
      rows: state.suppliers.map((s) {
        final paid = state.supplierPaid(s.name);
        final due = state.supplierPending(s.name);
        final supItems = state.items.where((m) => m.supplierName.toLowerCase() == s.name.toLowerCase()).toList();
        return [
          Text('#${s.id ?? "-"}'),
          Text(s.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(s.city.isEmpty ? '-' : s.city, overflow: TextOverflow.ellipsis),
          Text(s.phone.isEmpty ? '-' : s.phone, overflow: TextOverflow.ellipsis),
          Text(s.gstNo.isEmpty ? '-' : s.gstNo, overflow: TextOverflow.ellipsis),
          Text('₹${NumberFormat('#,##,##0.00').format(paid)}', style: const TextStyle(color: AppTheme.successGreen)),
          Text('₹${NumberFormat('#,##,##0.00').format(due)}', style: const TextStyle(color: AppTheme.dangerRed, fontWeight: FontWeight.bold)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                onPressed: supItems.isEmpty
                    ? null
                    : () => MaterialPdfService.openPreviewDialog(
                          context,
                          title: 'Supplier Statement: ${s.name}',
                          subtitle: 'Paid: Rs. ${paid.toStringAsFixed(2)} | Due: Rs. ${due.toStringAsFixed(2)}',
                          items: supItems,
                          prefs: prefs,
                        ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: const Icon(Icons.edit_outlined, size: 16),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierFormScreen(existing: s))),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: const Icon(Icons.delete_outline, size: 16, color: AppTheme.dangerRed),
                onPressed: () async {
                  if (s.id == null) return;
                  final ok = await AppConfirmDialog.show(
                    context,
                    title: 'Delete Supplier?',
                    message: 'Delete supplier "${s.name}" from your directory?',
                    confirmLabel: 'Delete',
                    confirmColor: AppTheme.dangerRed,
                    icon: Icons.delete_outline_rounded,
                    prefs: prefs,
                  );
                  if (!ok || !context.mounted) return;
                  await state.deleteSupplier(s.id!);
                  if (context.mounted) AppSnackBar.showInfo(context, message: 'Supplier "${s.name}" deleted.');
                },
              ),
            ],
          ),
        ];
      }).toList(),
    );
  }

  Widget _buildProductsExcel(BuildContext context, LedgerState state, Color accent) {
    final prefs = state.prefs;
    return ExcelGridTable(
      prefs: prefs,
      emptyMessage: 'No products in catalog.',
      columns: const [
        ExcelColumn(label: AppStrings.colId, flex: 6),
        ExcelColumn(label: AppStrings.colCategory, flex: 12),
        ExcelColumn(label: AppStrings.colProduct, flex: 26),
        ExcelColumn(label: 'Unit', flex: 10),
        ExcelColumn(label: 'MM', flex: 10, align: TextAlign.right),
        ExcelColumn(label: 'Mtr', flex: 10, align: TextAlign.right),
        ExcelColumn(label: 'Fixed Rate', flex: 14, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colAction, flex: 12, align: TextAlign.center),
      ],
      rows: state.products.map((p) {
        return [
          Text('#${p.id ?? "-"}'),
          Text(p.category, style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
          Text(p.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(p.unit),
          Text(p.defaultMm > 0 ? '${p.defaultMm}' : '-'),
          Text(p.defaultMtr > 0 ? '${p.defaultMtr}' : '-'),
          Text('₹${p.defaultRate.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            icon: const Icon(Icons.delete_outline, size: 16, color: AppTheme.dangerRed),
            onPressed: () async {
              if (p.id == null) return;
              final ok = await AppConfirmDialog.show(
                context,
                title: 'Delete Product?',
                message: 'Remove "${p.name}" from the product catalog?',
                confirmLabel: 'Delete',
                confirmColor: AppTheme.dangerRed,
                icon: Icons.delete_outline_rounded,
                prefs: prefs,
              );
              if (!ok || !context.mounted) return;
              await state.deleteProduct(p.id!);
              if (context.mounted) AppSnackBar.showInfo(context, message: 'Product "${p.name}" deleted.');
            },
          ),
        ];
      }).toList(),
    );
  }
}

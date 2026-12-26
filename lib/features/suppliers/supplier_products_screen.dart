import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../models/supplier_model.dart';
import '../../providers/material_state.dart';
import 'supplier_form_screen.dart';
import 'supplier_product_batch_screen.dart';

/// Dedicated screen for a single Supplier: shows their info, stats, and all products
/// linked to this supplier with ability to add/remove products directly for them.
class SupplierProductsScreen extends StatelessWidget {
  final SupplierModel supplier;
  const SupplierProductsScreen({super.key, required this.supplier});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    final currentSup = state.suppliers.where((s) => s.id == supplier.id).firstOrNull ?? supplier;
    final products = state.supplierProducts
        .where((sp) => sp.supplierName.trim().toLowerCase() == currentSup.name.trim().toLowerCase())
        .toList();
    final paid = state.supplierPaid(currentSup.name);
    final due = state.supplierPending(currentSup.name);
    final supItems = state.items
        .where((m) => m.supplierName.trim().toLowerCase() == currentSup.name.trim().toLowerCase())
        .toList();
    final showMm = products.any((sp) => CategorySpecs.usesMm(sp.category) || sp.mm > 0);
    final showMtr = products.any((sp) => CategorySpecs.usesMtr(sp.category) || sp.mtr > 0);

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(
          prefs,
          ShortcutAction.newItem,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SupplierProductBatchScreen(lockedSupplier: currentSup.name)),
          ),
        ),
        AppShortcuts.action(
          prefs,
          ShortcutAction.exportOrEdit,
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierFormScreen(existing: currentSup))),
        ),
        if (supItems.isNotEmpty)
          AppShortcuts.action(
            prefs,
            ShortcutAction.pdfPreview,
            () => MaterialPdfService.openPreviewDialog(
              context,
              title: 'Supplier Statement: ${currentSup.name}',
              subtitle: 'Paid: Rs. ${paid.toStringAsFixed(2)} | Due: Rs. ${due.toStringAsFixed(2)}',
              items: supItems,
              prefs: prefs,
            ),
          ),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text('${currentSup.name} • Products & Ledger'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierFormScreen(existing: currentSup))),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: ShortcutButtonLabel(text: 'Edit Supplier', action: ShortcutAction.exportOrEdit, prefs: prefs),
            ),
          ),
          if (supItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                onPressed: () => MaterialPdfService.openPreviewDialog(
                  context,
                  title: 'Supplier Statement: ${currentSup.name}',
                  subtitle: 'Paid: Rs. ${paid.toStringAsFixed(2)} | Due: Rs. ${due.toStringAsFixed(2)}',
                  items: supItems,
                  prefs: prefs,
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                label: ShortcutButtonLabel(text: AppStrings.btnPdfPreview, action: ShortcutAction.pdfPreview, prefs: prefs),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SupplierProductBatchScreen(lockedSupplier: currentSup.name)),
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: ShortcutButtonLabel(text: 'Add Products', action: ShortcutAction.newItem, prefs: prefs, onAccent: true),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppStatChip(label: 'Products', value: '${products.length}', color: accent, prefs: prefs),
                  AppStatChip(label: 'Paid', value: '$cur${fmt.format(paid)}', color: AppTheme.successGreen, prefs: prefs),
                  AppStatChip(label: 'Due', value: '$cur${fmt.format(due)}', color: AppTheme.dangerRed, prefs: prefs),
                  if (currentSup.city.isNotEmpty) AppStatChip(label: 'City', value: currentSup.city, prefs: prefs),
                  if (currentSup.phone.isNotEmpty) AppStatChip(label: 'Phone', value: currentSup.phone, prefs: prefs),
                  if (currentSup.gstNo.isNotEmpty) AppStatChip(label: 'GSTIN', value: currentSup.gstNo, prefs: prefs),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: ExcelGridTable(
                  prefs: prefs,
                  emptyMessage: 'No products added for ${currentSup.name} yet. Click "Add Products" above.',
                  columns: [
                    const ExcelColumn(label: '#', flex: 5, align: TextAlign.center),
                    const ExcelColumn(label: AppStrings.colCategory, flex: 14),
                    const ExcelColumn(label: AppStrings.colProduct, flex: 28),
                    const ExcelColumn(label: 'Unit', flex: 10),
                    if (showMm) const ExcelColumn(label: 'MM', flex: 10, align: TextAlign.right),
                    if (showMtr) const ExcelColumn(label: 'Mtr', flex: 10, align: TextAlign.right),
                    const ExcelColumn(label: 'Fixed Rate', flex: 13, align: TextAlign.right),
                    const ExcelColumn(label: AppStrings.colAction, flex: 8, align: TextAlign.center),
                  ],
                  rows: [
                    for (int idx = 0; idx < products.length; idx++)
                      () {
                        final sp = products[idx];
                        return [
                          Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
                      Text(sp.category, style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
                      Text(sp.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(sp.unit),
                      if (showMm) Text(CategorySpecs.usesMm(sp.category) && sp.mm > 0 ? '${sp.mm}' : '-'),
                      if (showMtr) Text(CategorySpecs.usesMtr(sp.category) && sp.mtr > 0 ? '${sp.mtr}' : '-'),
                      Text('$cur${CategorySpecs.formatRate(sp.rate)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        alignment: WrapAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Edit Product',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => SupplierProductBatchScreen(existingProduct: sp)),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove Product',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                            icon: const Icon(Icons.delete_outline, size: 15, color: AppTheme.dangerRed),
                            onPressed: () async {
                              if (sp.id == null) return;
                              final ok = await AppConfirmDialog.show(
                                context,
                                title: 'Remove Product?',
                                message: 'Remove "${sp.productName}" from ${currentSup.name}?',
                                confirmLabel: 'Delete',
                                confirmColor: AppTheme.dangerRed,
                                icon: Icons.delete_outline_rounded,
                                prefs: prefs,
                              );
                              if (!ok || !context.mounted) return;
                              await state.deleteSupplierProduct(sp.id!);
                              if (context.mounted) AppSnackBar.showInfo(context, message: 'Product removed from ${currentSup.name}.');
                            },
                          ),
                        ],
                      ),
                    ];
                  }(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/category_segmented_selector.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../models/supplier_model.dart';
import '../../providers/material_state.dart';
import 'supplier_form_screen.dart';
import 'supplier_product_batch_screen.dart';

/// Dedicated screen for a single Supplier: shows their info, stats, and all products
/// linked to this supplier with search, filters, and ability to add/remove products directly.
class SupplierProductsScreen extends StatefulWidget {
  final SupplierModel supplier;
  const SupplierProductsScreen({super.key, required this.supplier});

  @override
  State<SupplierProductsScreen> createState() => _SupplierProductsScreenState();
}

class _SupplierProductsScreenState extends State<SupplierProductsScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  String _categoryFilter = AppStrings.catAll;
  String _unitFilter = 'All Units';
  String _rateFilter = 'All Rates';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _categoryFilter != AppStrings.catAll ||
      _unitFilter != 'All Units' ||
      _rateFilter != 'All Rates' ||
      _searchCtrl.text.trim().isNotEmpty;

  void _resetFilters() {
    setState(() {
      _categoryFilter = AppStrings.catAll;
      _unitFilter = 'All Units';
      _rateFilter = 'All Rates';
      _searchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    final currentSup = state.suppliers.where((s) => s.id == widget.supplier.id).firstOrNull ?? widget.supplier;
    final allProducts = state.supplierProducts
        .where((sp) => sp.supplierName.trim().toLowerCase() == currentSup.name.trim().toLowerCase())
        .toList();
    final unitOptions = <String>[
      'All Units',
      ...{
        for (final sp in allProducts)
          if (sp.unit.trim().isNotEmpty) sp.unit.trim(),
      }.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
    ];
    final activeUnit = unitOptions.contains(_unitFilter) ? _unitFilter : 'All Units';
    final q = _searchCtrl.text.trim().toLowerCase();
    final products = allProducts.where((sp) {
      if (_categoryFilter != AppStrings.catAll &&
          sp.category.trim().toLowerCase() != _categoryFilter.trim().toLowerCase()) {
        return false;
      }
      if (activeUnit != 'All Units' && sp.unit.trim().toLowerCase() != activeUnit.toLowerCase()) return false;
      if (_rateFilter == 'Zero (₹0)' && sp.rate > 0) return false;
      if (_rateFilter == 'Fixed (> ₹0)' && sp.rate <= 0) return false;
      if (q.isEmpty) return true;
      return sp.productName.toLowerCase().contains(q) ||
          sp.unit.toLowerCase().contains(q) ||
          sp.category.toLowerCase().contains(q) ||
          (sp.mm > 0 && sp.mm.toString().contains(q)) ||
          (sp.mtr > 0 && sp.mtr.toString().contains(q)) ||
          CategorySpecs.formatRate(sp.rate).toLowerCase().contains(q);
    }).toList();
    final paid = state.supplierPaid(currentSup.name);
    final due = state.supplierPending(currentSup.name);
    final supItems = state.items
        .where((m) => m.supplierName.trim().toLowerCase() == currentSup.name.trim().toLowerCase())
        .toList();
    final showMm = products.any((sp) => CategorySpecs.usesMm(sp.category) || sp.mm > 0);
    final showMtr = products.any((sp) => CategorySpecs.usesMtr(sp.category) || sp.mtr > 0);

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.search, () => _searchFocus.requestFocus()),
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
                  AppStatChip(
                    label: 'Products',
                    value: _hasActiveFilters ? '${products.length}/${allProducts.length}' : '${allProducts.length}',
                    color: accent,
                    prefs: prefs,
                  ),
                  AppStatChip(label: 'Paid', value: '$cur${fmt.format(paid)}', color: AppTheme.successGreen, prefs: prefs),
                  AppStatChip(label: 'Due', value: '$cur${fmt.format(due)}', color: AppTheme.dangerRed, prefs: prefs),
                  if (currentSup.city.isNotEmpty) AppStatChip(label: 'City', value: currentSup.city, prefs: prefs),
                  if (currentSup.phone.isNotEmpty) AppStatChip(label: 'Phone', value: currentSup.phone, prefs: prefs),
                  if (currentSup.gstNo.isNotEmpty) AppStatChip(label: 'GSTIN', value: currentSup.gstNo, prefs: prefs),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: const [UpperCaseTextFormatter()],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search product, unit, MM... (${AppShortcuts.label(prefs, ShortcutAction.search)})',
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
                  CategorySegmentedSelector(
                    value: _categoryFilter,
                    includeAll: true,
                    onChanged: (cat) => setState(() => _categoryFilter = cat),
                  ),
                  SizedBox(
                    width: 135,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        prefixIcon: Icon(Icons.straighten_rounded, size: 15),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: activeUnit,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppTheme.cardBg(context, prefs),
                          style: TextStyle(
                            fontSize: AppTheme.scaled(12.5, prefs, context),
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary(context, prefs),
                          ),
                          items: unitOptions
                              .map((u) => DropdownMenuItem(value: u, child: Text(u, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _unitFilter = v);
                          },
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        prefixIcon: Icon(Icons.currency_rupee_rounded, size: 15),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _rateFilter,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppTheme.cardBg(context, prefs),
                          style: TextStyle(
                            fontSize: AppTheme.scaled(12.5, prefs, context),
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary(context, prefs),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'All Rates', child: Text('All Rates')),
                            DropdownMenuItem(value: 'Fixed (> ₹0)', child: Text('Fixed (> ₹0)')),
                            DropdownMenuItem(value: 'Zero (₹0)', child: Text('Zero (₹0)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _rateFilter = v);
                          },
                        ),
                      ),
                    ),
                  ),
                  if (_hasActiveFilters)
                    TextButton.icon(
                      onPressed: _resetFilters,
                      icon: Icon(Icons.filter_alt_off_rounded, size: 15, color: accent),
                      label: Text('Clear', style: TextStyle(color: accent, fontSize: AppTheme.scaled(12, prefs, context))),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
                  emptyMessage: _hasActiveFilters
                      ? 'No products match the current search or filters.'
                      : 'No products added for ${currentSup.name} yet. Click "Add Products" above.',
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


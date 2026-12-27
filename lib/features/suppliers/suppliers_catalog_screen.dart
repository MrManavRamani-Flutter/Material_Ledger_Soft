import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/category_segmented_selector.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';
import 'supplier_form_screen.dart';
import 'supplier_product_batch_screen.dart';
import 'supplier_products_screen.dart';

/// Suppliers & Supplier-Linked Product Catalog screen with proper margins.
/// Click any supplier to manage their products; unlinked products are never shown.
class SuppliersCatalogScreen extends StatefulWidget {
  const SuppliersCatalogScreen({super.key});

  @override
  State<SuppliersCatalogScreen> createState() => _SuppliersCatalogScreenState();
}

class _SuppliersCatalogScreenState extends State<SuppliersCatalogScreen> {
  int _tab = 0;
  String _supplierCategoryFilter = AppStrings.catAll;
  String _productCategoryFilter = AppStrings.catAll;
  String _productSupplierFilter = 'All Suppliers';
  String _productUnitFilter = 'All Units';
  String _productRateFilter = 'All Rates';
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _resetProductFilters() {
    setState(() {
      _productCategoryFilter = AppStrings.catAll;
      _productSupplierFilter = 'All Suppliers';
      _productUnitFilter = 'All Units';
      _productRateFilter = 'All Rates';
      _searchCtrl.clear();
    });
  }

  bool get _hasProductFilters =>
      _productCategoryFilter != AppStrings.catAll ||
      _productSupplierFilter != 'All Suppliers' ||
      _productUnitFilter != 'All Units' ||
      _productRateFilter != 'All Rates' ||
      _searchCtrl.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.search, () => _searchFocus.requestFocus()),
        AppShortcuts.action(prefs, ShortcutAction.newItem, () {
          if (_tab == 0) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen()));
          } else {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierProductBatchScreen()));
          }
        }),
      ]),
      child: Column(
      children: [
        AppPageHeader(
          title: 'Suppliers & Products',
          subtitle: 'Click any supplier to view and manage their products',
          icon: Icons.storefront_rounded,
          prefs: prefs,
          actions: [
            SizedBox(
              width: AppTheme.isCompactScreen(context) ? 180 : 220,
              child: TextField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: const [UpperCaseTextFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search supplier or product... (${AppShortcuts.label(prefs, ShortcutAction.search)})',
                  prefixIcon: const Icon(Icons.search_rounded, size: 16),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.close_rounded, size: 15), onPressed: () => setState(() => _searchCtrl.clear()))
                      : null,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierProductBatchScreen())),
              icon: const Icon(Icons.playlist_add_rounded, size: 16),
              label: const Text('Add Products to Supplier'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                if (_tab == 0) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen()));
                } else {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierProductBatchScreen()));
                }
              },
              icon: const Icon(Icons.add_rounded, size: 16),
              label: ShortcutButtonLabel(
                text: _tab == 0 ? 'Add Suppliers' : 'Add Supplier Product',
                action: ShortcutAction.newItem,
                prefs: prefs,
                onAccent: true,
              ),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ],
          bottom: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text('Suppliers (${state.suppliers.length})')),
                  ButtonSegment(value: 1, label: Text('Supplier Products (${state.supplierProducts.length})')),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              if (_tab == 0)
                CategorySegmentedSelector(
                  value: _supplierCategoryFilter,
                  includeAll: true,
                  onChanged: (cat) => setState(() => _supplierCategoryFilter = cat),
                ),
              if (_tab == 1) ..._buildProductFilterControls(context, state, accent),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: _tab == 0 ? _buildSuppliersExcel(context, state, accent) : _buildSupplierProductsExcel(context, state, accent),
            ),
          ),
        ),
      ],
    ),
    );
  }

  List<Widget> _buildProductFilterControls(BuildContext context, LedgerState state, Color accent) {
    final prefs = state.prefs;
    final allProds = state.supplierProducts.where((sp) => sp.supplierName.trim().isNotEmpty).toList();
    final supplierNames = <String>[
      'All Suppliers',
      ...{for (final sp in allProds) sp.supplierName.trim()}.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
    ];
    final unitOptions = <String>[
      'All Units',
      ...{
        for (final sp in allProds)
          if (sp.unit.trim().isNotEmpty) sp.unit.trim(),
      }.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
    ];
    final activeSup = supplierNames.contains(_productSupplierFilter) ? _productSupplierFilter : 'All Suppliers';
    final activeUnit = unitOptions.contains(_productUnitFilter) ? _productUnitFilter : 'All Units';

    return [
      CategorySegmentedSelector(
        value: _productCategoryFilter,
        includeAll: true,
        onChanged: (cat) => setState(() => _productCategoryFilter = cat),
      ),
      SizedBox(
        width: 175,
        child: InputDecorator(
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            prefixIcon: Icon(Icons.storefront_outlined, size: 15),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: activeSup,
              isExpanded: true,
              isDense: true,
              dropdownColor: AppTheme.cardBg(context, prefs),
              style: TextStyle(
                fontSize: AppTheme.scaled(12.5, prefs, context),
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary(context, prefs),
              ),
              items: supplierNames
                  .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _productSupplierFilter = v);
              },
            ),
          ),
        ),
      ),
      SizedBox(
        width: 130,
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
                if (v != null) setState(() => _productUnitFilter = v);
              },
            ),
          ),
        ),
      ),
      SizedBox(
        width: 135,
        child: InputDecorator(
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            prefixIcon: Icon(Icons.currency_rupee_rounded, size: 15),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _productRateFilter,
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
                if (v != null) setState(() => _productRateFilter = v);
              },
            ),
          ),
        ),
      ),
      if (_hasProductFilters)
        TextButton.icon(
          onPressed: _resetProductFilters,
          icon: Icon(Icons.filter_alt_off_rounded, size: 15, color: accent),
          label: Text('Clear', style: TextStyle(color: accent, fontSize: AppTheme.scaled(12, prefs, context))),
        ),
    ];
  }

  Widget _buildSuppliersExcel(BuildContext context, LedgerState state, Color accent) {
    final prefs = state.prefs;
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = state.suppliers.where((s) {
      final supCat = state.supplierPrimaryCategory(s.name);
      if (_supplierCategoryFilter != AppStrings.catAll &&
          supCat.trim().toLowerCase() != _supplierCategoryFilter.trim().toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.city.toLowerCase().contains(q) ||
          s.phone.toLowerCase().contains(q) ||
          supCat.toLowerCase().contains(q);
    }).toList();

    return ExcelGridTable(
      prefs: prefs,
      emptyMessage: 'No suppliers added yet.',
      columns: const [
        ExcelColumn(label: '#', flex: 4, align: TextAlign.center),
        ExcelColumn(label: AppStrings.colSupplier, flex: 20),
        ExcelColumn(label: AppStrings.colCategory, flex: 9, align: TextAlign.center),
        ExcelColumn(label: 'Products', flex: 8, align: TextAlign.center),
        ExcelColumn(label: 'City', flex: 10),
        ExcelColumn(label: 'Phone', flex: 12),
        ExcelColumn(label: 'GSTIN', flex: 12),
        ExcelColumn(label: AppStrings.colPaid, flex: 9, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colDue, flex: 9, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colAction, flex: 10, align: TextAlign.center),
      ],
      rows: [
        for (int idx = 0; idx < list.length; idx++)
          () {
            final s = list[idx];
            final paid = state.supplierPaid(s.name);
            final due = state.supplierPending(s.name);
            final prodCount = state.supplierProducts.where((sp) => sp.supplierName.toLowerCase() == s.name.toLowerCase()).length;
            final supItems = state.items.where((m) => m.supplierName.toLowerCase() == s.name.toLowerCase()).toList();
            final supCat = state.supplierPrimaryCategory(s.name);
            return [
              Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierProductsScreen(supplier: s))),
            child: Text(s.name, style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
          ),
          Text(supCat, style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppTheme.scaled(11.5, prefs, context))),
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierProductsScreen(supplier: s))),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('$prodCount items', style: TextStyle(fontWeight: FontWeight.bold, color: accent, fontSize: AppTheme.scaled(10.5, prefs, context))),
            ),
          ),
          Text(s.city.isEmpty ? '-' : s.city),
          Text(s.phone.isEmpty ? '-' : s.phone),
          Text(s.gstNo.isEmpty ? '-' : s.gstNo),
          Text('₹${NumberFormat('#,##,##0.00').format(paid)}', style: const TextStyle(color: AppTheme.successGreen)),
          Text('₹${NumberFormat('#,##,##0.00').format(due)}', style: const TextStyle(color: AppTheme.dangerRed, fontWeight: FontWeight.bold)),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Manage Products',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: Icon(Icons.inventory_2_outlined, size: 15, color: accent),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierProductsScreen(supplier: s))),
              ),
              IconButton(
                tooltip: AppStrings.btnPdfPreview,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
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
                tooltip: 'Edit Supplier',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: const Icon(Icons.edit_outlined, size: 15),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierFormScreen(existing: s))),
              ),
              IconButton(
                tooltip: 'Delete Supplier',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: const Icon(Icons.delete_outline, size: 15, color: AppTheme.dangerRed),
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
      }(),
      ],
    );
  }

  Widget _buildSupplierProductsExcel(BuildContext context, LedgerState state, Color accent) {
    final prefs = state.prefs;
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = state.supplierProducts.where((sp) {
      if (sp.supplierName.trim().isEmpty) return false;
      if (_productCategoryFilter != AppStrings.catAll &&
          sp.category.trim().toLowerCase() != _productCategoryFilter.trim().toLowerCase()) {
        return false;
      }
      if (_productSupplierFilter != 'All Suppliers' &&
          sp.supplierName.trim().toLowerCase() != _productSupplierFilter.trim().toLowerCase()) {
        return false;
      }
      if (_productUnitFilter != 'All Units' &&
          sp.unit.trim().toLowerCase() != _productUnitFilter.trim().toLowerCase()) {
        return false;
      }
      if (_productRateFilter == 'Zero (₹0)' && sp.rate > 0) return false;
      if (_productRateFilter == 'Fixed (> ₹0)' && sp.rate <= 0) return false;
      if (q.isEmpty) return true;
      return sp.supplierName.toLowerCase().contains(q) ||
          sp.productName.toLowerCase().contains(q) ||
          sp.category.toLowerCase().contains(q) ||
          sp.unit.toLowerCase().contains(q) ||
          (sp.mm > 0 && sp.mm.toString().contains(q)) ||
          (sp.mtr > 0 && sp.mtr.toString().contains(q)) ||
          CategorySpecs.formatRate(sp.rate).toLowerCase().contains(q);
    }).toList();

    final showMm = list.any((sp) => CategorySpecs.usesMm(sp.category) || sp.mm > 0);
    final showMtr = list.any((sp) => CategorySpecs.usesMtr(sp.category) || sp.mtr > 0);

    return ExcelGridTable(
      prefs: prefs,
      emptyMessage: _hasProductFilters
          ? 'No products match the current search or filters.'
          : 'No supplier products added yet. Click a supplier to add their products.',
      columns: [
        const ExcelColumn(label: '#', flex: 5, align: TextAlign.center),
        const ExcelColumn(label: AppStrings.colSupplier, flex: 18),
        const ExcelColumn(label: AppStrings.colCategory, flex: 11),
        const ExcelColumn(label: AppStrings.colProduct, flex: 23),
        const ExcelColumn(label: 'Unit', flex: 8),
        if (showMm) const ExcelColumn(label: 'MM', flex: 8, align: TextAlign.right),
        if (showMtr) const ExcelColumn(label: 'Mtr', flex: 8, align: TextAlign.right),
        const ExcelColumn(label: 'Fixed Rate', flex: 11, align: TextAlign.right),
        const ExcelColumn(label: AppStrings.colAction, flex: 7, align: TextAlign.center),
      ],
      rows: [
        for (int idx = 0; idx < list.length; idx++)
          () {
            final sp = list[idx];
            return [
              Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
          Text(sp.supplierName, style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
          Text(sp.category, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(sp.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(sp.unit),
          if (showMm) Text(CategorySpecs.usesMm(sp.category) && sp.mm > 0 ? '${sp.mm}' : '-'),
          if (showMtr) Text(CategorySpecs.usesMtr(sp.category) && sp.mtr > 0 ? '${sp.mtr}' : '-'),
          Text('₹${CategorySpecs.formatRate(sp.rate)}', style: const TextStyle(fontWeight: FontWeight.bold)),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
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
                    title: 'Delete Supplier Product?',
                    message: 'Remove "${sp.productName}" from ${sp.supplierName}?',
                    confirmLabel: 'Delete',
                    confirmColor: AppTheme.dangerRed,
                    icon: Icons.delete_outline_rounded,
                    prefs: prefs,
                  );
                  if (!ok || !context.mounted) return;
                  await state.deleteSupplierProduct(sp.id!);
                  if (context.mounted) AppSnackBar.showInfo(context, message: 'Product "${sp.productName}" removed.');
                },
              ),
            ],
          ),
        ];
      }(),
      ],
    );
  }
}

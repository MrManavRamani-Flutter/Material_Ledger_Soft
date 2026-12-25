import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../models/material_product.dart';
import '../../models/supplier_product.dart';
import '../../providers/material_state.dart';

class _SpRow {
  final int? existingId;
  final int? existingProductId;
  String category;
  bool categoryOverridden = false;
  final nameCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final unitCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();

  _SpRow({this.existingId, this.existingProductId, this.category = AppStrings.catSequence}) {
    unitCtrl.text = CategorySpecs.defaultUnit(category);
  }

  factory _SpRow.fromExisting(SupplierProductModel sp) {
    final r = _SpRow(existingId: sp.id, existingProductId: sp.productId, category: sp.category);
    r.nameCtrl.text = sp.productName;
    r.rateCtrl.text = sp.rate.toStringAsFixed(2);
    r.unitCtrl.text = sp.unit;
    r.mmCtrl.text = sp.mm > 0 ? '${sp.mm}' : '';
    r.mtrCtrl.text = sp.mtr > 0 ? '${sp.mtr}' : '';
    return r;
  }

  void dispose() {
    nameCtrl.dispose();
    rateCtrl.dispose();
    unitCtrl.dispose();
    mmCtrl.dispose();
    mtrCtrl.dispose();
  }
}

/// Multi-Item Add / Single Edit Supplier Product screen (always linked to a Supplier).
class SupplierProductBatchScreen extends StatefulWidget {
  final String? lockedSupplier;
  final SupplierProductModel? existingProduct;
  const SupplierProductBatchScreen({super.key, this.lockedSupplier, this.existingProduct});

  @override
  State<SupplierProductBatchScreen> createState() => _SupplierProductBatchScreenState();
}

class _SupplierProductBatchScreenState extends State<SupplierProductBatchScreen> {
  String _supplier = '';
  String _defaultCategory = AppStrings.catSequence;
  final List<_SpRow> _rows = [];
  bool _saving = false;

  bool get _isEdit => widget.existingProduct != null;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    if (widget.existingProduct != null) {
      _supplier = widget.existingProduct!.supplierName;
      _rows.add(_SpRow.fromExisting(widget.existingProduct!));
    } else {
      _supplier = widget.lockedSupplier ?? state.activeSuppliers.firstOrNull?.name ?? '';
      _defaultCategory = state.supplierPrimaryCategory(_supplier);
      _rows.addAll([
        _SpRow(category: _defaultCategory),
        _SpRow(category: _defaultCategory),
        _SpRow(category: _defaultCategory),
      ]);
    }
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _applyDefaultCategoryToRows(String nextCat) {
    _defaultCategory = nextCat;
    for (final r in _rows) {
      if (r.categoryOverridden) continue;
      final oldDefault = CategorySpecs.defaultUnit(r.category);
      r.category = nextCat;
      if (r.unitCtrl.text.trim().isEmpty || r.unitCtrl.text.trim() == oldDefault) {
        r.unitCtrl.text = CategorySpecs.defaultUnit(nextCat);
      }
      if (!CategorySpecs.usesMm(nextCat)) r.mmCtrl.clear();
      if (!CategorySpecs.usesMtr(nextCat)) r.mtrCtrl.clear();
    }
  }

  Future<void> _saveAll(LedgerState state) async {
    if (_supplier.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Select a Supplier first.');
      return;
    }
    final valid = _rows.where((r) => r.nameCtrl.text.trim().isNotEmpty).toList();
    if (valid.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter at least one Product Name.');
      return;
    }
    if (_isEdit) {
      final ok = await AppConfirmDialog.show(
        context,
        title: 'Confirm Product Update?',
        message: 'Update "${valid.first.nameCtrl.text.trim()}" for $_supplier?',
        confirmLabel: AppStrings.btnUpdate,
        icon: Icons.edit_rounded,
        prefs: state.prefs,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      for (final r in valid) {
        final rate = double.tryParse(r.rateCtrl.text.trim()) ?? 0.0;
        final mm = CategorySpecs.usesMm(r.category) ? (double.tryParse(r.mmCtrl.text.trim()) ?? 0.0) : 0.0;
        final mtr = CategorySpecs.usesMtr(r.category) ? (double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0) : 0.0;
        final unit = r.unitCtrl.text.trim().isEmpty ? CategorySpecs.defaultUnit(r.category) : r.unitCtrl.text.trim();
        final prodId = await state.saveProduct(MaterialProduct(
          id: r.existingProductId,
          name: r.nameCtrl.text.trim(),
          category: r.category,
          defaultRate: rate,
          unit: unit,
          defaultMm: mm,
          defaultMtr: mtr,
        ));
        await state.saveSupplierProduct(SupplierProductModel(
          id: r.existingId,
          supplierName: _supplier,
          productId: prodId,
          productName: r.nameCtrl.text.trim(),
          category: r.category,
          rate: rate,
          unit: unit,
          mm: mm,
          mtr: mtr,
        ));
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(
        context,
        message: _isEdit ? 'Product updated for $_supplier.' : 'Added ${valid.length} product(s) for $_supplier.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final suppliers = state.activeSuppliers.map((s) => s.name).toList();
    if (_supplier.isNotEmpty && !suppliers.contains(_supplier)) suppliers.insert(0, _supplier);

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            // Single Clean Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.pop(context, false),
                        icon: const Icon(Icons.arrow_back_rounded, size: 19),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isEdit
                            ? 'Edit Product • $_supplier'
                            : (widget.lockedSupplier != null ? 'Add Products • ${widget.lockedSupplier}' : 'Add Products for Supplier'),
                        style: TextStyle(fontSize: AppTheme.scaled(15, prefs, context), fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (!_isEdit)
                        OutlinedButton.icon(
                          onPressed: () => setState(() => _rows.add(_SpRow(category: _defaultCategory))),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Add Row'),
                        ),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text(AppStrings.btnCancel),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _saveAll(state),
                        icon: const Icon(Icons.save_rounded, size: 16),
                        label: Text(_isEdit ? AppStrings.btnUpdate : AppStrings.btnSaveAll),
                        style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Supplier & Default Category Selector
            if (!_isEdit)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 320,
                      child: widget.lockedSupplier != null
                          ? Text('Supplier: ${widget.lockedSupplier}', style: TextStyle(fontSize: AppTheme.scaled(14, prefs, context), fontWeight: FontWeight.w800, color: accent))
                          : AppDropdown<String>(
                              label: AppStrings.colSupplier,
                              value: suppliers.contains(_supplier) ? _supplier : (suppliers.firstOrNull ?? ''),
                              prefs: prefs,
                              items: suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                              onChanged: (v) => setState(() {
                                _supplier = v ?? _supplier;
                                _applyDefaultCategoryToRows(state.supplierPrimaryCategory(_supplier));
                              }),
                            ),
                    ),
                    SizedBox(
                      width: 220,
                      child: AppDropdown<String>(
                        label: 'Default Category (All Rows)',
                        value: _defaultCategory,
                        prefs: prefs,
                        items: const [
                          DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                          DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                          DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            for (final r in _rows) {
                              if (r.nameCtrl.text.trim().isEmpty) r.categoryOverridden = false;
                            }
                            _applyDefaultCategoryToRows(v);
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            if (!_isEdit) const SizedBox(height: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(prefs.borderRadius)),
                        border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
                      ),
                      child: Row(
                        children: [
                          const Expanded(flex: 14, child: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 28, child: Text('Product Name *', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 12, child: Text('Fixed Rate (₹)', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 12, child: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (_rows.any((r) => CategorySpecs.usesMm(r.category)))
                            const Expanded(flex: 10, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (_rows.any((r) => CategorySpecs.usesMtr(r.category)))
                            const Expanded(flex: 10, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                          const SizedBox(width: 40, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _rows.length,
                        itemBuilder: (_, idx) {
                          final r = _rows[idx];
                          final showMmCol = _rows.any((x) => CategorySpecs.usesMm(x.category));
                          final showMtrCol = _rows.any((x) => CategorySpecs.usesMtr(x.category));
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceSubtle(context, prefs).withValues(alpha: 0.55),
                              border: Border.all(color: AppTheme.border(context, prefs)),
                              borderRadius: BorderRadius.circular(prefs.borderRadius),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 14,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: DropdownButtonFormField<String>(
                                      key: ValueKey('sp_cat_${idx}_${r.category}'),
                                      initialValue: r.category,
                                      isExpanded: true,
                                      dropdownColor: AppTheme.cardBg(context, prefs),
                                      decoration: const InputDecoration(isDense: true),
                                      items: const [
                                        DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                                        DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                                        DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                                      ],
                                      onChanged: (v) => setState(() {
                                        final nextCat = v ?? r.category;
                                        final oldDefault = CategorySpecs.defaultUnit(r.category);
                                        r.category = nextCat;
                                        r.categoryOverridden = true;
                                        if (r.unitCtrl.text.trim().isEmpty || r.unitCtrl.text.trim() == oldDefault) {
                                          r.unitCtrl.text = CategorySpecs.defaultUnit(nextCat);
                                        }
                                        if (!CategorySpecs.usesMm(nextCat)) r.mmCtrl.clear();
                                        if (!CategorySpecs.usesMtr(nextCat)) r.mtrCtrl.clear();
                                      }),
                                    ),
                                  ),
                                ),
                                Expanded(flex: 28, child: _tf(r.nameCtrl, 'Product Name *')),
                                Expanded(flex: 12, child: _tf(r.rateCtrl, 'Fixed Rate (₹)')),
                                Expanded(flex: 12, child: _tf(r.unitCtrl, 'Unit')),
                                if (showMmCol)
                                  Expanded(
                                    flex: 10,
                                    child: CategorySpecs.usesMm(r.category)
                                        ? _tf(r.mmCtrl, 'MM')
                                        : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                                  ),
                                if (showMtrCol)
                                  Expanded(
                                    flex: 10,
                                    child: CategorySpecs.usesMtr(r.category)
                                        ? _tf(r.mtrCtrl, 'Mtr')
                                        : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                                  ),
                                SizedBox(
                                  width: 40,
                                  child: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: AppTheme.dangerRed, size: 18),
                                    onPressed: (_isEdit || _rows.length <= 1) ? null : () => setState(() => _rows.removeAt(idx).dispose()),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tf(TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: TextField(controller: c, decoration: InputDecoration(hintText: hint)),
      );
}

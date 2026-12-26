import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/category_segmented_selector.dart';
import '../../models/material_product.dart';
import '../../models/supplier_product.dart';
import '../../providers/material_state.dart';

class _SpRow {
  final rowKey = GlobalKey();
  final int? existingId;
  final int? existingProductId;
  final nameCtrl = TextEditingController();
  final nameFocus = FocusNode();
  final rateCtrl = TextEditingController();
  final unitCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();

  _SpRow({this.existingId, this.existingProductId, String defaultUnit = 'firka'}) {
    unitCtrl.text = defaultUnit;
  }

  factory _SpRow.fromExisting(SupplierProductModel sp) {
    final r = _SpRow(
      existingId: sp.id,
      existingProductId: sp.productId,
      defaultUnit: sp.unit,
    );
    r.nameCtrl.text = sp.productName;
    r.rateCtrl.text = CategorySpecs.formatRate(sp.rate);
    r.mmCtrl.text = sp.mm > 0 ? '${sp.mm}' : '';
    r.mtrCtrl.text = sp.mtr > 0 ? '${sp.mtr}' : '';
    return r;
  }

  void dispose() {
    nameCtrl.dispose();
    nameFocus.dispose();
    rateCtrl.dispose();
    unitCtrl.dispose();
    mmCtrl.dispose();
    mtrCtrl.dispose();
  }
}

/// Multi-Item Add / Single Edit Supplier Product screen.
/// Category is determined at the Supplier level (top bar) so every row stays clean.
class SupplierProductBatchScreen extends StatefulWidget {
  final String? lockedSupplier;
  final SupplierProductModel? existingProduct;
  const SupplierProductBatchScreen({super.key, this.lockedSupplier, this.existingProduct});

  @override
  State<SupplierProductBatchScreen> createState() => _SupplierProductBatchScreenState();
}

class _SupplierProductBatchScreenState extends State<SupplierProductBatchScreen> {
  String _supplier = '';
  String _category = AppStrings.catSequence;
  final List<_SpRow> _rows = [];
  bool _saving = false;

  bool get _isEdit => widget.existingProduct != null;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    if (widget.existingProduct != null) {
      _supplier = widget.existingProduct!.supplierName;
      _category = widget.existingProduct!.category;
      _rows.add(_SpRow.fromExisting(widget.existingProduct!));
    } else {
      _supplier = widget.lockedSupplier ?? state.activeSuppliers.firstOrNull?.name ?? '';
      _category = state.supplierPrimaryCategory(_supplier);
      final unit = CategorySpecs.defaultUnit(_category);
      _rows.addAll([
        _SpRow(defaultUnit: unit),
        _SpRow(defaultUnit: unit),
        _SpRow(defaultUnit: unit),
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

  void _setCategory(String nextCat) {
    final oldDefault = CategorySpecs.defaultUnit(_category);
    final newDefault = CategorySpecs.defaultUnit(nextCat);
    _category = nextCat;
    for (final r in _rows) {
      if (r.unitCtrl.text.trim().isEmpty || r.unitCtrl.text.trim() == oldDefault) {
        r.unitCtrl.text = newDefault;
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
      final useMm = CategorySpecs.usesMm(_category);
      final useMtr = CategorySpecs.usesMtr(_category);
      final fallbackUnit = CategorySpecs.defaultUnit(_category);

      for (final r in valid) {
        final rate = double.tryParse(r.rateCtrl.text.trim()) ?? 0.0;
        final mm = useMm ? (double.tryParse(r.mmCtrl.text.trim()) ?? 0.0) : 0.0;
        final mtr = useMtr ? (double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0) : 0.0;
        final unit = r.unitCtrl.text.trim().isEmpty ? fallbackUnit : r.unitCtrl.text.trim();
        final prodId = await state.saveProduct(MaterialProduct(
          id: r.existingProductId,
          name: r.nameCtrl.text.trim(),
          category: _category,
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
          category: _category,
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
        message: _isEdit ? 'Product updated for $_supplier.' : 'Added ${valid.length} $_category product(s) for $_supplier.',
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

    final showMm = CategorySpecs.usesMm(_category);
    final showMtr = CategorySpecs.usesMtr(_category);

    void addRowAndFocus() {
      final row = _SpRow(defaultUnit: CategorySpecs.defaultUnit(_category));
      setState(() => _rows.add(row));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) row.nameFocus.requestFocus();
      });
      AppShortcuts.scrollRowIntoView(row.rowKey, delta: 1);
    }

    void moveRowFrom(int idx, int delta) {
      if (_rows.isEmpty) return;
      final nextIdx = (idx + delta).clamp(0, _rows.length - 1);
      final target = _rows[nextIdx];
      target.nameFocus.requestFocus();
      AppShortcuts.scrollRowIntoView(target.rowKey, delta: delta);
    }

    void moveRow(int delta) {
      if (_rows.isEmpty) return;
      final curIdx = _rows.indexWhere((r) => r.nameFocus.hasFocus);
      moveRowFrom(curIdx < 0 ? 0 : curIdx, delta);
    }

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () {
          if (!_saving) _saveAll(state);
        }),
        if (!_isEdit) AppShortcuts.action(prefs, ShortcutAction.newItem, addRowAndFocus),
        if (!_isEdit) AppShortcuts.action(prefs, ShortcutAction.addRow, addRowAndFocus),
        if (!_isEdit) AppShortcuts.mod(LogicalKeyboardKey.arrowUp, () => moveRow(-1)),
        if (!_isEdit) AppShortcuts.mod(LogicalKeyboardKey.arrowDown, () => moveRow(1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowLeft, () => FocusScope.of(context).previousFocus()),
        AppShortcuts.mod(LogicalKeyboardKey.arrowRight, () => FocusScope.of(context).nextFocus()),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context, false)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clean Header Bar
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
                          onPressed: addRowAndFocus,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: ShortcutButtonLabel(text: 'Add Row', action: ShortcutAction.addRow, prefs: prefs),
                        ),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: ShortcutButtonLabel(text: AppStrings.btnCancel, action: ShortcutAction.back, prefs: prefs),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _saveAll(state),
                        icon: const Icon(Icons.save_rounded, size: 16),
                        label: ShortcutButtonLabel(
                          text: _isEdit ? AppStrings.btnUpdate : AppStrings.btnSaveAll,
                          action: ShortcutAction.save,
                          prefs: prefs,
                          onAccent: true,
                        ),
                        style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Supplier & Single Category Selector Bar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.storefront_rounded, size: 18, color: accent),
                      const SizedBox(width: 8),
                      if (_isEdit || widget.lockedSupplier != null)
                        Text(
                          'Supplier: $_supplier',
                          style: TextStyle(fontSize: AppTheme.scaled(14, prefs, context), fontWeight: FontWeight.w800, color: accent),
                        )
                      else
                        SizedBox(
                          width: 300,
                          child: AppDropdown<String>(
                            label: AppStrings.colSupplier,
                            value: suppliers.contains(_supplier) ? _supplier : (suppliers.firstOrNull ?? ''),
                            prefs: prefs,
                            items: suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                            onChanged: (v) => setState(() {
                              _supplier = v ?? _supplier;
                              _setCategory(state.supplierPrimaryCategory(_supplier));
                            }),
                          ),
                        ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Supplier Category:',
                        style: TextStyle(
                          fontSize: AppTheme.scaled(12, prefs, context),
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary(context, prefs),
                        ),
                      ),
                      const SizedBox(width: 10),
                      CategorySegmentedSelector(
                        value: _category,
                        onChanged: (cat) => setState(() => _setCategory(cat)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ShortcutHintStrip(
              prefs: prefs,
              hints: [
                ('Tab / ↵ / Ctrl+→', 'Next Field'),
                ('Shift+Tab / Ctrl+←', 'Prev Field'),
                if (!_isEdit) ('↑/↓ / Ctrl+↑/↓', 'Prev/Next Row'),
                if (!_isEdit) (AppShortcuts.label(prefs, ShortcutAction.addRow), 'Add Row'),
                (AppShortcuts.label(prefs, ShortcutAction.save), _isEdit ? 'Update' : 'Save All'),
                (AppShortcuts.label(prefs, ShortcutAction.back), 'Back'),
              ],
            ),
            const SizedBox(height: 10),
            // Clean Product Table (No per-row Category clutter)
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
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(prefs.borderRadius)),
                        border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 34, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                          const Expanded(flex: 38, child: Text('Product Name *', style: TextStyle(fontWeight: FontWeight.bold))),
                          Expanded(
                            flex: 16,
                            child: Text(
                              showMtr ? '1-Mtr Rate (₹)' : 'Fixed Rate (₹)',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Expanded(flex: 14, child: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (showMm) const Expanded(flex: 10, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (showMtr) const Expanded(flex: 10, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                          const SizedBox(width: 44, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        cacheExtent: 1000,
                        padding: const EdgeInsets.all(12),
                        itemCount: _rows.length,
                        itemBuilder: (_, idx) {
                          final r = _rows[idx];
                          return Container(
                            key: r.rowKey,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceSubtle(context, prefs).withValues(alpha: 0.55),
                              border: Border.all(color: AppTheme.border(context, prefs)),
                              borderRadius: BorderRadius.circular(prefs.borderRadius),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 34,
                                  child: Text(
                                    '${idx + 1}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs)),
                                  ),
                                ),
                                Expanded(flex: 38, child: _tf(r.nameCtrl, 'Product Name *', focusNode: r.nameFocus, upperCase: true, onRowMove: (d) => moveRowFrom(idx, d))),
                                Expanded(flex: 16, child: _tf(r.rateCtrl, 'Fixed Rate (₹)', onRowMove: (d) => moveRowFrom(idx, d))),
                                Expanded(flex: 14, child: _tf(r.unitCtrl, 'Unit', onRowMove: (d) => moveRowFrom(idx, d))),
                                if (showMm) Expanded(flex: 10, child: _tf(r.mmCtrl, 'MM', onRowMove: (d) => moveRowFrom(idx, d))),
                                if (showMtr) Expanded(flex: 10, child: _tf(r.mtrCtrl, 'Mtr', onRowMove: (d) => moveRowFrom(idx, d))),
                                SizedBox(
                                  width: 44,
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
    ),
    );
  }

  Widget _tf(TextEditingController c, String hint, {FocusNode? focusNode, bool upperCase = false, ValueChanged<int>? onRowMove}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: AppCellTextField(
          controller: c,
          hintText: hint,
          focusNode: focusNode,
          textCapitalization: upperCase ? TextCapitalization.characters : TextCapitalization.none,
          inputFormatters: upperCase ? const [UpperCaseTextFormatter()] : null,
          onRowMove: onRowMove,
        ),
      );
}

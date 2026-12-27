import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_date_input_field.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_password_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/category_segmented_selector.dart';
import '../../core/widgets/product_unit_badge.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';

class _BatchMaterialRow {
  final rowKey = GlobalKey();
  FocusNode? productFocus;
  final mmFocus = FocusNode();
  final mtrFocus = FocusNode();
  final qtyFocus = FocusNode();
  final rateFocus = FocusNode();
  final productCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();
  final qtyCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  bool rateLocked = true; // Locks 1-meter / fixed catalog rate so Qty/Mtr edits never overwrite it
  bool typeLocked = false;

  _BatchMaterialRow();

  void focusNextRequired(String category) {
    if (CategorySpecs.usesMm(category) && mmCtrl.text.trim().isEmpty) {
      mmFocus.requestFocus();
    } else if (CategorySpecs.usesMtr(category)) {
      mtrFocus.requestFocus();
    } else {
      qtyFocus.requestFocus();
    }
  }

  double get mtr => double.tryParse(mtrCtrl.text.trim()) ?? 0.0;
  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
  double get rate => double.tryParse(rateCtrl.text.trim()) ?? 0.0;
  double amountFor(String category) => CategorySpecs.calculateAmount(category: category, mtr: mtr, qty: qty, rate: rate);

  void dispose() {
    mmFocus.dispose();
    mtrFocus.dispose();
    qtyFocus.dispose();
    rateFocus.dispose();
    productCtrl.dispose();
    typeCtrl.dispose();
    mmCtrl.dispose();
    mtrCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
    notesCtrl.dispose();
  }
}

/// Dedicated full-screen Multi-Item Material / Challan Batch Entry screen.
/// Keeps 1-meter / catalog fixed rates locked unless explicitly unlocked.
class AddMaterialBatchScreen extends StatefulWidget {
  final String initialCategory;
  const AddMaterialBatchScreen({super.key, this.initialCategory = AppStrings.catSequence});

  @override
  State<AddMaterialBatchScreen> createState() => _AddMaterialBatchScreenState();
}

class _AddMaterialBatchScreenState extends State<AddMaterialBatchScreen> {
  DateTime _date = DateTime.now();
  String _supplier = '';
  String _category = AppStrings.catSequence;
  final _challanCtrl = TextEditingController();
  final _paidCtrl = TextEditingController(text: '0');
  final List<_BatchMaterialRow> _rows = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    _date = state.lastEntryDate;
    _supplier = state.lastEntrySupplier;
    _category = widget.initialCategory == AppStrings.catAll
        ? state.supplierPrimaryCategory(_supplier)
        : widget.initialCategory;
    _rows.add(_BatchMaterialRow());
    _rows.add(_BatchMaterialRow());
  }

  @override
  void dispose() {
    _challanCtrl.dispose();
    _paidCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _applyProductSuggestion(_BatchMaterialRow row, String productName, LedgerState state) {
    final sp = state.supplierProducts
        .where((x) =>
            x.supplierName.toLowerCase() == _supplier.toLowerCase() &&
            x.productName.toLowerCase() == productName.toLowerCase())
        .firstOrNull;
    if (sp != null) {
      _category = sp.category;
      row.typeCtrl.text = sp.unit;
      row.typeLocked = sp.unit.trim().isNotEmpty;
      row.mmCtrl.text = CategorySpecs.usesMm(_category) && sp.mm > 0 ? '${sp.mm}' : '';
      row.mtrCtrl.clear();
      row.rateCtrl.text = CategorySpecs.formatRate(sp.rate);
      row.rateLocked = sp.rate > 0;
      setState(() {});
      return;
    }
    final prod = state.products.where((p) => p.name.toLowerCase() == productName.toLowerCase()).firstOrNull;
    if (prod != null) {
      _category = prod.category;
      row.typeCtrl.text = prod.unit;
      row.typeLocked = prod.unit.trim().isNotEmpty;
      row.mmCtrl.text = CategorySpecs.usesMm(_category) && prod.defaultMm > 0 ? '${prod.defaultMm}' : '';
      row.mtrCtrl.clear();
      row.rateCtrl.text = CategorySpecs.formatRate(prod.defaultRate);
      row.rateLocked = prod.defaultRate > 0;
      setState(() {});
    }
  }

  Future<void> _saveAll(LedgerState state) async {
    final challanNo = _challanCtrl.text.trim();
    if (challanNo.isNotEmpty) {
      final matches = state.findMatchingChallans(challanNo, supplierName: _supplier);
      final cur = state.prefs.currencySymbol;
      String fmtMatches(List list) => list
          .take(3)
          .map((c) => '#${c.challanNo} (${c.supplierName.isEmpty ? "Direct" : c.supplierName} • ${DateFormat('dd-MM-yyyy').format(c.date)} • $cur${c.totalAmount.toStringAsFixed(2)})')
          .join(', ');
      if (matches.exact.isNotEmpty) {
        AppSnackBar.showWarning(
          context,
          message: 'Duplicate Challan not allowed! Existing: ${fmtMatches(matches.exact)}',
        );
        return;
      }
      if (matches.similar.isNotEmpty) {
        final proceed = await AppConfirmDialog.show(
          context,
          title: 'Similar Challan Number Found',
          message: 'Challan #$challanNo looks similar to:\n${fmtMatches(matches.similar)}\n\nDo you still want to save?',
          confirmLabel: 'Save Anyway',
          confirmColor: Colors.amber.shade700,
          icon: Icons.warning_amber_rounded,
          prefs: state.prefs,
        );
        if (!proceed || !mounted) return;
      }
    }
    final validRows = _rows.where((r) => r.productCtrl.text.trim().isNotEmpty && r.qty > 0).toList();
    if (validRows.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter at least one Product with Qty > 0.');
      return;
    }
    setState(() => _saving = true);
    try {
      final totalAll = validRows.fold<double>(0.0, (s, r) => s + r.amountFor(_category));
      double remainingPaid = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, totalAll);
      for (final r in validRows) {
        final amt = r.amountFor(_category);
        final alloc = remainingPaid.clamp(0.0, amt);
        remainingPaid = (remainingPaid - alloc).clamp(0.0, double.infinity);
        await state.saveMaterial(MaterialEntry(
          challanNo: _challanCtrl.text.trim(),
          supplierName: _supplier,
          date: _date,
          category: _category,
          productName: r.productCtrl.text.trim(),
          itemType: r.typeCtrl.text.trim(),
          mm: CategorySpecs.usesMm(_category) ? (double.tryParse(r.mmCtrl.text.trim()) ?? 0.0) : 0.0,
          mtr: CategorySpecs.usesMtr(_category) ? (double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0) : 0.0,
          qty: r.qty,
          rate: r.rate,
          amount: amt,
          paidAmount: alloc,
          paymentStatus: MaterialEntry.deriveStatus(amt, alloc),
          paymentDate: alloc > 0 ? _date : null,
          notes: r.notesCtrl.text.trim(),
        ));
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(context, message: 'Saved ${validRows.length} material items.');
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
    final availableCats = state.supplierAvailableCategories(_supplier);
    if (!availableCats.contains(_category)) {
      _category = availableCats.first;
    }
    final matchingSp = state.supplierProducts
        .where((sp) =>
            _supplier.isNotEmpty &&
            sp.supplierName.toLowerCase() == _supplier.toLowerCase() &&
            sp.category == _category)
        .toList();
    final productUnitMap = <String, String>{
      if (_supplier.isNotEmpty)
        for (final sp in matchingSp) sp.productName.toUpperCase(): sp.unit
      else
        for (final p in state.products.where((p) => p.category == _category)) p.name.toUpperCase(): p.unit,
    };
    final productSuggestions = _supplier.isNotEmpty
        ? (matchingSp.map((sp) => sp.productName).toSet().toList()..sort())
        : (state.products.where((p) => p.category == _category).map((p) => p.name).toSet().toList()..sort());
    final grandTotal = _rows.fold<double>(0.0, (s, r) => s + r.amountFor(_category));

    void addRow() {
      final row = _BatchMaterialRow();
      setState(() => _rows.add(row));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) row.productFocus?.requestFocus();
      });
      AppShortcuts.scrollRowIntoView(row.rowKey, delta: 1);
    }

    void moveRowFrom(int idx, int delta) {
      if (_rows.isEmpty) return;
      final nextIdx = (idx + delta).clamp(0, _rows.length - 1);
      final target = _rows[nextIdx];
      target.productFocus?.requestFocus();
      AppShortcuts.scrollRowIntoView(target.rowKey, delta: delta);
    }

    void moveRow(int delta) {
      if (_rows.isEmpty) return;
      final curIdx = _rows.indexWhere((r) => r.productFocus?.hasFocus ?? false);
      moveRowFrom(curIdx < 0 ? 0 : curIdx, delta);
    }

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () {
          if (!_saving) _saveAll(state);
        }),
        AppShortcuts.action(prefs, ShortcutAction.newItem, addRow),
        AppShortcuts.action(prefs, ShortcutAction.addRow, addRow),
        AppShortcuts.mod(LogicalKeyboardKey.arrowUp, () => moveRow(-1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowDown, () => moveRow(1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowLeft, () => FocusScope.of(context).previousFocus()),
        AppShortcuts.mod(LogicalKeyboardKey.arrowRight, () => FocusScope.of(context).nextFocus()),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context, false)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: const Text('Multi-Item Material / Challan Entry'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _saveAll(state),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: ShortcutButtonLabel(
                text: '${AppStrings.btnSaveAll} (₹${grandTotal.toStringAsFixed(2)})',
                action: ShortcutAction.save,
                prefs: prefs,
                onAccent: true,
              ),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: AppTheme.cardBg(context, prefs),
            child: Row(
              children: [
                AppDateInputField(
                  label: 'Challan Date',
                  value: _date,
                  prefs: prefs,
                  autofocus: true,
                  onChanged: (d) {
                    setState(() => _date = d);
                    state.rememberEntryContext(date: d);
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AppDropdown<String>(
                    label: AppStrings.colSupplier,
                    value: suppliers.contains(_supplier) ? _supplier : '',
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Direct / No Supplier')),
                      ...suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                    ],
                    onChanged: (v) => setState(() {
                      _supplier = v ?? '';
                      state.rememberEntryContext(supplier: _supplier);
                      if (_supplier.isNotEmpty) {
                        final cats = state.supplierAvailableCategories(_supplier);
                        _category = cats.contains(state.supplierPrimaryCategory(_supplier))
                            ? state.supplierPrimaryCategory(_supplier)
                            : cats.first;
                        for (final r in _rows) {
                          r.productCtrl.clear();
                          r.typeCtrl.clear();
                          r.typeLocked = false;
                          r.rateCtrl.clear();
                          r.rateLocked = true;
                          if (!CategorySpecs.usesMm(_category)) r.mmCtrl.clear();
                          if (!CategorySpecs.usesMtr(_category)) r.mtrCtrl.clear();
                        }
                      }
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                CategorySegmentedSelector(
                  value: _category,
                  enabledCategories: _supplier.isEmpty ? null : availableCats,
                  onChanged: (cat) => setState(() {
                    _category = cat;
                    final validProds = state.supplierProducts
                        .where((sp) => sp.supplierName.toLowerCase() == _supplier.toLowerCase() && sp.category == _category)
                        .map((sp) => sp.productName.toUpperCase())
                        .toSet();
                    for (final r in _rows) {
                      if (_supplier.isNotEmpty && !validProds.contains(r.productCtrl.text.trim().toUpperCase())) {
                        r.productCtrl.clear();
                        r.rateCtrl.clear();
                        r.rateLocked = true;
                      }
                      if (!CategorySpecs.usesMm(_category)) r.mmCtrl.clear();
                      if (!CategorySpecs.usesMtr(_category)) r.mtrCtrl.clear();
                    }
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: AppStrings.colChallan,
                    controller: _challanCtrl,
                    prefs: prefs,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: AppTextField(label: 'Challan Paid (₹)', controller: _paidCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: addRow,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: ShortcutButtonLabel(text: 'Add Row', action: ShortcutAction.addRow, prefs: prefs),
                ),
              ],
            ),
          ),
          Builder(
            builder: (context) {
              final ch = _challanCtrl.text.trim();
              if (ch.isEmpty) return const SizedBox.shrink();
              final matches = state.findMatchingChallans(ch, supplierName: _supplier);
              if (matches.exact.isEmpty && matches.similar.isEmpty) return const SizedBox.shrink();
              final isExact = matches.exact.isNotEmpty;
              final list = isExact ? matches.exact : matches.similar;
              final bannerColor = isExact ? AppTheme.dangerRed : Colors.amber.shade700;
              final summary = list
                  .take(3)
                  .map((c) => '#${c.challanNo} (${c.supplierName.isEmpty ? "Direct" : c.supplierName} • ${DateFormat('dd-MM-yyyy').format(c.date)})')
                  .join(', ');
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: bannerColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: bannerColor.withValues(alpha: 0.7)),
                ),
                child: Row(
                  children: [
                    Icon(isExact ? Icons.error_outline_rounded : Icons.warning_amber_rounded, size: 16, color: bannerColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isExact ? 'Duplicate Challan! $summary already exists.' : 'Similar Challan found: $summary',
                        style: TextStyle(fontSize: AppTheme.scaled(12, prefs, context), fontWeight: FontWeight.w700, color: bannerColor),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ShortcutHintStrip(
              prefs: prefs,
              hints: [
                ('Tab / ↵ / Ctrl+→', 'Next Field'),
                ('Shift+Tab / Ctrl+←', 'Prev Field'),
                ('↑/↓ / Ctrl+↑/↓', 'Prev/Next Row'),
                ('↑/↓ (Product)', 'Pick Item'),
                (AppShortcuts.label(prefs, ShortcutAction.addRow), 'Add Row'),
                (AppShortcuts.label(prefs, ShortcutAction.save), 'Save All'),
                (AppShortcuts.label(prefs, ShortcutAction.back), 'Back'),
              ],
            ),
          ),
          // Excel Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: AppTheme.surfaceSubtle(context, prefs),
            child: Row(
              children: [
                const Expanded(flex: 35, child: Text('Product (Unit)', style: TextStyle(fontWeight: FontWeight.bold))),
                if (CategorySpecs.usesMm(_category))
                  const Expanded(flex: 9, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                if (CategorySpecs.usesMtr(_category))
                  const Expanded(flex: 9, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 10, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(
                  flex: 14,
                  child: Text(
                    CategorySpecs.usesMtr(_category) ? '1-Mtr / Rate (Lock)' : 'Rate (Lock)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const Expanded(flex: 12, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 8, child: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              cacheExtent: 1000,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _rows.length,
              itemBuilder: (_, idx) {
                final r = _rows[idx];
                final showMmCol = CategorySpecs.usesMm(_category);
                final showMtrCol = CategorySpecs.usesMtr(_category);
                return Container(
                  key: r.rowKey,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg(context, prefs),
                    border: Border.all(color: AppTheme.border(context, prefs)),
                    borderRadius: BorderRadius.circular(prefs.borderRadius),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 35,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Autocomplete<String>(
                            optionsBuilder: (tv) {
                              final q = tv.text.trim().toLowerCase();
                              if (q.isEmpty) return productSuggestions;
                              return productSuggestions.where((p) {
                                final u = (productUnitMap[p.toUpperCase()] ?? '').toLowerCase();
                                return p.toLowerCase().contains(q) || u.contains(q);
                              });
                            },
                            optionsViewBuilder: (ctx, onSel, opts) => buildProductUnitOptionsView(
                              context: ctx,
                              onSelected: onSel,
                              options: opts,
                              unitMap: productUnitMap,
                              prefs: prefs,
                              accent: accent,
                            ),
                            onSelected: (sel) {
                              r.productCtrl.text = sel;
                              _applyProductSuggestion(r, sel, state);
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) r.focusNextRequired(_category);
                              });
                            },
                            fieldViewBuilder: (ctx, ctrl, fn, onSubmit) {
                              r.productFocus = fn;
                              if (ctrl.text != r.productCtrl.text) {
                                ctrl.value = TextEditingValue(
                                  text: r.productCtrl.text,
                                  selection: TextSelection.collapsed(offset: r.productCtrl.text.length),
                                );
                              }
                              return TextField(
                                controller: ctrl,
                                focusNode: fn,
                                textCapitalization: TextCapitalization.characters,
                                inputFormatters: const [UpperCaseTextFormatter()],
                                onChanged: (v) => r.productCtrl.text = v,
                                onSubmitted: (_) => onSubmit(),
                                decoration: InputDecoration(
                                  hintText: productSuggestions.isEmpty ? 'No linked products' : 'Search product or unit...',
                                  isDense: true,
                                  suffixIcon: ProductUnitBadge(unit: r.typeCtrl.text, prefs: prefs, accent: accent),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (showMmCol)
                        Expanded(
                          flex: 9,
                          child: _cellField(r.mmCtrl, 'mm', focusNode: r.mmFocus, onChanged: (_) => setState(() {}), onRowMove: (d) => moveRowFrom(idx, d)),
                        ),
                      if (showMtrCol)
                        Expanded(
                          flex: 9,
                          child: _cellField(r.mtrCtrl, 'mtr', focusNode: r.mtrFocus, onChanged: (_) => setState(() {}), onRowMove: (d) => moveRowFrom(idx, d)),
                        ),
                      Expanded(
                        flex: 10,
                        child: _cellField(
                          r.qtyCtrl,
                          'Qty',
                          focusNode: r.qtyFocus,
                          onChanged: (v) {
                            setState(() {
                              if (idx == _rows.length - 1 &&
                                  v.trim().isNotEmpty &&
                                  r.productCtrl.text.trim().isNotEmpty) {
                                _rows.add(_BatchMaterialRow());
                              }
                            });
                          },
                          onRowMove: (d) => moveRowFrom(idx, d),
                          onSubmitted: () {
                            if (r.rateLocked && r.rateCtrl.text.isNotEmpty && idx + 1 < _rows.length) {
                              final nextRow = _rows[idx + 1];
                              nextRow.productFocus?.requestFocus();
                              AppShortcuts.scrollRowIntoView(nextRow.rowKey, delta: 1);
                            } else {
                              FocusScope.of(context).nextFocus();
                            }
                          },
                        ),
                      ),
                      Expanded(
                        flex: 14,
                        child: Row(
                          children: [
                            Expanded(
                              child: (r.rateLocked && r.rateCtrl.text.isNotEmpty)
                                  ? Focus(
                                      skipTraversal: true,
                                      descendantsAreFocusable: false,
                                      child: _cellField(
                                        r.rateCtrl,
                                        'Rate',
                                        focusNode: r.rateFocus,
                                        readOnly: true,
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    )
                                  : _cellField(
                                      r.rateCtrl,
                                      'Rate',
                                      focusNode: r.rateFocus,
                                      onChanged: (_) => setState(() {}),
                                      onRowMove: (d) => moveRowFrom(idx, d),
                                      onSubmitted: () {
                                        if (idx + 1 < _rows.length) {
                                          final nextRow = _rows[idx + 1];
                                          nextRow.productFocus?.requestFocus();
                                          AppShortcuts.scrollRowIntoView(nextRow.rowKey, delta: 1);
                                        } else {
                                          FocusScope.of(context).nextFocus();
                                        }
                                      },
                                    ),
                            ),
                            Focus(
                              skipTraversal: true,
                              descendantsAreFocusable: false,
                              child: IconButton(
                                tooltip: r.rateLocked ? 'Rate Locked (Password Required)' : 'Lock Rate',
                                icon: Icon(r.rateLocked ? Icons.lock_rounded : Icons.lock_open_rounded, size: 15, color: r.rateLocked ? accent : null),
                                onPressed: () async {
                                  if (!r.rateLocked) {
                                    setState(() => r.rateLocked = true);
                                    return;
                                  }
                                  final ok = await AppPasswordDialog.verify(context, prefs: prefs);
                                  if (ok && mounted) setState(() => r.rateLocked = false);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 12,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text('₹${r.amountFor(_category).toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                        ),
                      ),
                      Expanded(
                        flex: 8,
                        child: Focus(
                          skipTraversal: true,
                          descendantsAreFocusable: false,
                          child: IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppTheme.dangerRed, size: 18),
                            onPressed: _rows.length > 1
                                ? () => setState(() {
                                      _rows.removeAt(idx).dispose();
                                    })
                                : null,
                          ),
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
    );
  }

  Widget _cellField(
    TextEditingController ctrl,
    String hint, {
    FocusNode? focusNode,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
    ValueChanged<int>? onRowMove,
    VoidCallback? onSubmitted,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AppCellTextField(
        controller: ctrl,
        focusNode: focusNode,
        hintText: hint,
        readOnly: readOnly,
        isDense: true,
        onChanged: onChanged,
        onRowMove: onRowMove,
        onSubmitted: onSubmitted,
      ),
    );
  }
}

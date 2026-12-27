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
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/category_segmented_selector.dart';
import '../../core/widgets/product_unit_badge.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';
import '../suppliers/supplier_product_batch_screen.dart';

class _ChallanItemDraft {
  final rowKey = GlobalKey();
  FocusNode? productFocus;
  final mmFocus = FocusNode();
  final mtrFocus = FocusNode();
  final qtyFocus = FocusNode();
  final rateFocus = FocusNode();
  final bool isExistingRow;
  final String originalProductName;
  final productCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();
  final qtyCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  bool rateLocked = false;
  bool typeLocked = false;

  _ChallanItemDraft({this.isExistingRow = false, this.originalProductName = ''});

  factory _ChallanItemDraft.fromEntry(MaterialEntry e) {
    final d = _ChallanItemDraft(
      isExistingRow: true,
      originalProductName: e.productName.trim().toUpperCase(),
    );
    d.productCtrl.text = e.productName;
    d.typeCtrl.text = e.itemType;
    d.typeLocked = e.itemType.trim().isNotEmpty;
    d.mmCtrl.text = e.mm > 0 ? '${e.mm}' : '';
    d.mtrCtrl.text = e.mtr > 0 ? '${e.mtr}' : '';
    d.qtyCtrl.text = '${e.qty}';
    d.rateCtrl.text = e.rate > 0 ? CategorySpecs.formatRate(e.rate) : '';
    d.notesCtrl.text = e.notes;
    d.rateLocked = e.rate > 0;
    return d;
  }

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

/// Full-screen Add / Update Challan workspace with structured cards,
/// supplier-linked product auto-suggest, live payment allocation, and update confirmation.
class ChallanFormScreen extends StatefulWidget {
  final ChallanSummary? existing;
  final bool isEmbeddedTab;
  const ChallanFormScreen({super.key, this.existing, this.isEmbeddedTab = false});

  @override
  State<ChallanFormScreen> createState() => _ChallanFormScreenState();
}

class _ChallanFormScreenState extends State<ChallanFormScreen> {
  late DateTime _date;
  late String _supplier;
  String _category = AppStrings.catSequence;
  late final TextEditingController _challanCtrl;
  late final TextEditingController _paidCtrl;
  final List<_ChallanItemDraft> _rows = [];
  bool _saving = false;
  String _lastAlertedDuplicateKey = '';

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    final ex = widget.existing;
    if (ex != null) {
      _date = ex.date;
      _supplier = ex.supplierName;
      _category = ex.items.firstOrNull?.category ?? state.supplierPrimaryCategory(_supplier);
      _challanCtrl = TextEditingController(text: ex.challanNo);
      _paidCtrl = TextEditingController(text: ex.paidAmount.toStringAsFixed(2));
      for (final item in ex.items) {
        final draft = _ChallanItemDraft.fromEntry(item);
        if (draft.typeCtrl.text.trim().isEmpty) {
          final sp = state.supplierProducts
              .where((x) =>
                  x.supplierName.toLowerCase() == _supplier.toLowerCase() &&
                  x.productName.toLowerCase() == item.productName.toLowerCase())
              .firstOrNull;
          if (sp != null && sp.unit.isNotEmpty) {
            draft.typeCtrl.text = sp.unit;
            draft.typeLocked = true;
          }
        }
        _rows.add(draft);
      }
      if (_rows.isEmpty) _rows.add(_ChallanItemDraft());
    } else {
      _date = state.lastEntryDate;
      _supplier = state.lastEntrySupplier;
      _category = state.supplierPrimaryCategory(_supplier);
      _challanCtrl = TextEditingController();
      _paidCtrl = TextEditingController(text: '0');
      _rows.add(_ChallanItemDraft());
    }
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

  void _applyProductSuggestion(_ChallanItemDraft row, String productName, LedgerState state) {
    // When editing an existing challan row and keeping the same product, preserve the challan's own non-zero saved rate.
    if (row.isExistingRow &&
        productName.trim().toUpperCase() == row.originalProductName &&
        row.rate > 0) {
      return;
    }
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
    }
  }

  String _formatChallanMatches(List<ChallanSummary> matches, String cur) {
    return matches
        .take(3)
        .map((c) => '#${c.challanNo} (${c.supplierName.isEmpty ? "Direct" : c.supplierName} • ${DateFormat('dd-MM-yyyy').format(c.date)} • $cur${c.totalAmount.toStringAsFixed(2)})')
        .join(', ');
  }

  void _checkChallanDuplicateAlert(LedgerState state) {
    final no = _challanCtrl.text.trim();
    if (no.isEmpty) {
      _lastAlertedDuplicateKey = '';
      return;
    }
    final matches = state.findMatchingChallans(
      no,
      supplierName: _supplier,
      ignoreChallanNo: widget.existing?.challanNo,
      ignoreSupplierName: widget.existing?.supplierName,
    );
    if (matches.exact.isEmpty && matches.similar.isEmpty) {
      _lastAlertedDuplicateKey = '';
      return;
    }
    final key = '${_supplier.trim().toLowerCase()}|${no.toLowerCase()}|${matches.exact.length}|${matches.similar.length}';
    if (key == _lastAlertedDuplicateKey) return;
    _lastAlertedDuplicateKey = key;
    final cur = state.prefs.currencySymbol;
    if (matches.exact.isNotEmpty) {
      AppSnackBar.showWarning(
        context,
        message: 'Duplicate Challan! ${_formatChallanMatches(matches.exact, cur)} already exists.',
      );
    } else if (matches.similar.isNotEmpty) {
      AppSnackBar.showWarning(
        context,
        message: 'Similar Challan found: ${_formatChallanMatches(matches.similar, cur)}',
      );
    }
  }

  Future<void> _save(LedgerState state) async {
    final challanNo = _challanCtrl.text.trim();
    if (challanNo.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter Challan Number.');
      return;
    }
    final matches = state.findMatchingChallans(
      challanNo,
      supplierName: _supplier,
      ignoreChallanNo: widget.existing?.challanNo,
      ignoreSupplierName: widget.existing?.supplierName,
    );
    final cur = state.prefs.currencySymbol;
    if (matches.exact.isNotEmpty) {
      AppSnackBar.showWarning(
        context,
        message: 'Duplicate Challan not allowed! Existing: ${_formatChallanMatches(matches.exact, cur)}',
      );
      return;
    }
    if (matches.similar.isNotEmpty) {
      final proceed = await AppConfirmDialog.show(
        context,
        title: 'Similar Challan Number Found',
        message: 'Challan #$challanNo looks similar to existing challan(s):\n${_formatChallanMatches(matches.similar, cur)}\n\nDo you still want to save?',
        confirmLabel: 'Save Anyway',
        confirmColor: Colors.amber.shade700,
        icon: Icons.warning_amber_rounded,
        prefs: state.prefs,
      );
      if (!proceed || !mounted) return;
    }
    final validRows = _rows.where((r) => r.productCtrl.text.trim().isNotEmpty && r.qty > 0).toList();
    if (validRows.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Add at least one Product with Qty > 0.');
      return;
    }

    final totalAll = validRows.fold<double>(0.0, (s, r) => s + r.amountFor(_category));
    final paidInput = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, totalAll);

    if (_isEdit) {
      final ok = await AppConfirmDialog.show(
        context,
        title: 'Confirm Challan Update?',
        message: 'Update Challan #$challanNo ($_supplier) with ${validRows.length} item(s) totaling ${state.prefs.currencySymbol}${totalAll.toStringAsFixed(2)}?',
        confirmLabel: AppStrings.btnUpdate,
        icon: Icons.edit_rounded,
        prefs: state.prefs,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      double remainingPaid = paidInput;
      final entries = <MaterialEntry>[];
      for (final r in validRows) {
        final amt = r.amountFor(_category);
        final alloc = remainingPaid.clamp(0.0, amt);
        remainingPaid = (remainingPaid - alloc).clamp(0.0, double.infinity);
        entries.add(MaterialEntry(
          challanNo: challanNo,
          supplierName: _supplier.trim(),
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

      await state.saveChallan(
        oldChallanNo: widget.existing?.challanNo,
        oldSupplierName: widget.existing?.supplierName,
        items: entries,
      );
      if (!mounted) return;
      if (widget.isEmbeddedTab) {
        _challanCtrl.clear();
        _paidCtrl.text = '0';
        for (final r in _rows) {
          r.dispose();
        }
        _rows
          ..clear()
          ..add(_ChallanItemDraft());
        setState(() {});
      } else {
        Navigator.pop(context, true);
      }
      AppSnackBar.showSuccess(
        context,
        message: _isEdit ? 'Challan #$challanNo updated.' : 'Challan #$challanNo saved.',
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
    if (_supplier.isNotEmpty && !suppliers.contains(_supplier)) {
      suppliers.insert(0, _supplier);
    }
    final availableCats = state.supplierAvailableCategories(_supplier);
    if (!availableCats.contains(_category)) {
      _category = availableCats.first;
    }
    final matchingProducts = state.supplierProducts
        .where((sp) =>
            _supplier.isNotEmpty &&
            sp.supplierName.toLowerCase() == _supplier.toLowerCase() &&
            sp.category == _category)
        .toList();
    final productUnitMap = <String, String>{
      for (final sp in matchingProducts) sp.productName.toUpperCase(): sp.unit,
    };
    final productSuggestions = matchingProducts.map((sp) => sp.productName).toSet().toList()..sort();

    final grandTotal = _rows.fold<double>(0.0, (s, r) => s + r.amountFor(_category));
    final paidVal = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, grandTotal);
    final dueVal = (grandTotal - paidVal).clamp(0.0, double.infinity);
    final liveStatus = MaterialEntry.deriveStatus(grandTotal, paidVal);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    void addRow() {
      final row = _ChallanItemDraft();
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
          if (!_saving) _save(state);
        }),
        AppShortcuts.action(prefs, ShortcutAction.newItem, addRow),
        AppShortcuts.action(prefs, ShortcutAction.addRow, addRow),
        AppShortcuts.mod(LogicalKeyboardKey.arrowUp, () => moveRow(-1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowDown, () => moveRow(1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowLeft, () => FocusScope.of(context).previousFocus()),
        AppShortcuts.mod(LogicalKeyboardKey.arrowRight, () => FocusScope.of(context).nextFocus()),
        if (!widget.isEmbeddedTab)
          AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context, false)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Title Bar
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
                      if (!widget.isEmbeddedTab) ...[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.pop(context, false),
                          icon: const Icon(Icons.arrow_back_rounded, size: 19),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(_isEdit ? Icons.edit_document : Icons.post_add_rounded, size: 18, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEdit ? 'Update Challan #${widget.existing!.challanNo}' : 'Add New Challan',
                            style: TextStyle(fontSize: AppTheme.scaled(15.5, prefs, context), fontWeight: FontWeight.w800),
                          ),
                          Text(
                            _supplier.isEmpty
                                ? 'Select a supplier to load their linked products'
                                : 'Linked products for $_supplier: ${productSuggestions.length}',
                            style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_supplier.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => SupplierProductBatchScreen(lockedSupplier: _supplier)),
                          ),
                          icon: const Icon(Icons.playlist_add_rounded, size: 16),
                          label: const Text('Add Supplier Products'),
                        ),
                      if (!widget.isEmbeddedTab)
                        OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: ShortcutButtonLabel(text: AppStrings.btnCancel, action: ShortcutAction.back, prefs: prefs),
                        ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _save(state),
                        icon: Icon(_isEdit ? Icons.save_as_rounded : Icons.save_rounded, size: 16),
                        label: ShortcutButtonLabel(
                          text: _isEdit ? '${AppStrings.btnUpdate} Challan' : '${AppStrings.btnSave} Challan',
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
            // Challan Metadata Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  AppDateInputField(
                    label: 'Challan Date',
                    value: _date,
                    prefs: prefs,
                    autofocus: !_isEdit,
                    onChanged: (d) {
                      setState(() => _date = d);
                      state.rememberEntryContext(date: d);
                    },
                  ),
                  SizedBox(
                    width: 280,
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
                            if (!_isEdit) {
                              r.productCtrl.clear();
                              r.typeCtrl.clear();
                              r.typeLocked = false;
                              r.rateCtrl.clear();
                              r.rateLocked = false;
                            }
                            if (!CategorySpecs.usesMm(_category)) r.mmCtrl.clear();
                            if (!CategorySpecs.usesMtr(_category)) r.mtrCtrl.clear();
                          }
                        }
                      }),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Category (By Supplier)', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w600, color: AppTheme.textSecondary(context, prefs))),
                      const SizedBox(height: 5),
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
                              r.rateLocked = false;
                            }
                            if (!CategorySpecs.usesMm(_category)) r.mmCtrl.clear();
                            if (!CategorySpecs.usesMtr(_category)) r.mtrCtrl.clear();
                          }
                        }),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: 170,
                    child: AppTextField(
                      label: 'Challan No *',
                      controller: _challanCtrl,
                      prefs: prefs,
                      hintText: 'e.g. 1662',
                      onChanged: (_) {
                        setState(() {});
                        _checkChallanDuplicateAlert(state);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: AppTextField(
                      label: 'Paid Amount ($cur)',
                      controller: _paidCtrl,
                      prefs: prefs,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ),
            Builder(
              builder: (context) {
                final challanInput = _challanCtrl.text.trim();
                if (challanInput.isEmpty) return const SizedBox.shrink();
                final matches = state.findMatchingChallans(
                  challanInput,
                  supplierName: _supplier,
                  ignoreChallanNo: widget.existing?.challanNo,
                  ignoreSupplierName: widget.existing?.supplierName,
                );
                if (matches.exact.isEmpty && matches.similar.isEmpty) return const SizedBox.shrink();
                final isExact = matches.exact.isNotEmpty;
                final list = isExact ? matches.exact : matches.similar;
                final bannerColor = isExact ? AppTheme.dangerRed : Colors.amber.shade700;
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: bannerColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(prefs.borderRadius),
                    border: Border.all(color: bannerColor.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    children: [
                      Icon(isExact ? Icons.error_outline_rounded : Icons.warning_amber_rounded, size: 17, color: bannerColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isExact
                              ? 'Duplicate Challan! ${_formatChallanMatches(list, cur)} already exists — duplicate entry is blocked.'
                              : 'Similar Challan found: ${_formatChallanMatches(list, cur)}',
                          style: TextStyle(
                            fontSize: AppTheme.scaled(12, prefs, context),
                            fontWeight: FontWeight.w700,
                            color: bannerColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            ShortcutHintStrip(
              prefs: prefs,
              hints: [
                ('Tab / ↵ / Ctrl+→', 'Next Field'),
                ('Shift+Tab / Ctrl+←', 'Prev Field'),
                ('↑/↓ / Ctrl+↑/↓', 'Prev/Next Row'),
                ('↑/↓ (Product)', 'Pick Item'),
                (AppShortcuts.label(prefs, ShortcutAction.addRow), 'Add Row'),
                (AppShortcuts.label(prefs, ShortcutAction.save), 'Save Challan'),
                if (!widget.isEmbeddedTab) (AppShortcuts.label(prefs, ShortcutAction.back), 'Back'),
              ],
            ),
            const SizedBox(height: 10),
            // Items Card
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: Column(
                  children: [
                    // Items Card Toolbar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Text('Challan Items (${_rows.length})', style: TextStyle(fontSize: AppTheme.scaled(13.5, prefs, context), fontWeight: FontWeight.w800)),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: addRow,
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: ShortcutButtonLabel(text: 'Add Item Row', action: ShortcutAction.addRow, prefs: prefs),
                          ),
                        ],
                      ),
                    ),
                    // Table Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        border: Border.symmetric(horizontal: BorderSide(color: AppTheme.border(context, prefs))),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 28, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 36, child: Text('Product (Unit)', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (CategorySpecs.usesMm(_category))
                            const Expanded(flex: 9, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (CategorySpecs.usesMtr(_category))
                            const Expanded(flex: 9, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 10, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 14, child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 12, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                          const SizedBox(width: 40, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    // Rows
                    Expanded(
                      child: ListView.separated(
                        cacheExtent: 1000,
                        padding: const EdgeInsets.all(10),
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final r = _rows[idx];
                          final showMmCol = CategorySpecs.usesMm(_category);
                          final showMtrCol = CategorySpecs.usesMtr(_category);
                          return Container(
                            key: r.rowKey,
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceSubtle(context, prefs).withValues(alpha: 0.55),
                              border: Border.all(color: AppTheme.border(context, prefs)),
                              borderRadius: BorderRadius.circular(prefs.borderRadius),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
                                ),
                                Expanded(
                                  flex: 36,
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
                                          _rows.add(_ChallanItemDraft());
                                        }
                                      });
                                    },
                                    onRowMove: (d) => moveRowFrom(idx, d),
                                    onSubmitted: () {
                                      if (r.rateLocked && idx + 1 < _rows.length) {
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
                                  flex: 13,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: r.rateLocked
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
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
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
                                  flex: 11,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Text('$cur${r.amountFor(_category).toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                                  ),
                                ),
                                SizedBox(
                                  width: 40,
                                  child: Focus(
                                    skipTraversal: true,
                                    descendantsAreFocusable: false,
                                    child: IconButton(
                                      tooltip: 'Remove Row',
                                      icon: const Icon(Icons.delete_outline_rounded, size: 17, color: AppTheme.dangerRed),
                                      onPressed: _rows.length <= 1
                                          ? null
                                          : () => setState(() {
                                                r.dispose();
                                                _rows.removeAt(idx);
                                              }),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    // Live Summary Footer inside Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(prefs.borderRadius)),
                        border: Border(top: BorderSide(color: AppTheme.border(context, prefs))),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppStatChip(label: 'Items', value: '${_rows.length}', prefs: prefs),
                          AppStatChip(label: 'Total', value: '$cur${fmt.format(grandTotal)}', color: accent, prefs: prefs),
                          AppStatChip(label: 'Paid', value: '$cur${fmt.format(paidVal)}', color: AppTheme.successGreen, prefs: prefs),
                          AppStatChip(label: 'Due', value: '$cur${fmt.format(dueVal)}', color: AppTheme.dangerRed, prefs: prefs),
                          AppStatusBadge(status: liveStatus, prefs: prefs),
                        ],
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
        onChanged: onChanged,
        onRowMove: onRowMove,
        onSubmitted: onSubmitted,
      ),
    );
  }
}

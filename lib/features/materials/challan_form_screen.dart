import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';
import '../suppliers/supplier_product_batch_screen.dart';

class _ChallanItemDraft {
  String category;
  bool categoryOverridden = false;
  final productCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final rateCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  bool rateLocked = false;

  _ChallanItemDraft({required this.category});

  factory _ChallanItemDraft.fromEntry(MaterialEntry e) {
    final d = _ChallanItemDraft(category: e.category);
    d.productCtrl.text = e.productName;
    d.typeCtrl.text = e.itemType;
    d.mmCtrl.text = e.mm > 0 ? '${e.mm}' : '';
    d.mtrCtrl.text = e.mtr > 0 ? '${e.mtr}' : '';
    d.qtyCtrl.text = '${e.qty}';
    d.rateCtrl.text = e.rate.toStringAsFixed(2);
    d.notesCtrl.text = e.notes;
    d.rateLocked = e.rate > 0 && e.mtr > 0;
    return d;
  }

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
  double get rate => double.tryParse(rateCtrl.text.trim()) ?? 0.0;
  double get amount => qty * rate;

  void dispose() {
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
  String _defaultCategory = AppStrings.catSequence;
  late final TextEditingController _challanCtrl;
  late final TextEditingController _paidCtrl;
  final List<_ChallanItemDraft> _rows = [];
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    final ex = widget.existing;
    if (ex != null) {
      _date = ex.date;
      _supplier = ex.supplierName;
      _challanCtrl = TextEditingController(text: ex.challanNo);
      _paidCtrl = TextEditingController(text: ex.paidAmount.toStringAsFixed(2));
      for (final item in ex.items) {
        _rows.add(_ChallanItemDraft.fromEntry(item));
      }
      if (_rows.isEmpty) _rows.add(_ChallanItemDraft(category: AppStrings.catSequence));
    } else {
      _date = DateTime.now();
      _supplier = state.activeSuppliers.firstOrNull?.name ?? '';
      _defaultCategory = state.supplierPrimaryCategory(_supplier);
      _challanCtrl = TextEditingController();
      _paidCtrl = TextEditingController(text: '0');
      _rows.add(_ChallanItemDraft(category: _defaultCategory));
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
    final sp = state.supplierProducts
        .where((x) =>
            x.supplierName.toLowerCase() == _supplier.toLowerCase() &&
            x.productName.toLowerCase() == productName.toLowerCase())
        .firstOrNull;
    if (sp != null) {
      row.category = sp.category;
      row.mmCtrl.text = sp.mm > 0 ? '${sp.mm}' : '';
      row.mtrCtrl.text = sp.mtr > 0 ? '${sp.mtr}' : '';
      row.rateCtrl.text = sp.rate.toStringAsFixed(2);
      row.rateLocked = sp.mtr > 0;
      setState(() {});
    }
  }

  Future<void> _save(LedgerState state) async {
    final challanNo = _challanCtrl.text.trim();
    if (challanNo.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter Challan Number.');
      return;
    }
    final validRows = _rows.where((r) => r.productCtrl.text.trim().isNotEmpty && r.qty > 0).toList();
    if (validRows.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Add at least one Product with Qty > 0.');
      return;
    }

    final totalAll = validRows.fold<double>(0.0, (s, r) => s + r.amount);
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
        final amt = r.amount;
        final alloc = remainingPaid.clamp(0.0, amt);
        remainingPaid = (remainingPaid - alloc).clamp(0.0, double.infinity);
        entries.add(MaterialEntry(
          challanNo: challanNo,
          supplierName: _supplier.trim(),
          date: _date,
          category: r.category,
          productName: r.productCtrl.text.trim(),
          itemType: r.typeCtrl.text.trim(),
          mm: CategorySpecs.usesMm(r.category) ? (double.tryParse(r.mmCtrl.text.trim()) ?? 0.0) : 0.0,
          mtr: CategorySpecs.usesMtr(r.category) ? (double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0) : 0.0,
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
          ..add(_ChallanItemDraft(category: AppStrings.catSequence));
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
    final productSuggestions = state.supplierProducts
        .where((sp) => _supplier.isNotEmpty && sp.supplierName.toLowerCase() == _supplier.toLowerCase())
        .map((sp) => sp.productName)
        .toSet()
        .toList()
      ..sort();

    final grandTotal = _rows.fold<double>(0.0, (s, r) => s + r.amount);
    final paidVal = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, grandTotal);
    final dueVal = (grandTotal - paidVal).clamp(0.0, double.infinity);
    final liveStatus = MaterialEntry.deriveStatus(grandTotal, paidVal);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    return Scaffold(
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
                          child: const Text(AppStrings.btnCancel),
                        ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _save(state),
                        icon: Icon(_isEdit ? Icons.save_as_rounded : Icons.save_rounded, size: 16),
                        label: Text(_isEdit ? '${AppStrings.btnUpdate} Challan' : '${AppStrings.btnSave} Challan'),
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Challan Date', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w600, color: AppTheme.textSecondary(context, prefs))),
                      const SizedBox(height: 5),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2050),
                          );
                          if (p != null && mounted) setState(() => _date = p);
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(DateParseUtils.formatDmy(_date)),
                      ),
                    ],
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
                        if (_supplier.isNotEmpty) {
                          _defaultCategory = state.supplierPrimaryCategory(_supplier);
                          for (final r in _rows) {
                            if (!r.categoryOverridden && r.productCtrl.text.trim().isEmpty) {
                              r.category = _defaultCategory;
                              if (!CategorySpecs.usesMm(_defaultCategory)) r.mmCtrl.clear();
                              if (!CategorySpecs.usesMtr(_defaultCategory)) r.mtrCtrl.clear();
                            }
                          }
                        }
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: AppDropdown<String>(
                      label: 'Default Category',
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
                          _defaultCategory = v;
                          for (final r in _rows) {
                            if (r.productCtrl.text.trim().isEmpty) {
                              r.categoryOverridden = false;
                              r.category = v;
                              if (!CategorySpecs.usesMm(v)) r.mmCtrl.clear();
                              if (!CategorySpecs.usesMtr(v)) r.mtrCtrl.clear();
                            }
                          }
                        });
                      },
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: AppTextField(label: 'Challan No *', controller: _challanCtrl, prefs: prefs, hintText: 'e.g. 1662'),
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
            const SizedBox(height: 12),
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
                            onPressed: () => setState(() => _rows.add(_ChallanItemDraft(category: _defaultCategory))),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Add Item Row'),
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
                          const Expanded(flex: 12, child: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 24, child: Text('Product (Supplier Linked)', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 11, child: Text('Type / Color', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (_rows.any((r) => CategorySpecs.usesMm(r.category)))
                            const Expanded(flex: 7, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                          if (_rows.any((r) => CategorySpecs.usesMtr(r.category)))
                            const Expanded(flex: 7, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 8, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 12, child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                          const Expanded(flex: 10, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                          const SizedBox(width: 40, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    // Rows
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(10),
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final r = _rows[idx];
                          final showMmCol = _rows.any((x) => CategorySpecs.usesMm(x.category));
                          final showMtrCol = _rows.any((x) => CategorySpecs.usesMtr(x.category));
                          return Container(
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
                                  flex: 12,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: DropdownButtonFormField<String>(
                                      key: ValueKey('ch_cat_${idx}_${r.category}'),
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
                                        r.category = v ?? r.category;
                                        r.categoryOverridden = true;
                                        if (!CategorySpecs.usesMm(r.category)) r.mmCtrl.clear();
                                        if (!CategorySpecs.usesMtr(r.category)) r.mtrCtrl.clear();
                                      }),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 24,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Autocomplete<String>(
                                      optionsBuilder: (tv) {
                                        final q = tv.text.trim().toLowerCase();
                                        if (q.isEmpty) return productSuggestions;
                                        return productSuggestions.where((p) => p.toLowerCase().contains(q));
                                      },
                                      onSelected: (sel) {
                                        r.productCtrl.text = sel;
                                        _applyProductSuggestion(r, sel, state);
                                      },
                                      fieldViewBuilder: (ctx, ctrl, fn, onSubmit) {
                                        if (ctrl.text != r.productCtrl.text) ctrl.text = r.productCtrl.text;
                                        return TextField(
                                          controller: ctrl,
                                          focusNode: fn,
                                          onChanged: (v) => r.productCtrl.text = v,
                                          decoration: InputDecoration(
                                            hintText: productSuggestions.isEmpty ? 'No linked products' : 'Select or type product...',
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                Expanded(flex: 11, child: _cellField(r.typeCtrl, 'Type')),
                                if (showMmCol)
                                  Expanded(
                                    flex: 7,
                                    child: CategorySpecs.usesMm(r.category)
                                        ? _cellField(r.mmCtrl, 'mm', onChanged: (_) => setState(() {}))
                                        : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                                  ),
                                if (showMtrCol)
                                  Expanded(
                                    flex: 7,
                                    child: CategorySpecs.usesMtr(r.category)
                                        ? _cellField(r.mtrCtrl, 'mtr', onChanged: (_) => setState(() {}))
                                        : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                                  ),
                                Expanded(flex: 8, child: _cellField(r.qtyCtrl, 'Qty', onChanged: (_) => setState(() {}))),
                                Expanded(
                                  flex: 12,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _cellField(
                                          r.rateCtrl,
                                          'Rate',
                                          readOnly: r.rateLocked,
                                          onChanged: (_) => setState(() {}),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: r.rateLocked ? 'Rate Locked' : 'Lock Rate',
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                        icon: Icon(r.rateLocked ? Icons.lock_rounded : Icons.lock_open_rounded, size: 15, color: r.rateLocked ? accent : null),
                                        onPressed: () => setState(() => r.rateLocked = !r.rateLocked),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 10,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Text('$cur${r.amount.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                                  ),
                                ),
                                SizedBox(
                                  width: 40,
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
    );
  }

  Widget _cellField(TextEditingController ctrl, String hint, {bool readOnly = false, ValueChanged<String>? onChanged}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextField(
        controller: ctrl,
        readOnly: readOnly,
        onChanged: onChanged,
        decoration: InputDecoration(hintText: hint),
      ),
    );
  }
}

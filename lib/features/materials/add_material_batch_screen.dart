import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';

class _BatchMaterialRow {
  String category;
  final productCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final rateCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  bool rateLocked = true; // Locks 1-meter / fixed catalog rate so Qty/Mtr edits never overwrite it

  _BatchMaterialRow({required this.category});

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
  String _defaultCategory = AppStrings.catSequence;
  final _challanCtrl = TextEditingController();
  final _paidCtrl = TextEditingController(text: '0');
  final List<_BatchMaterialRow> _rows = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    _supplier = state.activeSuppliers.firstOrNull?.name ?? '';
    final cat = widget.initialCategory == AppStrings.catAll
        ? state.supplierPrimaryCategory(_supplier)
        : widget.initialCategory;
    _defaultCategory = cat;
    _rows.add(_BatchMaterialRow(category: cat));
    _rows.add(_BatchMaterialRow(category: cat));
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
      row.category = sp.category;
      row.mmCtrl.text = sp.mm > 0 ? '${sp.mm}' : '';
      row.mtrCtrl.text = sp.mtr > 0 ? '${sp.mtr}' : '';
      row.rateCtrl.text = sp.rate.toStringAsFixed(2);
      row.rateLocked = true;
      setState(() {});
      return;
    }
    final prod = state.products.where((p) => p.name.toLowerCase() == productName.toLowerCase()).firstOrNull;
    if (prod != null) {
      row.category = prod.category;
      row.mmCtrl.text = prod.defaultMm > 0 ? '${prod.defaultMm}' : '';
      row.mtrCtrl.text = prod.defaultMtr > 0 ? '${prod.defaultMtr}' : '';
      row.rateCtrl.text = prod.defaultRate.toStringAsFixed(2);
      row.rateLocked = true;
      setState(() {});
    }
  }

  Future<void> _saveAll(LedgerState state) async {
    final validRows = _rows.where((r) => r.productCtrl.text.trim().isNotEmpty && r.qty > 0).toList();
    if (validRows.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter at least one Product with Qty > 0.');
      return;
    }
    setState(() => _saving = true);
    try {
      final totalAll = validRows.fold<double>(0.0, (s, r) => s + r.amount);
      double remainingPaid = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, totalAll);
      for (final r in validRows) {
        final amt = r.amount;
        final alloc = remainingPaid.clamp(0.0, amt);
        remainingPaid = (remainingPaid - alloc).clamp(0.0, double.infinity);
        await state.saveMaterial(MaterialEntry(
          challanNo: _challanCtrl.text.trim(),
          supplierName: _supplier,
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
    final linkedSuggestions = state.supplierProducts
        .where((sp) => _supplier.isNotEmpty && sp.supplierName.toLowerCase() == _supplier.toLowerCase())
        .map((sp) => sp.productName)
        .toSet()
        .toList()
      ..sort();
    final productSuggestions = linkedSuggestions.isNotEmpty
        ? linkedSuggestions
        : (state.products.map((p) => p.name).toSet().toList()..sort());
    final grandTotal = _rows.fold<double>(0.0, (s, r) => s + r.amount);

    return Scaffold(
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
              label: Text('${AppStrings.btnSaveAll} (₹${grandTotal.toStringAsFixed(2)})'),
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
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2015), lastDate: DateTime(2050));
                    if (p != null && mounted) setState(() => _date = p);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(DateParseUtils.formatDmy(_date)),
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
                      if (_supplier.isNotEmpty) {
                        _defaultCategory = state.supplierPrimaryCategory(_supplier);
                        for (final r in _rows) {
                          if (r.productCtrl.text.trim().isEmpty) {
                            r.category = _defaultCategory;
                            if (!CategorySpecs.usesMm(_defaultCategory)) r.mmCtrl.clear();
                            if (!CategorySpecs.usesMtr(_defaultCategory)) r.mtrCtrl.clear();
                          }
                        }
                      }
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 155,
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
                            r.category = v;
                            if (!CategorySpecs.usesMm(v)) r.mmCtrl.clear();
                            if (!CategorySpecs.usesMtr(v)) r.mtrCtrl.clear();
                          }
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: AppTextField(label: AppStrings.colChallan, controller: _challanCtrl, prefs: prefs)),
                const SizedBox(width: 12),
                Expanded(child: AppTextField(label: 'Challan Paid (₹)', controller: _paidCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _rows.add(_BatchMaterialRow(category: _defaultCategory))),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add Row'),
                ),
              ],
            ),
          ),
          // Excel Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: AppTheme.surfaceSubtle(context, prefs),
            child: Row(
              children: [
                const Expanded(flex: 12, child: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 22, child: Text('Product (Auto-Suggest)', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 12, child: Text('Type / Color', style: TextStyle(fontWeight: FontWeight.bold))),
                if (_rows.any((r) => CategorySpecs.usesMm(r.category)))
                  const Expanded(flex: 8, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                if (_rows.any((r) => CategorySpecs.usesMtr(r.category)))
                  const Expanded(flex: 8, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 9, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 11, child: Text('1-Mtr / Rate (Lock)', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 10, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                const Expanded(flex: 8, child: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _rows.length,
              itemBuilder: (_, idx) {
                final r = _rows[idx];
                final showMmCol = _rows.any((x) => CategorySpecs.usesMm(x.category));
                final showMtrCol = _rows.any((x) => CategorySpecs.usesMtr(x.category));
                return Container(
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
                        flex: 12,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: DropdownButton<String>(
                            value: r.category,
                            isExpanded: true,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                              DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                              DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                            ],
                            onChanged: (v) => setState(() {
                              r.category = v ?? r.category;
                              if (!CategorySpecs.usesMm(r.category)) r.mmCtrl.clear();
                              if (!CategorySpecs.usesMtr(r.category)) r.mtrCtrl.clear();
                            }),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 22,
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
                                decoration: const InputDecoration(hintText: 'Product name...', isDense: true),
                              );
                            },
                          ),
                        ),
                      ),
                      Expanded(flex: 12, child: _cellField(r.typeCtrl, 'Type')),
                      if (showMmCol)
                        Expanded(
                          flex: 8,
                          child: CategorySpecs.usesMm(r.category)
                              ? _cellField(r.mmCtrl, 'mm', onChanged: (_) => setState(() {}))
                              : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                        ),
                      if (showMtrCol)
                        Expanded(
                          flex: 8,
                          child: CategorySpecs.usesMtr(r.category)
                              ? _cellField(r.mtrCtrl, 'mtr', onChanged: (_) => setState(() {}))
                              : Center(child: Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))),
                        ),
                      Expanded(flex: 9, child: _cellField(r.qtyCtrl, 'Qty', onChanged: (_) => setState(() {}))),
                      Expanded(
                        flex: 11,
                        child: Row(
                          children: [
                            Expanded(
                              child: _cellField(
                                r.rateCtrl,
                                'Rate',
                                readOnly: r.rateLocked && r.rateCtrl.text.isNotEmpty,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            IconButton(
                              tooltip: r.rateLocked ? 'Rate Locked (Click to Unlock)' : 'Rate Unlocked (Click to Lock)',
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
                          child: Text('₹${r.amount.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                        ),
                      ),
                      Expanded(
                        flex: 8,
                        child: IconButton(
                          icon: const Icon(Icons.delete_outline, color: AppTheme.dangerRed, size: 18),
                          onPressed: _rows.length > 1
                              ? () => setState(() {
                                    _rows.removeAt(idx).dispose();
                                  })
                              : null,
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
    );
  }

  Widget _cellField(TextEditingController ctrl, String hint, {bool readOnly = false, ValueChanged<String>? onChanged}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextField(
        controller: ctrl,
        readOnly: readOnly,
        onChanged: onChanged,
        decoration: InputDecoration(hintText: hint, isDense: true),
      ),
    );
  }
}

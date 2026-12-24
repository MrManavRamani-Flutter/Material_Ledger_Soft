import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';

class _ChallanItemDraft {
  String category;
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

/// Full-screen Add / Update Challan editor with multi-item table, auto-suggest rates,
/// live payment allocation, and confirmation prompt on updates.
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
      _challanCtrl = TextEditingController();
      _paidCtrl = TextEditingController(text: '0');
      _rows.add(_ChallanItemDraft(category: AppStrings.catSequence));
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
        message: 'Update Challan #$challanNo ($_supplier) with ${validRows.length} item(s) totaling ₹${totalAll.toStringAsFixed(2)}?',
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
          mm: double.tryParse(r.mmCtrl.text.trim()) ?? 0.0,
          mtr: double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0,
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
    // Strictly show only products linked to the selected supplier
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
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isEmbeddedTab,
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text(_isEdit ? 'Update Challan #${widget.existing!.challanNo}' : 'Add New Challan'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _save(state),
              icon: Icon(_isEdit ? Icons.save_as_rounded : Icons.save_rounded, size: 16),
              label: Text(_isEdit ? '${AppStrings.btnUpdate} Challan' : '${AppStrings.btnSave} Challan'),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          children: [
          // Challan Header Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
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
                    onChanged: (v) => setState(() => _supplier = v ?? ''),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: AppTextField(label: AppStrings.colChallan, controller: _challanCtrl, prefs: prefs, hintText: 'e.g. 1662')),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'Challan Paid ($cur)',
                    controller: _paidCtrl,
                    prefs: prefs,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _rows.add(_ChallanItemDraft(category: _rows.lastOrNull?.category ?? AppStrings.catSequence))),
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
              border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: const Row(
              children: [
                Expanded(flex: 12, child: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 22, child: Text('Product (Auto-Suggest)', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 12, child: Text('Type / Color', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 8, child: Text('MM', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 8, child: Text('Mtr', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 9, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 12, child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 10, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 7, child: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
          // Item Rows
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              itemCount: _rows.length,
              itemBuilder: (_, idx) {
                final r = _rows[idx];
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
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
                            dropdownColor: AppTheme.cardBg(context, prefs),
                            items: const [
                              DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                              DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                              DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                            ],
                            onChanged: (v) => setState(() => r.category = v ?? r.category),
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
                                decoration: const InputDecoration(hintText: 'Product name...'),
                              );
                            },
                          ),
                        ),
                      ),
                      Expanded(flex: 12, child: _cellField(r.typeCtrl, 'Type')),
                      Expanded(flex: 8, child: _cellField(r.mmCtrl, 'mm', onChanged: (_) => setState(() {}))),
                      Expanded(flex: 8, child: _cellField(r.mtrCtrl, 'mtr', onChanged: (_) => setState(() {}))),
                      Expanded(flex: 9, child: _cellField(r.qtyCtrl, 'Qty', onChanged: (_) => setState(() {}))),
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
                      Expanded(
                        flex: 7,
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
          // Live Footer Summary
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              border: Border(top: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: Row(
              children: [
                Wrap(
                  spacing: 10,
                  children: [
                    AppStatChip(label: 'Items', value: '${_rows.length}', prefs: prefs),
                    AppStatChip(label: 'Total', value: '$cur${fmt.format(grandTotal)}', color: accent, prefs: prefs),
                    AppStatChip(label: 'Paid', value: '$cur${fmt.format(paidVal)}', color: AppTheme.successGreen, prefs: prefs),
                    AppStatChip(label: 'Due', value: '$cur${fmt.format(dueVal)}', color: AppTheme.dangerRed, prefs: prefs),
                  ],
                ),
                const SizedBox(width: 12),
                AppStatusBadge(status: liveStatus, prefs: prefs),
                const Spacer(),
                if (!widget.isEmbeddedTab) ...[
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text(AppStrings.btnCancel),
                  ),
                  const SizedBox(width: 10),
                ],
                ElevatedButton.icon(
                  onPressed: _saving ? null : () => _save(state),
                  icon: Icon(_isEdit ? Icons.save_as_rounded : Icons.save_rounded, size: 16),
                  label: Text(_isEdit ? '${AppStrings.btnUpdate} Challan' : '${AppStrings.btnSave} Challan'),
                  style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                ),
              ],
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


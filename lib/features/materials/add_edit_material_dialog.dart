import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';

class AddEditMaterialDialog extends StatefulWidget {
  final MaterialEntry? existing;
  const AddEditMaterialDialog({super.key, this.existing});

  @override
  State<AddEditMaterialDialog> createState() => _AddEditMaterialDialogState();
}

class _AddEditMaterialDialogState extends State<AddEditMaterialDialog> {
  late DateTime _date;
  late String _category;
  late String _supplier;
  late final TextEditingController _challanCtrl;
  late final TextEditingController _productCtrl;
  late final TextEditingController _itemTypeCtrl;
  late final TextEditingController _mmCtrl;
  late final TextEditingController _mtrCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _paidCtrl;
  late final TextEditingController _notesCtrl;
  bool _rateLocked = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    _category = e?.category ?? AppStrings.catSequence;
    final sups = state.activeSuppliers.map((s) => s.name).toList();
    _supplier = e?.supplierName ?? (sups.firstOrNull ?? '');
    _challanCtrl = TextEditingController(text: e?.challanNo ?? '');
    _productCtrl = TextEditingController(text: e?.productName ?? '');
    _itemTypeCtrl = TextEditingController(text: e?.itemType ?? '');
    _mmCtrl = TextEditingController(text: e != null && e.mm > 0 ? '${e.mm}' : '');
    _mtrCtrl = TextEditingController(text: e != null && e.mtr > 0 ? '${e.mtr}' : '');
    _qtyCtrl = TextEditingController(text: e != null && e.qty > 0 ? '${e.qty}' : '');
    _rateCtrl = TextEditingController(text: e != null && e.rate > 0 ? '${e.rate}' : '');
    _rateLocked = e != null && e.rate > 0 && e.mtr > 0;
    _paidCtrl = TextEditingController(text: e != null && e.paidAmount > 0 ? '${e.paidAmount}' : '0');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _challanCtrl.dispose();
    _productCtrl.dispose();
    _itemTypeCtrl.dispose();
    _mmCtrl.dispose();
    _mtrCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _liveAmount =>
      (double.tryParse(_qtyCtrl.text.trim()) ?? 0.0) * (double.tryParse(_rateCtrl.text.trim()) ?? 0.0);

  Future<void> _save(LedgerState state) async {
    if (_productCtrl.text.trim().isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter Product Name.');
      return;
    }
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    if (qty <= 0 || rate < 0) {
      AppSnackBar.showWarning(context, message: 'Enter valid Quantity (> 0) and Rate.');
      return;
    }
    final amt = qty * rate;
    final paid = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, amt);

    final next = MaterialEntry(
      id: widget.existing?.id,
      challanNo: _challanCtrl.text.trim(),
      supplierName: _supplier.trim(),
      date: _date,
      category: _category,
      productName: _productCtrl.text.trim(),
      itemType: _itemTypeCtrl.text.trim(),
      mm: double.tryParse(_mmCtrl.text.trim()) ?? 0.0,
      mtr: double.tryParse(_mtrCtrl.text.trim()) ?? 0.0,
      qty: qty,
      rate: rate,
      amount: amt,
      usedQty: widget.existing?.usedQty ?? 0.0,
      paidAmount: paid,
      paymentStatus: MaterialEntry.deriveStatus(amt, paid),
      paymentDate: paid > 0 ? (widget.existing?.paymentDate ?? DateTime.now()) : null,
      notes: _notesCtrl.text.trim(),
    );

    if (widget.existing != null) {
      final ok = await AppConfirmDialog.show(
        context,
        title: 'Confirm Update?',
        message: 'Update "${_productCtrl.text.trim()}" (Qty: $qty, Amount: ₹${amt.toStringAsFixed(2)})?',
        confirmLabel: AppStrings.btnUpdate,
        icon: Icons.edit_rounded,
        prefs: state.prefs,
      );
      if (!ok || !mounted) return;
    }

    await state.saveMaterial(next);
    if (!mounted) return;
    Navigator.pop(context, true);
    AppSnackBar.showSuccess(context, message: widget.existing == null ? AppStrings.msgSaved : AppStrings.msgUpdated);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final suppliers = state.activeSuppliers.map((s) => s.name).toList();
    if (_supplier.isNotEmpty && !suppliers.contains(_supplier)) suppliers.insert(0, _supplier);

    return AlertDialog(
      title: Text(widget.existing == null ? AppStrings.btnAddMaterial : 'Edit Material'),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2050),
                        );
                        if (picked != null && mounted) setState(() => _date = picked);
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(DateParseUtils.formatDmy(_date)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppDropdown<String>(
                      label: AppStrings.colCategory,
                      value: _category,
                      prefs: prefs,
                      items: const [
                        DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                        DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                        DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                      ],
                      onChanged: (v) => setState(() => _category = v ?? _category),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AppDropdown<String>(
                      label: AppStrings.colSupplier,
                      value: _supplier,
                      prefs: prefs,
                      items: [
                        const DropdownMenuItem(value: '', child: Text('Direct / No Supplier')),
                        ...suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                      ],
                      onChanged: (v) => setState(() => _supplier = v ?? ''),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: AppTextField(label: AppStrings.colChallan, controller: _challanCtrl, prefs: prefs)),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: AppTextField(label: AppStrings.colProduct, controller: _productCtrl, prefs: prefs)),
                  const SizedBox(width: 10),
                  Expanded(child: AppTextField(label: 'Type / Color', controller: _itemTypeCtrl, prefs: prefs)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: AppTextField(label: 'MM', controller: _mmCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                  const SizedBox(width: 10),
                  Expanded(child: AppTextField(label: 'Meter', controller: _mtrCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                  const SizedBox(width: 10),
                  Expanded(child: AppTextField(label: AppStrings.colQty, controller: _qtyCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: AppStrings.colRate,
                            controller: _rateCtrl,
                            prefs: prefs,
                            readOnly: _rateLocked,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        IconButton(
                          tooltip: _rateLocked ? '1-Mtr / Fixed Rate Locked' : 'Lock Fixed Rate',
                          icon: Icon(_rateLocked ? Icons.lock_rounded : Icons.lock_open_rounded, size: 18, color: _rateLocked ? accent : null),
                          onPressed: () => setState(() => _rateLocked = !_rateLocked),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: AppTextField(label: 'Paid Amount (₹)', controller: _paidCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: AppTextField(label: AppStrings.colNotes, controller: _notesCtrl, prefs: prefs)),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                ),
                child: Text(
                  'Calculated Total Amount: ₹${_liveAmount.toStringAsFixed(2)}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: accent, fontSize: AppTheme.scaled(14, prefs)),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text(AppStrings.btnCancel)),
        ElevatedButton.icon(
          onPressed: () => _save(state),
          icon: const Icon(Icons.save_rounded, size: 16),
          label: Text(widget.existing == null ? AppStrings.btnSave : AppStrings.btnUpdate),
          style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_specs.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_password_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';

/// Full-screen Add / Edit Material entry page (no modal dialogs).
class MaterialFormScreen extends StatefulWidget {
  final MaterialEntry? existing;
  const MaterialFormScreen({super.key, this.existing});

  @override
  State<MaterialFormScreen> createState() => _MaterialFormScreenState();
}

class _MaterialFormScreenState extends State<MaterialFormScreen> {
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
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    final sups = state.activeSuppliers.map((s) => s.name).toList();
    _supplier = e?.supplierName ?? (sups.firstOrNull ?? '');
    _category = e?.category ?? (_supplier.isNotEmpty ? state.supplierPrimaryCategory(_supplier) : AppStrings.catSequence);
    _challanCtrl = TextEditingController(text: e?.challanNo ?? '');
    _productCtrl = TextEditingController(text: e?.productName ?? '');
    _itemTypeCtrl = TextEditingController(text: e?.itemType ?? '');
    _mmCtrl = TextEditingController(text: e != null && e.mm > 0 ? '${e.mm}' : '');
    _mtrCtrl = TextEditingController(text: e != null && e.mtr > 0 ? '${e.mtr}' : '');
    _qtyCtrl = TextEditingController(text: e != null && e.qty > 0 ? '${e.qty}' : '');
    _rateCtrl = TextEditingController(text: e != null && e.rate > 0 ? '${e.rate}' : '');
    _rateLocked = e != null && e.rate > 0;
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

  double get _liveAmount => CategorySpecs.calculateAmount(
        category: _category,
        mtr: double.tryParse(_mtrCtrl.text.trim()) ?? 0.0,
        qty: double.tryParse(_qtyCtrl.text.trim()) ?? 0.0,
        rate: double.tryParse(_rateCtrl.text.trim()) ?? 0.0,
      );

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
    final mtrVal = CategorySpecs.usesMtr(_category) ? (double.tryParse(_mtrCtrl.text.trim()) ?? 0.0) : 0.0;
    final amt = CategorySpecs.calculateAmount(category: _category, mtr: mtrVal, qty: qty, rate: rate);
    final paid = (double.tryParse(_paidCtrl.text.trim()) ?? 0.0).clamp(0.0, amt);

    if (widget.existing != null) {
      final ok = await AppConfirmDialog.show(
        context,
        title: 'Confirm Update?',
        message: 'Update "${_productCtrl.text.trim()}" (Qty: $qty, Amount: ${state.prefs.currencySymbol}${amt.toStringAsFixed(2)})?',
        confirmLabel: AppStrings.btnUpdate,
        icon: Icons.edit_rounded,
        prefs: state.prefs,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      final next = MaterialEntry(
        id: widget.existing?.id,
        challanNo: _challanCtrl.text.trim(),
        supplierName: _supplier.trim(),
        date: _date,
        category: _category,
        productName: _productCtrl.text.trim(),
        itemType: _itemTypeCtrl.text.trim(),
        mm: CategorySpecs.usesMm(_category) ? (double.tryParse(_mmCtrl.text.trim()) ?? 0.0) : 0.0,
        mtr: CategorySpecs.usesMtr(_category) ? (double.tryParse(_mtrCtrl.text.trim()) ?? 0.0) : 0.0,
        qty: qty,
        rate: rate,
        amount: amt,
        usedQty: widget.existing?.usedQty ?? 0.0,
        paidAmount: paid,
        paymentStatus: MaterialEntry.deriveStatus(amt, paid),
        paymentDate: paid > 0 ? (widget.existing?.paymentDate ?? DateTime.now()) : null,
        notes: _notesCtrl.text.trim(),
      );

      await state.saveMaterial(next);
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(context, message: widget.existing == null ? AppStrings.msgSaved : AppStrings.msgUpdated);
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
    final cur = prefs.currencySymbol;

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () {
          if (!_saving) _save(state);
        }),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context, false)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text(widget.existing == null ? 'Add Material Entry' : 'Edit Material #${widget.existing!.id ?? ""}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _save(state),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: ShortcutButtonLabel(
                text: widget.existing == null ? AppStrings.btnSave : AppStrings.btnUpdate,
                action: ShortcutAction.save,
                prefs: prefs,
                onAccent: true,
              ),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      OutlinedButton.icon(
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
                      SizedBox(
                        width: 180,
                        child: AppDropdown<String>(
                          label: AppStrings.colCategory,
                          value: _category,
                          prefs: prefs,
                          items: const [
                            DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                            DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                            DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                          ],
                          onChanged: (v) => setState(() {
                            _category = v ?? _category;
                            if (!CategorySpecs.usesMm(_category)) _mmCtrl.clear();
                            if (!CategorySpecs.usesMtr(_category)) _mtrCtrl.clear();
                          }),
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: AppDropdown<String>(
                          label: AppStrings.colSupplier,
                          value: _supplier,
                          prefs: prefs,
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Direct / No Supplier')),
                            ...suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                          ],
                          onChanged: (v) => setState(() {
                            _supplier = v ?? '';
                            if (widget.existing == null && _supplier.isNotEmpty && _productCtrl.text.trim().isEmpty) {
                              _category = state.supplierPrimaryCategory(_supplier);
                              if (!CategorySpecs.usesMm(_category)) _mmCtrl.clear();
                              if (!CategorySpecs.usesMtr(_category)) _mtrCtrl.clear();
                            }
                          }),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: AppTextField(label: AppStrings.colChallan, controller: _challanCtrl, prefs: prefs),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 340,
                        child: AppTextField(
                          label: AppStrings.colProduct,
                          controller: _productCtrl,
                          prefs: prefs,
                          inputFormatters: const [UpperCaseTextFormatter()],
                        ),
                      ),
                      SizedBox(width: 220, child: AppTextField(label: 'Type / Color', controller: _itemTypeCtrl, prefs: prefs)),
                      if (CategorySpecs.usesMm(_category))
                        SizedBox(width: 120, child: AppTextField(label: 'MM', controller: _mmCtrl, prefs: prefs, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                      if (CategorySpecs.usesMtr(_category))
                        SizedBox(
                          width: 120,
                          child: AppTextField(
                            label: 'Meter',
                            controller: _mtrCtrl,
                            prefs: prefs,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 150,
                        child: AppTextField(
                          label: AppStrings.colQty,
                          controller: _qtyCtrl,
                          prefs: prefs,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      SizedBox(
                        width: 200,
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
                              tooltip: _rateLocked ? 'Rate Locked (Password Required)' : 'Lock Fixed Rate',
                              icon: Icon(_rateLocked ? Icons.lock_rounded : Icons.lock_open_rounded, size: 18, color: _rateLocked ? accent : null),
                              onPressed: () async {
                                if (!_rateLocked) {
                                  setState(() => _rateLocked = true);
                                  return;
                                }
                                final ok = await AppPasswordDialog.verify(context, prefs: prefs);
                                if (ok && mounted) setState(() => _rateLocked = false);
                              },
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: AppTextField(
                          label: 'Paid Amount ($cur)',
                          controller: _paidCtrl,
                          prefs: prefs,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      SizedBox(
                        width: 300,
                        child: AppTextField(label: AppStrings.colNotes, controller: _notesCtrl, prefs: prefs),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(prefs.borderRadius),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          'Calculated Total Amount: $cur${_liveAmount.toStringAsFixed(2)}',
                          style: TextStyle(fontWeight: FontWeight.bold, color: accent, fontSize: AppTheme.scaled(14, prefs, context)),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: ShortcutButtonLabel(text: AppStrings.btnCancel, action: ShortcutAction.back, prefs: prefs),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: _saving ? null : () => _save(state),
                              icon: const Icon(Icons.save_rounded, size: 16),
                              label: ShortcutButtonLabel(
                                text: widget.existing == null ? AppStrings.btnSave : AppStrings.btnUpdate,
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
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}


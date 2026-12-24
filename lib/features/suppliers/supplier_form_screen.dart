import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/supplier_model.dart';
import '../../providers/material_state.dart';

class _SupplierDraftRow {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final gstCtrl = TextEditingController();
  final notesCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    cityCtrl.dispose();
    gstCtrl.dispose();
    notesCtrl.dispose();
  }
}

/// Full-screen Batch Add Suppliers (multiple at once) or Edit Single Supplier.
class SupplierFormScreen extends StatefulWidget {
  final SupplierModel? existing;
  const SupplierFormScreen({super.key, this.existing});

  @override
  State<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends State<SupplierFormScreen> {
  // Single edit controllers
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _notesCtrl;

  // Batch add rows
  final List<_SupplierDraftRow> _rows = [_SupplierDraftRow(), _SupplierDraftRow(), _SupplierDraftRow()];
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _cityCtrl = TextEditingController(text: e?.city ?? '');
    _gstCtrl = TextEditingController(text: e?.gstNo ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    _gstCtrl.dispose();
    _notesCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _saveEdit(LedgerState state) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter Supplier Name.');
      return;
    }
    final dup = state.suppliers.any((s) => s.id != widget.existing?.id && s.name.toLowerCase() == name.toLowerCase());
    if (dup) {
      AppSnackBar.showError(context, message: 'Supplier "$name" already exists.');
      return;
    }
    final ok = await AppConfirmDialog.show(
      context,
      title: 'Confirm Supplier Update?',
      message: 'Update supplier "$name"?',
      confirmLabel: AppStrings.btnUpdate,
      icon: Icons.edit_rounded,
      prefs: state.prefs,
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    try {
      await state.saveSupplier(SupplierModel(
        id: widget.existing!.id,
        name: name,
        phone: _phoneCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        gstNo: _gstCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      ));
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(context, message: 'Supplier updated.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveBatch(LedgerState state) async {
    final valid = _rows.where((r) => r.nameCtrl.text.trim().isNotEmpty).toList();
    if (valid.isEmpty) {
      AppSnackBar.showWarning(context, message: 'Enter at least one Supplier Name.');
      return;
    }
    final existingNames = state.suppliers.map((s) => s.name.toLowerCase()).toSet();
    final seenBatch = <String>{};
    for (final r in valid) {
      final n = r.nameCtrl.text.trim().toLowerCase();
      if (existingNames.contains(n) || seenBatch.contains(n)) {
        AppSnackBar.showError(context, message: 'Duplicate supplier "${r.nameCtrl.text.trim()}".');
        return;
      }
      seenBatch.add(n);
    }

    setState(() => _saving = true);
    try {
      for (final r in valid) {
        await state.saveSupplier(SupplierModel(
          name: r.nameCtrl.text.trim(),
          phone: r.phoneCtrl.text.trim(),
          city: r.cityCtrl.text.trim(),
          gstNo: r.gstCtrl.text.trim(),
          notes: r.notesCtrl.text.trim(),
        ));
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(context, message: 'Added ${valid.length} supplier(s).');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text(_isEdit ? 'Edit Supplier • ${widget.existing!.name}' : 'Add Suppliers (Multi-Row Batch)'),
        actions: [
          if (!_isEdit)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _rows.add(_SupplierDraftRow())),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add Row'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _isEdit ? _saveEdit(state) : _saveBatch(state),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: Text(_isEdit ? AppStrings.btnUpdate : AppStrings.btnSaveAll),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        child: _isEdit ? _buildEditForm(context, prefs, accent, state) : _buildBatchForm(context, prefs, accent),
      ),
    );
  }

  Widget _buildEditForm(BuildContext context, dynamic prefs, Color accent, LedgerState state) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            borderRadius: BorderRadius.circular(prefs.borderRadius),
            border: Border.all(color: AppTheme.border(context, prefs)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(width: 340, child: AppTextField(label: 'Supplier / Party Name *', controller: _nameCtrl, prefs: prefs)),
                  SizedBox(width: 220, child: AppTextField(label: 'Phone', controller: _phoneCtrl, prefs: prefs)),
                  SizedBox(width: 220, child: AppTextField(label: 'City', controller: _cityCtrl, prefs: prefs)),
                  SizedBox(width: 240, child: AppTextField(label: 'GSTIN', controller: _gstCtrl, prefs: prefs)),
                  SizedBox(width: 540, child: AppTextField(label: 'Notes', controller: _notesCtrl, prefs: prefs)),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text(AppStrings.btnCancel)),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : () => _saveEdit(state),
                    icon: const Icon(Icons.save_rounded, size: 16),
                    label: const Text(AppStrings.btnUpdate),
                    style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBatchForm(BuildContext context, dynamic prefs, Color accent) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceSubtle(context, prefs),
              borderRadius: BorderRadius.vertical(top: Radius.circular(prefs.borderRadius)),
              border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: const Row(
              children: [
                SizedBox(width: 34, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 24, child: Text('Supplier / Party Name *', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 16, child: Text('Phone', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 15, child: Text('City', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 17, child: Text('GSTIN', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 22, child: Text('Notes', style: TextStyle(fontWeight: FontWeight.bold))),
                SizedBox(width: 44, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: _rows.length,
              itemBuilder: (_, idx) {
                final r = _rows[idx];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(width: 34, child: Text('${idx + 1}', style: TextStyle(color: AppTheme.textSecondary(context, prefs), fontWeight: FontWeight.bold))),
                      Expanded(flex: 24, child: _cell(r.nameCtrl, 'e.g. Khushi Fashion')),
                      Expanded(flex: 16, child: _cell(r.phoneCtrl, 'Phone')),
                      Expanded(flex: 15, child: _cell(r.cityCtrl, 'City')),
                      Expanded(flex: 17, child: _cell(r.gstCtrl, 'GSTIN')),
                      Expanded(flex: 22, child: _cell(r.notesCtrl, 'Notes')),
                      SizedBox(
                        width: 44,
                        child: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 17, color: AppTheme.dangerRed),
                          onPressed: _rows.length <= 1 ? null : () => setState(() => _rows.removeAt(idx).dispose()),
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

  Widget _cell(TextEditingController ctrl, String hint) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: TextField(controller: ctrl, decoration: InputDecoration(hintText: hint)),
      );
}

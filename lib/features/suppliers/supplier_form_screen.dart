import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/supplier_model.dart';
import '../../providers/material_state.dart';

/// Dedicated full-screen Add/Edit Supplier entry page.
class SupplierFormScreen extends StatefulWidget {
  final SupplierModel? existing;
  const SupplierFormScreen({super.key, this.existing});

  @override
  State<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends State<SupplierFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _notesCtrl;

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
    super.dispose();
  }

  Future<void> _save(LedgerState state) async {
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
    await state.saveSupplier(SupplierModel(
      id: widget.existing?.id,
      name: name,
      phone: _phoneCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      gstNo: _gstCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    ));
    if (!mounted) return;
    Navigator.pop(context, true);
    AppSnackBar.showSuccess(context, message: 'Supplier saved.');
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
        title: Text(widget.existing == null ? AppStrings.btnAddSupplier : 'Edit Supplier'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: () => _save(state),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: const Text(AppStrings.btnSave),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            borderRadius: BorderRadius.circular(prefs.borderRadius),
            border: Border.all(color: AppTheme.border(context, prefs)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(flex: 2, child: AppTextField(label: 'Supplier / Party Name *', controller: _nameCtrl, prefs: prefs)),
                  const SizedBox(width: 14),
                  Expanded(child: AppTextField(label: 'Phone', controller: _phoneCtrl, prefs: prefs)),
                  const SizedBox(width: 14),
                  Expanded(child: AppTextField(label: 'City', controller: _cityCtrl, prefs: prefs)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: AppTextField(label: 'GSTIN', controller: _gstCtrl, prefs: prefs)),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: AppTextField(label: 'Notes', controller: _notesCtrl, prefs: prefs)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


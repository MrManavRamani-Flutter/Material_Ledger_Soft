import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../models/material_product.dart';
import '../../models/supplier_product.dart';
import '../../providers/material_state.dart';

class _SpRow {
  String category = AppStrings.catSequence;
  final nameCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final unitCtrl = TextEditingController(text: 'firka');
  final mmCtrl = TextEditingController();
  final mtrCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    rateCtrl.dispose();
    unitCtrl.dispose();
    mmCtrl.dispose();
    mtrCtrl.dispose();
  }
}

/// Multi-Item Supplier Product entry screen (always linked to a Supplier).
class SupplierProductBatchScreen extends StatefulWidget {
  final String? lockedSupplier;
  const SupplierProductBatchScreen({super.key, this.lockedSupplier});

  @override
  State<SupplierProductBatchScreen> createState() => _SupplierProductBatchScreenState();
}

class _SupplierProductBatchScreenState extends State<SupplierProductBatchScreen> {
  String _supplier = '';
  final List<_SpRow> _rows = [_SpRow(), _SpRow(), _SpRow()];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LedgerState>();
    _supplier = widget.lockedSupplier ?? state.activeSuppliers.firstOrNull?.name ?? '';
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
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
    setState(() => _saving = true);
    try {
      for (final r in valid) {
        final rate = double.tryParse(r.rateCtrl.text.trim()) ?? 0.0;
        final mm = double.tryParse(r.mmCtrl.text.trim()) ?? 0.0;
        final mtr = double.tryParse(r.mtrCtrl.text.trim()) ?? 0.0;
        final unit = r.unitCtrl.text.trim().isEmpty ? 'pcs' : r.unitCtrl.text.trim();
        final prodId = await state.saveProduct(MaterialProduct(
          name: r.nameCtrl.text.trim(),
          category: r.category,
          defaultRate: rate,
          unit: unit,
          defaultMm: mm,
          defaultMtr: mtr,
        ));
        await state.saveSupplierProduct(SupplierProductModel(
          supplierName: _supplier,
          productId: prodId,
          productName: r.nameCtrl.text.trim(),
          category: r.category,
          rate: rate,
          unit: unit,
          mm: mm,
          mtr: mtr,
        ));
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      AppSnackBar.showSuccess(context, message: 'Added ${valid.length} product(s) for $_supplier.');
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

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context, prefs),
        title: Text(widget.lockedSupplier != null
            ? 'Add Products • ${widget.lockedSupplier}'
            : 'Add Products for Supplier'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _saveAll(state),
              icon: const Icon(Icons.save_rounded, size: 16),
              label: const Text(AppStrings.btnSaveAll),
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 320,
                    child: widget.lockedSupplier != null
                        ? Text('Supplier: ${widget.lockedSupplier}', style: TextStyle(fontSize: AppTheme.scaled(14, prefs), fontWeight: FontWeight.w800, color: accent))
                        : AppDropdown<String>(
                            label: AppStrings.colSupplier,
                            value: suppliers.contains(_supplier) ? _supplier : (suppliers.firstOrNull ?? ''),
                            prefs: prefs,
                            items: suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                            onChanged: (v) => setState(() => _supplier = v ?? _supplier),
                          ),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _rows.add(_SpRow())),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Row'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context, prefs),
                  borderRadius: BorderRadius.circular(prefs.borderRadius),
                  border: Border.all(color: AppTheme.border(context, prefs)),
                ),
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _rows.length,
                  itemBuilder: (_, idx) {
                    final r = _rows[idx];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSubtle(context, prefs),
                        border: Border.all(color: AppTheme.border(context, prefs)),
                        borderRadius: BorderRadius.circular(prefs.borderRadius),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 14,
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
                          Expanded(flex: 28, child: _tf(r.nameCtrl, 'Product Name *')),
                          Expanded(flex: 12, child: _tf(r.rateCtrl, 'Fixed Rate (₹)')),
                          Expanded(flex: 12, child: _tf(r.unitCtrl, 'Unit')),
                          Expanded(flex: 10, child: _tf(r.mmCtrl, 'MM')),
                          Expanded(flex: 10, child: _tf(r.mtrCtrl, 'Mtr')),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppTheme.dangerRed, size: 18),
                            onPressed: _rows.length > 1 ? () => setState(() => _rows.removeAt(idx).dispose()) : null,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tf(TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: TextField(controller: c, decoration: InputDecoration(hintText: hint)),
      );
}

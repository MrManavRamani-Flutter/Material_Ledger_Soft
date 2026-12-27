import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_text_field.dart';
import '../../models/supplier_model.dart';
import '../../providers/material_state.dart';
import 'supplier_product_batch_screen.dart';
import 'supplier_products_screen.dart';

class _SupplierDraftRow {
  final rowKey = GlobalKey();
  String category = AppStrings.catSequence;
  final nameCtrl = TextEditingController();
  final nameFocus = FocusNode();
  final phoneCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final gstCtrl = TextEditingController();
  final notesCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    nameFocus.dispose();
    phoneCtrl.dispose();
    cityCtrl.dispose();
    gstCtrl.dispose();
    notesCtrl.dispose();
  }
}

/// Full-screen Batch Add Suppliers or Edit Single Supplier with linked products overview.
class SupplierFormScreen extends StatefulWidget {
  final SupplierModel? existing;
  const SupplierFormScreen({super.key, this.existing});

  @override
  State<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends State<SupplierFormScreen> {
  String _defaultCategory = AppStrings.catSequence;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _notesCtrl;

  final List<_SupplierDraftRow> _rows = [_SupplierDraftRow(), _SupplierDraftRow(), _SupplierDraftRow()];
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _defaultCategory = e?.defaultCategory.isNotEmpty == true
        ? e!.defaultCategory
        : (e != null ? context.read<LedgerState>().supplierPrimaryCategory(e.name) : AppStrings.catSequence);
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
        defaultCategory: _defaultCategory,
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
          defaultCategory: r.category,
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

  void _moveRowFrom(int idx, int delta) {
    if (_rows.isEmpty) return;
    final nextIdx = (idx + delta).clamp(0, _rows.length - 1);
    final target = _rows[nextIdx];
    target.nameFocus.requestFocus();
    AppShortcuts.scrollRowIntoView(target.rowKey, delta: delta);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    void addRow() {
      final row = _SupplierDraftRow();
      setState(() => _rows.add(row));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) row.nameFocus.requestFocus();
      });
      AppShortcuts.scrollRowIntoView(row.rowKey, delta: 1);
    }

    void moveRow(int delta) {
      if (_rows.isEmpty) return;
      final curIdx = _rows.indexWhere((r) => r.nameFocus.hasFocus);
      _moveRowFrom(curIdx < 0 ? 0 : curIdx, delta);
    }

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () {
          if (!_saving) {
            if (_isEdit) {
              _saveEdit(state);
            } else {
              _saveBatch(state);
            }
          }
        }),
        if (!_isEdit) AppShortcuts.action(prefs, ShortcutAction.newItem, addRow),
        if (!_isEdit) AppShortcuts.action(prefs, ShortcutAction.addRow, addRow),
        if (!_isEdit) AppShortcuts.mod(LogicalKeyboardKey.arrowUp, () => moveRow(-1)),
        if (!_isEdit) AppShortcuts.mod(LogicalKeyboardKey.arrowDown, () => moveRow(1)),
        AppShortcuts.mod(LogicalKeyboardKey.arrowLeft, () => FocusScope.of(context).previousFocus()),
        AppShortcuts.mod(LogicalKeyboardKey.arrowRight, () => FocusScope.of(context).nextFocus()),
        AppShortcuts.action(prefs, ShortcutAction.back, () => Navigator.maybePop(context, false)),
      ]),
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context, prefs),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clean Single Header Bar (no duplicate AppBar buttons)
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
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.pop(context, false),
                        icon: const Icon(Icons.arrow_back_rounded, size: 19),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.storefront_rounded, size: 18, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEdit ? 'Edit Supplier • ${widget.existing!.name}' : 'Add Suppliers (Multi-Row Batch)',
                            style: TextStyle(fontSize: AppTheme.scaled(15.5, prefs, context), fontWeight: FontWeight.w800),
                          ),
                          Text(
                            _isEdit ? 'Update supplier contact, GSTIN, and notes' : 'Add one or more suppliers together',
                            style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!_isEdit)
                        OutlinedButton.icon(
                          onPressed: addRow,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: ShortcutButtonLabel(text: 'Add Row', action: ShortcutAction.addRow, prefs: prefs),
                        ),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: ShortcutButtonLabel(text: AppStrings.btnCancel, action: ShortcutAction.back, prefs: prefs),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _isEdit ? _saveEdit(state) : _saveBatch(state),
                        icon: const Icon(Icons.save_rounded, size: 16),
                        label: ShortcutButtonLabel(
                          text: _isEdit ? AppStrings.btnUpdate : AppStrings.btnSaveAll,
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
            const SizedBox(height: 8),
            ShortcutHintStrip(
              prefs: prefs,
              hints: [
                ('Tab / ↵ / Ctrl+→', 'Next Field'),
                ('Shift+Tab / Ctrl+←', 'Prev Field'),
                if (!_isEdit) ('↑/↓ / Ctrl+↑/↓', 'Prev/Next Row'),
                if (!_isEdit) (AppShortcuts.label(prefs, ShortcutAction.addRow), 'Add Row'),
                (AppShortcuts.label(prefs, ShortcutAction.save), _isEdit ? 'Update' : 'Save All'),
                (AppShortcuts.label(prefs, ShortcutAction.back), 'Back'),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _isEdit ? _buildEditBody(context, prefs, accent, state) : _buildBatchBody(context, prefs, accent),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildEditBody(BuildContext context, dynamic prefs, Color accent, LedgerState state) {
    final linked = state.supplierProducts
        .where((sp) => sp.supplierName.trim().toLowerCase() == widget.existing!.name.trim().toLowerCase())
        .toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              border: Border.all(color: AppTheme.border(context, prefs)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Supplier Information', style: TextStyle(fontSize: AppTheme.scaled(13.5, prefs, context), fontWeight: FontWeight.w800, color: accent)),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (ctx, c) {
                    final twoCol = c.maxWidth >= 640;
                    final fieldW = twoCol ? (c.maxWidth - 14) / 2 : c.maxWidth;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        SizedBox(
                          width: fieldW,
                          child: AppTextField(
                            label: 'Supplier / Party Name *',
                            controller: _nameCtrl,
                            prefs: prefs,
                            inputFormatters: const [UpperCaseTextFormatter()],
                          ),
                        ),
                        SizedBox(
                          width: fieldW,
                          child: AppDropdown<String>(
                            label: 'Default Material Category',
                            value: _defaultCategory,
                            prefs: prefs,
                            items: const [
                              DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                              DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                              DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                            ],
                            onChanged: (v) => setState(() => _defaultCategory = v ?? _defaultCategory),
                          ),
                        ),
                        SizedBox(width: fieldW, child: AppTextField(label: 'Phone', controller: _phoneCtrl, prefs: prefs)),
                        SizedBox(width: fieldW, child: AppTextField(label: 'City', controller: _cityCtrl, prefs: prefs)),
                        SizedBox(width: fieldW, child: AppTextField(label: 'GSTIN', controller: _gstCtrl, prefs: prefs)),
                        SizedBox(width: c.maxWidth, child: AppTextField(label: 'Notes', controller: _notesCtrl, prefs: prefs)),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              border: Border.all(color: AppTheme.border(context, prefs)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Text('Linked Products', style: TextStyle(fontSize: AppTheme.scaled(13.5, prefs, context), fontWeight: FontWeight.w800)),
                    const SizedBox(width: 10),
                    AppStatChip(label: 'Count', value: '${linked.length}', color: accent, prefs: prefs),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SupplierProductsScreen(supplier: widget.existing!)),
                      ),
                      icon: const Icon(Icons.list_alt_rounded, size: 16),
                      label: const Text('Manage Supplier Products'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SupplierProductBatchScreen(lockedSupplier: widget.existing!.name)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add Products'),
                      style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBatchBody(BuildContext context, dynamic prefs, Color accent) {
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
                Expanded(flex: 22, child: Text('Supplier / Party Name *', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 14, child: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 15, child: Text('Phone', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 14, child: Text('City', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 16, child: Text('GSTIN', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(flex: 19, child: Text('Notes', style: TextStyle(fontWeight: FontWeight.bold))),
                SizedBox(width: 44, child: Text('Del', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              cacheExtent: 1000,
              padding: const EdgeInsets.all(10),
              itemCount: _rows.length,
              itemBuilder: (_, idx) {
                final r = _rows[idx];
                return Container(
                  key: r.rowKey,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSubtle(context, prefs).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(prefs.borderRadius),
                    border: Border.all(color: AppTheme.border(context, prefs)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(width: 34, child: Text('${idx + 1}', style: TextStyle(color: AppTheme.textSecondary(context, prefs), fontWeight: FontWeight.bold))),
                      Expanded(flex: 22, child: _cell(r.nameCtrl, 'e.g. KHUSHI FASHION', focusNode: r.nameFocus, upperCase: true, onRowMove: (d) => _moveRowFrom(idx, d))),
                      Expanded(
                        flex: 14,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: r.category,
                                isExpanded: true,
                                isDense: true,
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
                        ),
                      ),
                      Expanded(flex: 15, child: _cell(r.phoneCtrl, 'Phone', onRowMove: (d) => _moveRowFrom(idx, d))),
                      Expanded(flex: 14, child: _cell(r.cityCtrl, 'City', onRowMove: (d) => _moveRowFrom(idx, d))),
                      Expanded(flex: 16, child: _cell(r.gstCtrl, 'GSTIN', onRowMove: (d) => _moveRowFrom(idx, d))),
                      Expanded(flex: 19, child: _cell(r.notesCtrl, 'Notes', onRowMove: (d) => _moveRowFrom(idx, d))),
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

  Widget _cell(TextEditingController ctrl, String hint, {FocusNode? focusNode, bool upperCase = false, ValueChanged<int>? onRowMove}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: AppCellTextField(
          controller: ctrl,
          hintText: hint,
          focusNode: focusNode,
          textCapitalization: upperCase ? TextCapitalization.characters : TextCapitalization.none,
          inputFormatters: upperCase ? const [UpperCaseTextFormatter()] : null,
          onRowMove: onRowMove,
        ),
      );
}

import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_pagination_bar.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_stat_chip.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';
import 'add_material_batch_screen.dart';
import 'challan_details_screen.dart';
import 'material_form_screen.dart';

/// Zero-horizontal-scroll Excel Material Sheet with 2nd-line category tabs,
/// inline cascading filters, and visual grouping for same Date+Challan+Supplier+Category.
class MaterialsSheetScreen extends StatefulWidget {
  final String? lockedCategory;
  const MaterialsSheetScreen({super.key, this.lockedCategory});

  @override
  State<MaterialsSheetScreen> createState() => _MaterialsSheetScreenState();
}

class _MaterialsSheetScreenState extends State<MaterialsSheetScreen> {
  String _category = AppStrings.catAll;
  String _supplierFilter = 'All Suppliers';
  String _productFilter = 'All Materials';
  String _statusFilter = 'All Status';
  DateTimeRange? _dateRange;
  final _searchCtrl = TextEditingController();
  FocusNode? _searchFocus;
  bool _showFilters = false;
  int _page = 1;
  int _rowsPerPage = 25;

  String get _effectiveCategory => widget.lockedCategory ?? _category;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    int c = 0;
    if (_supplierFilter != 'All Suppliers') c++;
    if (_productFilter != 'All Materials') c++;
    if (_statusFilter != 'All Status') c++;
    if (_dateRange != null) c++;
    return c;
  }

  List<String> _suppliersForCategory(LedgerState state) {
    final cat = _effectiveCategory;
    if (cat == AppStrings.catAll) {
      return state.suppliers.map((s) => s.name).toList()..sort();
    }
    final set = <String>{
      ...state.items.where((i) => i.category == cat && i.supplierName.isNotEmpty).map((i) => i.supplierName),
      ...state.supplierProducts.where((sp) => sp.category == cat && sp.supplierName.isNotEmpty).map((sp) => sp.supplierName),
    };
    return set.toList()..sort();
  }

  List<String> _productsForFilter(LedgerState state) {
    final cat = _effectiveCategory;
    final sup = _supplierFilter;
    final set = <String>{
      ...state.items
          .where((i) =>
              (cat == AppStrings.catAll || i.category == cat) &&
              (sup == 'All Suppliers' || i.supplierName == sup))
          .map((i) => i.productName),
      ...state.supplierProducts
          .where((sp) =>
              (cat == AppStrings.catAll || sp.category == cat) &&
              (sup == 'All Suppliers' || sp.supplierName == sup))
          .map((sp) => sp.productName),
    };
    return set.where((p) => p.isNotEmpty).toList()..sort();
  }

  List<MaterialEntry> _filtered(LedgerState state) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final cat = _effectiveCategory;
    final list = state.items.where((i) {
      if (cat != AppStrings.catAll && i.category != cat) return false;
      if (_supplierFilter != 'All Suppliers' && i.supplierName != _supplierFilter) return false;
      if (_productFilter != 'All Materials' && i.productName != _productFilter) return false;
      if (_statusFilter != 'All Status' && i.paymentStatus != _statusFilter) return false;
      if (_dateRange != null) {
        final d = DateParseUtils.dateOnly(i.date);
        if (d.isBefore(DateParseUtils.dateOnly(_dateRange!.start)) ||
            d.isAfter(DateParseUtils.dateOnly(_dateRange!.end))) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        return i.challanNo.toLowerCase().contains(q) ||
            i.supplierName.toLowerCase().contains(q) ||
            i.productName.toLowerCase().contains(q) ||
            i.itemType.toLowerCase().contains(q) ||
            i.notes.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    // Keep same Date + Challan + Supplier + Category entries adjacent for clean grouping
    list.sort((a, b) {
      final dc = DateParseUtils.dateOnly(b.date).compareTo(DateParseUtils.dateOnly(a.date));
      if (dc != 0) return dc;
      final cc = a.challanNo.trim().toLowerCase().compareTo(b.challanNo.trim().toLowerCase());
      if (cc != 0) return cc;
      final sc = a.supplierName.trim().toLowerCase().compareTo(b.supplierName.trim().toLowerCase());
      if (sc != 0) return sc;
      final catC = a.category.trim().toLowerCase().compareTo(b.category.trim().toLowerCase());
      if (catC != 0) return catC;
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return list;
  }

  static bool _isSameChallanGroup(MaterialEntry prev, MaterialEntry curr) {
    final ch = curr.challanNo.trim().toLowerCase();
    if (ch.isEmpty) return false;
    return DateParseUtils.dateOnly(prev.date) == DateParseUtils.dateOnly(curr.date) &&
        prev.challanNo.trim().toLowerCase() == ch &&
        prev.supplierName.trim().toLowerCase() == curr.supplierName.trim().toLowerCase() &&
        prev.category.trim().toLowerCase() == curr.category.trim().toLowerCase();
  }

  Future<void> _exportExcel(List<MaterialEntry> rows) async {
    final book = xl.Excel.createExcel();
    book.rename('Sheet1', 'Materials');
    final sheet = book['Materials'];
    sheet.appendRow([
      xl.TextCellValue(AppStrings.colId),
      xl.TextCellValue(AppStrings.colDate),
      xl.TextCellValue(AppStrings.colChallan),
      xl.TextCellValue(AppStrings.colSupplier),
      xl.TextCellValue(AppStrings.colCategory),
      xl.TextCellValue(AppStrings.colProduct),
      xl.TextCellValue('Type / Unit'),
      xl.TextCellValue(AppStrings.colQty),
      xl.TextCellValue(AppStrings.colRate),
      xl.TextCellValue(AppStrings.colAmount),
      xl.TextCellValue(AppStrings.colPaid),
      xl.TextCellValue(AppStrings.colDue),
      xl.TextCellValue(AppStrings.colStatus),
    ]);
    for (int i = 0; i < rows.length; i++) {
      final m = rows[i];
      final grouped = i > 0 && _isSameChallanGroup(rows[i - 1], m);
      sheet.appendRow([
        xl.IntCellValue(m.id ?? 0),
        xl.TextCellValue(grouped ? '' : DateParseUtils.formatDmy(m.date)),
        xl.TextCellValue(grouped ? '' : m.challanNo),
        xl.TextCellValue(grouped ? '' : m.supplierName),
        xl.TextCellValue(grouped ? '' : m.category),
        xl.TextCellValue(m.productName),
        xl.TextCellValue(m.itemType),
        xl.DoubleCellValue(m.qty),
        xl.DoubleCellValue(m.rate),
        xl.DoubleCellValue(m.amount),
        xl.DoubleCellValue(m.paidAmount),
        xl.DoubleCellValue(m.remainingAmount),
        xl.TextCellValue(m.paymentStatus),
      ]);
    }
    final bytes = book.encode();
    if (bytes == null) return;
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Export Material Excel',
      fileName: 'Material_Ledger_${DateFormat('dd-MM-yyyy').format(DateTime.now())}.xlsx',
      bytes: Uint8List.fromList(bytes),
    );
    if (uri != null && mounted) AppSnackBar.showSuccess(context, message: 'Excel exported: ${uri.toFilePath()}');
  }

  void _resetFilters() {
    setState(() {
      _supplierFilter = 'All Suppliers';
      _productFilter = 'All Materials';
      _statusFilter = 'All Status';
      _dateRange = null;
      _searchCtrl.clear();
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final rows = _filtered(state);
    final totalPages = _rowsPerPage <= 0 ? 1 : (rows.isEmpty ? 1 : ((rows.length - 1) ~/ _rowsPerPage) + 1);
    final safePage = _page.clamp(1, totalPages);
    final paged = _rowsPerPage <= 0 ? rows : rows.skip((safePage - 1) * _rowsPerPage).take(_rowsPerPage).toList();

    final sumTotal = rows.fold<double>(0.0, (s, i) => s + i.amount);
    final sumPaid = rows.fold<double>(0.0, (s, i) => s + i.paidAmount);
    final sumDue = rows.fold<double>(0.0, (s, i) => s + i.remainingAmount);

    final partyOptions = _suppliersForCategory(state);
    final safeParty = partyOptions.contains(_supplierFilter) ? _supplierFilter : 'All Suppliers';
    final productOptions = _productsForFilter(state);
    final safeProduct = productOptions.contains(_productFilter) ? _productFilter : 'All Materials';

    final searchSuggestions = <String>{
      ...state.items.map((i) => i.challanNo).where((s) => s.isNotEmpty),
      ...state.items.map((i) => i.supplierName).where((s) => s.isNotEmpty),
      ...state.items.map((i) => i.productName).where((s) => s.isNotEmpty),
    }.toList()
      ..sort();

    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.search, () => _searchFocus?.requestFocus()),
        AppShortcuts.action(
          prefs,
          ShortcutAction.newItem,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddMaterialBatchScreen(initialCategory: _effectiveCategory)),
          ),
        ),
        if (rows.isNotEmpty)
          AppShortcuts.action(
            prefs,
            ShortcutAction.pdfPreview,
            () => MaterialPdfService.openPreviewDialog(
              context,
              title: 'Material Register ($_effectiveCategory)',
              subtitle: '$safeParty • $safeProduct • $_statusFilter',
              items: rows,
              prefs: prefs,
            ),
          ),
        if (rows.isNotEmpty) AppShortcuts.action(prefs, ShortcutAction.exportOrEdit, () => _exportExcel(rows)),
      ]),
      child: Column(
      children: [
        // 2-Line Header: Line 1 = Title, Search, Actions | Line 2 = 4 Category Tabs + KPI Chips
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Line 1: Title + Search + Actions (Responsive Wrap)
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inventory_2_rounded, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Text(
                        widget.lockedCategory == null ? 'All Materials Ledger' : '${widget.lockedCategory} Register',
                        style: TextStyle(fontSize: AppTheme.scaled(15, prefs, context), fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: AppTheme.isCompactScreen(context) ? 190 : 240,
                        child: Autocomplete<String>(
                          optionsBuilder: (tv) {
                            final q = tv.text.trim().toLowerCase();
                            if (q.isEmpty) return searchSuggestions.take(12);
                            return searchSuggestions.where((s) => s.toLowerCase().contains(q)).take(12);
                          },
                          onSelected: (sel) => setState(() {
                            _searchCtrl.text = sel;
                            _page = 1;
                          }),
                          fieldViewBuilder: (ctx, ctrl, fn, onSubmit) {
                            _searchFocus = fn;
                            if (ctrl.text != _searchCtrl.text) {
                              ctrl.value = TextEditingValue(
                                text: _searchCtrl.text,
                                selection: TextSelection.collapsed(offset: _searchCtrl.text.length),
                              );
                            }
                            return TextField(
                              controller: ctrl,
                              focusNode: fn,
                              textCapitalization: TextCapitalization.characters,
                              inputFormatters: const [UpperCaseTextFormatter()],
                              onSubmitted: (_) => onSubmit(),
                              onChanged: (v) => setState(() {
                                _searchCtrl.text = v;
                                _page = 1;
                              }),
                              decoration: InputDecoration(
                                hintText: 'Search Challan, Party... (${AppShortcuts.label(prefs, ShortcutAction.search)})',
                                prefixIcon: const Icon(Icons.search_rounded, size: 16),
                                suffixIcon: _searchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded, size: 15),
                                        onPressed: () {
                                          ctrl.clear();
                                          setState(() {
                                            _searchCtrl.clear();
                                            _page = 1;
                                          });
                                        },
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => AddMaterialBatchScreen(initialCategory: _effectiveCategory)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: ShortcutButtonLabel(text: AppStrings.btnAddMaterial, action: ShortcutAction.newItem, prefs: prefs, onAccent: true),
                        style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                      ),
                      OutlinedButton.icon(
                        onPressed: rows.isEmpty
                            ? null
                            : () => MaterialPdfService.openPreviewDialog(
                                  context,
                                  title: 'Material Register ($_effectiveCategory)',
                                  subtitle: '$safeParty • $safeProduct • $_statusFilter',
                                  items: rows,
                                  prefs: prefs,
                                ),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                        label: ShortcutButtonLabel(text: AppStrings.btnPdfPreview, action: ShortcutAction.pdfPreview, prefs: prefs),
                      ),
                      OutlinedButton.icon(
                        onPressed: rows.isEmpty ? null : () => _exportExcel(rows),
                        icon: const Icon(Icons.table_view_rounded, size: 16),
                        label: ShortcutButtonLabel(text: AppStrings.btnExportExcel, action: ShortcutAction.exportOrEdit, prefs: prefs),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _showFilters = !_showFilters),
                        icon: Icon(_showFilters ? Icons.filter_alt_off_rounded : Icons.tune_rounded, size: 16),
                        label: Text(_activeFilterCount > 0 ? '${AppStrings.btnFilters} ($_activeFilterCount)' : AppStrings.btnFilters),
                        style: _showFilters || _activeFilterCount > 0
                            ? OutlinedButton.styleFrom(
                                foregroundColor: accent,
                                side: BorderSide(color: accent),
                              )
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Line 2: 4 Category Tabs + Live Summary Chips (Responsive Wrap)
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  if (widget.lockedCategory == null) _buildCategoryTabs(state, prefs, accent),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      AppStatChip(label: 'Items', value: '${rows.length}', prefs: prefs),
                      AppStatChip(label: 'Total', value: '$cur${fmt.format(sumTotal)}', color: accent, prefs: prefs),
                      AppStatChip(label: 'Paid', value: '$cur${fmt.format(sumPaid)}', color: AppTheme.successGreen, prefs: prefs),
                      AppStatChip(label: 'Due', value: '$cur${fmt.format(sumDue)}', color: AppTheme.dangerRed, prefs: prefs),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        // Collapsible Inline Filter Bar (Responsive Wrap)
        if (_showFilters)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceSubtle(context, prefs),
              border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 220,
                  child: AppDropdown<String>(
                    label: 'Supplier / Party',
                    value: safeParty,
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: 'All Suppliers', child: Text('All Suppliers')),
                      ...partyOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                    ],
                    onChanged: (v) {
                      final nextParty = v ?? 'All Suppliers';
                      setState(() {
                        _supplierFilter = nextParty;
                        final prods = _productsForFilter(state);
                        if (nextParty != 'All Suppliers' && prods.length == 1) {
                          _productFilter = prods.first;
                        } else if (!prods.contains(_productFilter)) {
                          _productFilter = 'All Materials';
                        }
                        _page = 1;
                      });
                    },
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: AppDropdown<String>(
                    label: 'Material / Product',
                    value: safeProduct,
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: 'All Materials', child: Text('All Materials')),
                      ...productOptions.map((p) => DropdownMenuItem(value: p, child: Text(p))),
                    ],
                    onChanged: (v) => setState(() {
                      _productFilter = v ?? 'All Materials';
                      _page = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: AppDropdown<String>(
                    label: AppStrings.colStatus,
                    value: _statusFilter,
                    prefs: prefs,
                    items: const [
                      DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                      DropdownMenuItem(value: AppStrings.statusUnpaid, child: Text(AppStrings.statusUnpaid)),
                      DropdownMenuItem(value: AppStrings.statusPartial, child: Text(AppStrings.statusPartial)),
                      DropdownMenuItem(value: AppStrings.statusPaid, child: Text(AppStrings.statusPaid)),
                    ],
                    onChanged: (v) => setState(() {
                      _statusFilter = v ?? 'All Status';
                      _page = 1;
                    }),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2050),
                      initialDateRange: _dateRange,
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _dateRange = picked;
                        _page = 1;
                      });
                    }
                  },
                  icon: const Icon(Icons.date_range_rounded, size: 16),
                  label: Text(_dateRange == null
                      ? 'All Dates'
                      : '${DateParseUtils.formatDmy(_dateRange!.start)} → ${DateParseUtils.formatDmy(_dateRange!.end)}'),
                ),
                TextButton.icon(
                  onPressed: _resetFilters,
                  icon: const Icon(Icons.clear_all_rounded, size: 16),
                  label: const Text(AppStrings.btnResetFilters),
                ),
              ],
            ),
          ),
        // Zero-Horizontal-Scroll Excel Grid with Same-Challan Grouping
        Expanded(
          child: ExcelGridTable(
            prefs: prefs,
            emptyMessage: AppStrings.msgNoData,
            columns: const [
              ExcelColumn(label: AppStrings.colId, flex: 5),
              ExcelColumn(label: AppStrings.colDate, flex: 9),
              ExcelColumn(label: AppStrings.colChallan, flex: 8),
              ExcelColumn(label: AppStrings.colSupplier, flex: 14),
              ExcelColumn(label: AppStrings.colCategory, flex: 8),
              ExcelColumn(label: AppStrings.colProduct, flex: 16),
              ExcelColumn(label: AppStrings.colSpecs, flex: 10),
              ExcelColumn(label: AppStrings.colQty, flex: 6, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colRate, flex: 7, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colAmount, flex: 9, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colPaid, flex: 8, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colDue, flex: 8, align: TextAlign.right),
              ExcelColumn(label: AppStrings.colStatus, flex: 7, align: TextAlign.center),
              ExcelColumn(label: AppStrings.colAction, flex: 7, align: TextAlign.center),
            ],
            rows: [
              for (int idx = 0; idx < paged.length; idx++)
                _buildRow(context, state, prefs, accent, cur, paged, idx),
            ],
          ),
        ),
        AppPaginationBar(
          currentPage: safePage,
          totalPages: totalPages,
          totalItems: rows.length,
          rowsPerPage: _rowsPerPage,
          prefs: prefs,
          onPageChanged: (p) => setState(() => _page = p),
          onRowsPerPageChanged: (n) => setState(() {
            _rowsPerPage = n;
            _page = 1;
          }),
        ),
      ],
    ),
    );
  }

  Widget _buildCategoryTabs(LedgerState state, AppPreferences prefs, Color accent) {
    final tabs = [
      (AppStrings.catAll, 'All', state.items.length),
      (AppStrings.catSequence, 'Sequence', state.items.where((i) => i.category == AppStrings.catSequence).length),
      (AppStrings.catBeads, 'Beads', state.items.where((i) => i.category == AppStrings.catBeads).length),
      (AppStrings.catThread, 'Thread', state.items.where((i) => i.category == AppStrings.catThread).length),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: InkWell(
                borderRadius: BorderRadius.circular((prefs.borderRadius - 2).clamp(2, 16)),
                onTap: () => setState(() {
                  _category = t.$1;
                  _supplierFilter = 'All Suppliers';
                  _productFilter = 'All Materials';
                  _page = 1;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _category == t.$1 ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular((prefs.borderRadius - 2).clamp(2, 16)),
                  ),
                  child: Text(
                    '${t.$2} (${t.$3})',
                    style: TextStyle(
                      fontSize: AppTheme.scaled(11.5, prefs),
                      fontWeight: FontWeight.w700,
                      color: _category == t.$1 ? AppTheme.contrastText(accent) : AppTheme.textSecondary(context, prefs),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildRow(
    BuildContext context,
    LedgerState state,
    AppPreferences prefs,
    Color accent,
    String cur,
    List<MaterialEntry> paged,
    int idx,
  ) {
    final m = paged[idx];
    final groupedWithPrev = idx > 0 && _isSameChallanGroup(paged[idx - 1], m);
    final specs = [
      if (m.mm > 0) '${m.mm}mm',
      if (m.mtr > 0) '${m.mtr}m',
      if (m.itemType.isNotEmpty) m.itemType,
    ].join(' • ');

    return [
      Text('#${m.id ?? "-"}', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs))),
      Text(
        groupedWithPrev ? '' : DateParseUtils.formatDmy(m.date),
        style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context)),
      ),
      groupedWithPrev
          ? Text('↳', style: TextStyle(fontSize: AppTheme.scaled(12, prefs, context), color: AppTheme.textSecondary(context, prefs)))
          : InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChallanDetailsScreen(challanNo: m.challanNo, supplierName: m.supplierName))),
              child: Text(
                m.challanNo.isEmpty ? '-' : m.challanNo,
                style: TextStyle(fontWeight: FontWeight.bold, color: accent, fontSize: AppTheme.scaled(11.5, prefs, context)),
              ),
            ),
      Text(
        groupedWithPrev ? '' : m.supplierName,
        style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w600),
      ),
      Text(
        groupedWithPrev ? '' : m.category,
        style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context)),
      ),
      Text(m.productName, style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppTheme.scaled(11.5, prefs, context))),
      Text(specs.isEmpty ? '-' : specs, style: TextStyle(fontSize: AppTheme.scaled(10.5, prefs, context), color: AppTheme.textSecondary(context, prefs))),
      Text('${m.qty}', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context))),
      Text('$cur${m.rate.toStringAsFixed(0)}', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context))),
      Text('$cur${m.amount.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppTheme.scaled(11.5, prefs, context))),
      Text('$cur${m.paidAmount.toStringAsFixed(0)}', style: TextStyle(color: AppTheme.successGreen, fontSize: AppTheme.scaled(11.5, prefs, context))),
      Text('$cur${m.remainingAmount.toStringAsFixed(0)}', style: TextStyle(color: AppTheme.dangerRed, fontSize: AppTheme.scaled(11.5, prefs, context))),
      AppStatusBadge(status: m.paymentStatus, prefs: prefs),
      Wrap(
        spacing: 2,
        runSpacing: 2,
        alignment: WrapAlignment.center,
        children: [
          IconButton(
            tooltip: 'Edit Material',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            icon: const Icon(Icons.edit_outlined, size: 15),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialFormScreen(existing: m))),
          ),
          IconButton(
            tooltip: 'Delete Material',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            icon: const Icon(Icons.delete_outline, size: 15, color: AppTheme.dangerRed),
            onPressed: () async {
              final ok = await AppConfirmDialog.show(
                context,
                title: 'Delete Material?',
                message: 'Move "${m.productName}" (Challan ${m.challanNo.isEmpty ? "-" : m.challanNo}) to Trash?',
                confirmLabel: 'Delete',
                confirmColor: AppTheme.dangerRed,
                icon: Icons.delete_outline_rounded,
                prefs: prefs,
              );
              if (!ok || !context.mounted) return;
              await state.deleteMaterial(m);
              if (context.mounted) AppSnackBar.showInfo(context, message: AppStrings.msgDeleted);
            },
          ),
        ],
      ),
    ];
  }
}

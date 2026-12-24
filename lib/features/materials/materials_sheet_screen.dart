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
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_pagination_bar.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';
import 'add_edit_material_dialog.dart';
import 'add_material_batch_screen.dart';
import 'challan_details_dialog.dart';

/// Zero-horizontal-scroll Excel Material Sheet supporting dedicated Sequence/Beads/Thread views,
/// search suggestions, and cascading Category -> Party -> Material filters.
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
  bool _showFilters = false;
  int _page = 1;
  int _rowsPerPage = 25;

  String get _effectiveCategory => widget.lockedCategory ?? _category;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    return state.items.where((i) {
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
  }

  Future<void> _exportExcel(List<MaterialEntry> rows) async {
    final book = xl.Excel.createExcel();
    final sheet = book['Materials'];
    sheet.appendRow([
      xl.TextCellValue(AppStrings.colId),
      xl.TextCellValue(AppStrings.colDate),
      xl.TextCellValue(AppStrings.colChallan),
      xl.TextCellValue(AppStrings.colSupplier),
      xl.TextCellValue(AppStrings.colCategory),
      xl.TextCellValue(AppStrings.colProduct),
      xl.TextCellValue(AppStrings.colQty),
      xl.TextCellValue(AppStrings.colRate),
      xl.TextCellValue(AppStrings.colAmount),
      xl.TextCellValue(AppStrings.colPaid),
      xl.TextCellValue(AppStrings.colDue),
      xl.TextCellValue(AppStrings.colStatus),
    ]);
    for (final m in rows) {
      sheet.appendRow([
        xl.IntCellValue(m.id ?? 0),
        xl.TextCellValue(DateParseUtils.formatDmy(m.date)),
        xl.TextCellValue(m.challanNo),
        xl.TextCellValue(m.supplierName),
        xl.TextCellValue(m.category),
        xl.TextCellValue(m.productName),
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

    return Stack(
      children: [
        Column(
          children: [
            // Toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
              ),
              child: Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => AddMaterialBatchScreen(initialCategory: _effectiveCategory)),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(AppStrings.btnAddMaterial),
                    style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                  ),
                  const SizedBox(width: 10),
                  if (widget.lockedCategory == null) ...[
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(value: AppStrings.catAll, label: Text('All (${state.items.length})')),
                        ButtonSegment(value: AppStrings.catSequence, label: Text('Seq (${state.items.where((i) => i.category == AppStrings.catSequence).length})')),
                        ButtonSegment(value: AppStrings.catBeads, label: Text('Beads (${state.items.where((i) => i.category == AppStrings.catBeads).length})')),
                        ButtonSegment(value: AppStrings.catThread, label: Text('Thread (${state.items.where((i) => i.category == AppStrings.catThread).length})')),
                      ],
                      selected: {_category},
                      onSelectionChanged: (v) => setState(() {
                        _category = v.first;
                        _supplierFilter = 'All Suppliers';
                        _productFilter = 'All Materials';
                        _page = 1;
                      }),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    Text(
                      '${widget.lockedCategory} Register (${rows.length})',
                      style: TextStyle(fontSize: AppTheme.scaled(16, prefs), fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 12),
                  ],
                  // Search with Suggestions
                  SizedBox(
                    width: 240,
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
                        if (ctrl.text != _searchCtrl.text) ctrl.text = _searchCtrl.text;
                        return TextField(
                          controller: ctrl,
                          focusNode: fn,
                          onChanged: (v) => setState(() {
                            _searchCtrl.text = v;
                            _page = 1;
                          }),
                          decoration: InputDecoration(
                            hintText: 'Search Challan, Party, Item...',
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
                            isDense: true,
                          ),
                        );
                      },
                    ),
                  ),
                  const Spacer(),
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
                    label: const Text(AppStrings.btnPdfPreview),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: rows.isEmpty ? null : () => _exportExcel(rows),
                    icon: const Icon(Icons.table_view_rounded, size: 16),
                    label: const Text(AppStrings.btnExportExcel),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _showFilters = !_showFilters),
                    icon: Icon(_showFilters ? Icons.chevron_right_rounded : Icons.tune_rounded, size: 16),
                    label: Text(_showFilters ? AppStrings.btnHideFilters : AppStrings.btnFilters),
                  ),
                ],
              ),
            ),
            // Summary Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              color: AppTheme.surfaceSubtle(context, prefs),
              child: Wrap(
                spacing: 20,
                children: [
                  Text('Items: ${rows.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Total: ₹${NumberFormat('#,##,##0.00').format(sumTotal)}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                  Text('Paid: ₹${NumberFormat('#,##,##0.00').format(sumPaid)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.successGreen)),
                  Text('Due: ₹${NumberFormat('#,##,##0.00').format(sumDue)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.dangerRed)),
                ],
              ),
            ),
            // Zero-Horizontal-Scroll Excel Grid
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
                rows: paged.map((m) {
                  final statusColor = m.isPaid ? AppTheme.successGreen : (m.isPartial ? AppTheme.amberGold : AppTheme.dangerRed);
                  final specs = [if (m.mm > 0) '${m.mm}mm', if (m.mtr > 0) '${m.mtr}m', if (m.itemType.isNotEmpty) m.itemType].join(' • ');
                  return [
                    Text('#${m.id ?? "-"}', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs))),
                    Text(DateParseUtils.formatDmy(m.date), overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs))),
                    InkWell(
                      onTap: () => showDialog(context: context, builder: (_) => ChallanDetailsDialog(challanNo: m.challanNo, supplierName: m.supplierName)),
                      child: Text(m.challanNo.isEmpty ? '-' : m.challanNo, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, color: accent, fontSize: AppTheme.scaled(12, prefs))),
                    ),
                    Text(m.supplierName, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(12, prefs))),
                    Text(m.category, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs))),
                    Text(m.productName, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppTheme.scaled(12, prefs))),
                    Text(specs.isEmpty ? '-' : specs, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(11, prefs))),
                    Text('${m.qty}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(12, prefs))),
                    Text('₹${m.rate.toStringAsFixed(0)}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppTheme.scaled(12, prefs))),
                    Text('₹${m.amount.toStringAsFixed(0)}', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppTheme.scaled(12, prefs))),
                    Text('₹${m.paidAmount.toStringAsFixed(0)}', overflow: TextOverflow.ellipsis, style: TextStyle(color: AppTheme.successGreen, fontSize: AppTheme.scaled(12, prefs))),
                    Text('₹${m.remainingAmount.toStringAsFixed(0)}', overflow: TextOverflow.ellipsis, style: TextStyle(color: AppTheme.dangerRed, fontSize: AppTheme.scaled(12, prefs))),
                    Text(m.paymentStatus, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, color: statusColor, fontSize: AppTheme.scaled(11.5, prefs))),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          onPressed: () => showDialog(context: context, builder: (_) => AddEditMaterialDialog(existing: m)),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                          icon: const Icon(Icons.delete_outline, size: 16, color: AppTheme.dangerRed),
                          onPressed: () async {
                            await state.deleteMaterial(m);
                            if (context.mounted) AppSnackBar.showInfo(context, message: AppStrings.msgDeleted);
                          },
                        ),
                      ],
                    ),
                  ];
                }).toList(),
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
        if (_showFilters)
          Positioned(
            top: 56,
            right: 0,
            bottom: 0,
            width: 300,
            child: Material(
              elevation: 14,
              color: AppTheme.cardBg(context, prefs),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Smart Cascading Filters', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        const Spacer(),
                        IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _showFilters = false)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppDropdown<String>(
                      label: 'Party / Supplier (Filtered by $_effectiveCategory)',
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
                    const SizedBox(height: 10),
                    AppDropdown<String>(
                      label: 'Material / Product (Auto-Matched)',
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
                    const SizedBox(height: 10),
                    AppDropdown<String>(
                      label: AppStrings.colStatus,
                      value: _statusFilter,
                      prefs: prefs,
                      items: const [
                        DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                        DropdownMenuItem(value: AppStrings.statusUnpaid, child: Text(AppStrings.statusUnpaid)),
                        DropdownMenuItem(value: AppStrings.statusPartial, child: Text(AppStrings.statusPartial)),
                        DropdownMenuItem(value: AppStrings.statusPaid, child: Text(AppStrings.statusPaid)),
                      ],
                      onChanged: (v) => setState(() => _statusFilter = v ?? 'All Status'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDateRangePicker(context: context, firstDate: DateTime(2015), lastDate: DateTime(2050), initialDateRange: _dateRange);
                        if (picked != null && mounted) setState(() => _dateRange = picked);
                      },
                      icon: const Icon(Icons.date_range_rounded, size: 16),
                      label: Text(_dateRange == null ? 'All Dates' : '${DateParseUtils.formatDmy(_dateRange!.start)} → ${DateParseUtils.formatDmy(_dateRange!.end)}'),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => setState(() {
                          _category = AppStrings.catAll;
                          _supplierFilter = 'All Suppliers';
                          _productFilter = 'All Materials';
                          _statusFilter = 'All Status';
                          _dateRange = null;
                          _searchCtrl.clear();
                          _page = 1;
                        }),
                        child: const Text(AppStrings.btnResetFilters),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

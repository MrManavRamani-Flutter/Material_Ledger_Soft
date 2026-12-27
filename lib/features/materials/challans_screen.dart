import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_excel_service.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/utils/uppercase_text_formatter.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_pagination_bar.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/app_status_badge.dart';
import '../../core/widgets/date_filter_controls.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../core/widgets/product_ledger_view.dart';
import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../../providers/material_state.dart';
import 'challan_details_screen.dart';
import 'challan_form_screen.dart';
import 'material_form_screen.dart';

/// Modern responsive Challan Register with KPI cards, status tabs,
/// Supplier/Category/Date filters, sorting, PDF/Excel export, and full CRUD.
class ChallansScreen extends StatefulWidget {
  final VoidCallback? onAddChallan;
  const ChallansScreen({super.key, this.onAddChallan});

  @override
  State<ChallansScreen> createState() => _ChallansScreenState();
}

class _ChallansScreenState extends State<ChallansScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  String _statusFilter = 'All Status';
  String _supplierFilter = 'All Suppliers';
  String _challanFilter = 'All Challans';
  String _productFilter = 'All Products';
  String _categoryFilter = AppStrings.catAll;
  String _sortBy = 'newest';
  DateFilterValue _dateFilter = DateFilterValue.all;
  bool _showFilters = false;
  int _viewMode = 0; // 0 = Challan View, 1 = Item-wise View, 2 = Product Ledger
  int _page = 1;
  int _rowsPerPage = 25;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    int c = 0;
    if (_supplierFilter != 'All Suppliers') c++;
    if (_challanFilter != 'All Challans') c++;
    if (_productFilter != 'All Products') c++;
    if (_categoryFilter != AppStrings.catAll) c++;
    if (_dateFilter.isActive) c++;
    if (_sortBy != 'newest') c++;
    return c;
  }

  void _resetFilters() {
    setState(() {
      _statusFilter = 'All Status';
      _supplierFilter = 'All Suppliers';
      _challanFilter = 'All Challans';
      _productFilter = 'All Products';
      _categoryFilter = AppStrings.catAll;
      _sortBy = 'newest';
      _dateFilter = DateFilterValue.all;
      _searchCtrl.clear();
      _page = 1;
    });
  }

  Future<void> _exportExcel(List<ChallanSummary> list, List<MaterialEntry> items) =>
      MaterialExcelService.exportChallansOrLedger(
        context,
        challans: list,
        items: items,
        productLedger: _viewMode == 2,
      );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final cur = prefs.currencySymbol;
    final fmt = NumberFormat('#,##,##0.00');
    final q = _searchCtrl.text.trim().toLowerCase();

    final suppliers = state.challans.map((c) => c.supplierName).where((s) => s.isNotEmpty).toSet().toList()..sort();
    final safeSupplier = suppliers.contains(_supplierFilter) ? _supplierFilter : 'All Suppliers';
    final challanNos = state.challans
        .where((c) => safeSupplier == 'All Suppliers' || c.supplierName == safeSupplier)
        .map((c) => c.challanNo.trim())
        .where((no) => no.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final safeChallan = challanNos.contains(_challanFilter) ? _challanFilter : 'All Challans';
    final productNames = state.items
        .where((i) =>
            (safeSupplier == 'All Suppliers' || i.supplierName == safeSupplier) &&
            (_categoryFilter == AppStrings.catAll || i.category == _categoryFilter))
        .map((i) => i.productName.trim().toUpperCase())
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final safeProduct = productNames.contains(_productFilter) ? _productFilter : 'All Products';

    final list = state.challans.where((ch) {
      if (_statusFilter != 'All Status' && ch.status != _statusFilter) return false;
      if (safeSupplier != 'All Suppliers' && ch.supplierName != safeSupplier) return false;
      if (safeChallan != 'All Challans' && ch.challanNo.trim() != safeChallan) return false;
      if (_categoryFilter != AppStrings.catAll && !ch.categories.contains(_categoryFilter)) return false;
      if (safeProduct != 'All Products' && !ch.items.any((i) => i.productName.trim().toUpperCase() == safeProduct)) {
        return false;
      }
      if (!ch.items.any((i) => _dateFilter.matches(i.date))) return false;
      if (q.isNotEmpty) {
        final matchHeader = ch.challanNo.toLowerCase().contains(q) || ch.supplierName.toLowerCase().contains(q);
        final matchItems = ch.items.any((i) =>
            i.productName.toLowerCase().contains(q) ||
            i.category.toLowerCase().contains(q) ||
            i.itemType.toLowerCase().contains(q));
        if (!matchHeader && !matchItems) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (_sortBy) {
        case 'oldest':
          return a.date.compareTo(b.date);
        case 'challan_asc':
          return a.challanNo.trim().toLowerCase().compareTo(b.challanNo.trim().toLowerCase());
        case 'product_asc':
          return a.productPreview.toLowerCase().compareTo(b.productPreview.toLowerCase());
        case 'supplier_asc':
          return a.supplierName.toLowerCase().compareTo(b.supplierName.toLowerCase());
        case 'amount_desc':
          return b.totalAmount.compareTo(a.totalAmount);
        case 'due_desc':
          return b.remainingAmount.compareTo(a.remainingAmount);
        case 'newest':
        default:
          return b.date.compareTo(a.date);
      }
    });

    final allFilteredItems = list
        .expand((c) => c.items)
        .where((i) =>
            _dateFilter.matches(i.date) &&
            (safeProduct == 'All Products' || i.productName.trim().toUpperCase() == safeProduct))
        .toList();
    if (_sortBy == 'product_asc') {
      allFilteredItems.sort((a, b) => a.productName.toLowerCase().compareTo(b.productName.toLowerCase()));
    } else if (_sortBy == 'challan_asc') {
      allFilteredItems.sort((a, b) => a.challanNo.toLowerCase().compareTo(b.challanNo.toLowerCase()));
    } else if (_sortBy == 'supplier_asc') {
      allFilteredItems.sort((a, b) => a.supplierName.toLowerCase().compareTo(b.supplierName.toLowerCase()));
    }
    final filterSubtitle = [
      safeSupplier,
      if (safeChallan != 'All Challans') 'Challan #$safeChallan',
      if (safeProduct != 'All Products') safeProduct,
      _categoryFilter,
      _statusFilter,
      _dateFilter.label(),
    ].join(' • ');
    final activeTotal = _viewMode == 1 ? allFilteredItems.length : list.length;
    final totalPages = _rowsPerPage <= 0 ? 1 : (activeTotal == 0 ? 1 : ((activeTotal - 1) ~/ _rowsPerPage) + 1);
    final safePage = _page.clamp(1, totalPages);
    final paged = _rowsPerPage <= 0 ? list : list.skip((safePage - 1) * _rowsPerPage).take(_rowsPerPage).toList();
    final pagedItems = _rowsPerPage <= 0
        ? allFilteredItems
        : allFilteredItems.skip((safePage - 1) * _rowsPerPage).take(_rowsPerPage).toList();

    final startIdx = _rowsPerPage <= 0 ? 0 : (safePage - 1) * _rowsPerPage;

    final sumTotal = list.fold<double>(0.0, (s, c) => s + c.totalAmount);
    final sumPaid = list.fold<double>(0.0, (s, c) => s + c.paidAmount);
    final sumDue = list.fold<double>(0.0, (s, c) => s + c.remainingAmount);

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.search, () => _searchFocus.requestFocus()),
        AppShortcuts.action(
          prefs,
          ShortcutAction.newItem,
          () => widget.onAddChallan != null
              ? widget.onAddChallan!()
              : Navigator.push(context, MaterialPageRoute(builder: (_) => const ChallanFormScreen())),
        ),
        if (allFilteredItems.isNotEmpty)
          AppShortcuts.action(
            prefs,
            ShortcutAction.pdfPreview,
            () => MaterialPdfService.openPreviewDialog(
              context,
              title: _viewMode == 2 ? 'Product Ledger' : 'Challan Register Report',
              subtitle: filterSubtitle,
              items: allFilteredItems,
              prefs: prefs,
              productLedger: _viewMode == 2,
              partyName: safeSupplier,
            ),
          ),
        if (list.isNotEmpty) AppShortcuts.action(prefs, ShortcutAction.exportOrEdit, () => _exportExcel(list, allFilteredItems)),
      ]),
      child: Column(
      children: [
        // Top Header + 2nd-Line Status Tabs
        Container(
          padding: EdgeInsets.fromLTRB(AppTheme.isCompactScreen(context) ? 12 : 16, 10, AppTheme.isCompactScreen(context) ? 12 : 16, 10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(bottom: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.receipt_long_rounded, size: 17, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Challan Register', style: TextStyle(fontSize: AppTheme.scaled(15, prefs, context), fontWeight: FontWeight.w800)),
                          Text('Manage supplier challans, items, payments & statements', style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs))),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: AppTheme.isCompactScreen(context) ? 190 : 230,
                        child: TextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: const [UpperCaseTextFormatter()],
                          onChanged: (_) => setState(() => _page = 1),
                          decoration: InputDecoration(
                            hintText: 'Search Challan, Supplier... (${AppShortcuts.label(prefs, ShortcutAction.search)})',
                            prefixIcon: const Icon(Icons.search_rounded, size: 16),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 15),
                                    onPressed: () => setState(() {
                                      _searchCtrl.clear();
                                      _page = 1;
                                    }),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => widget.onAddChallan != null
                            ? widget.onAddChallan!()
                            : Navigator.push(context, MaterialPageRoute(builder: (_) => const ChallanFormScreen())),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: ShortcutButtonLabel(text: 'Add Challan', action: ShortcutAction.newItem, prefs: prefs, onAccent: true),
                        style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                      ),
                      OutlinedButton.icon(
                        onPressed: allFilteredItems.isEmpty
                            ? null
                            : () => MaterialPdfService.openPreviewDialog(
                                  context,
                                  title: _viewMode == 2 ? 'Product Ledger' : 'Challan Register Report',
                                  subtitle: filterSubtitle,
                                  items: allFilteredItems,
                                  prefs: prefs,
                                  productLedger: _viewMode == 2,
                                  partyName: safeSupplier,
                                ),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                        label: ShortcutButtonLabel(text: AppStrings.btnPdfPreview, action: ShortcutAction.pdfPreview, prefs: prefs),
                      ),
                      OutlinedButton.icon(
                        onPressed: list.isEmpty ? null : () => _exportExcel(list, allFilteredItems),
                        icon: const Icon(Icons.table_view_rounded, size: 16),
                        label: ShortcutButtonLabel(text: AppStrings.btnExportExcel, action: ShortcutAction.exportOrEdit, prefs: prefs),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _showFilters = !_showFilters),
                        icon: Icon(_showFilters ? Icons.filter_alt_off_rounded : Icons.tune_rounded, size: 16),
                        label: Text(_activeFilterCount > 0 ? '${AppStrings.btnFilters} ($_activeFilterCount)' : AppStrings.btnFilters),
                        style: _showFilters || _activeFilterCount > 0
                            ? OutlinedButton.styleFrom(foregroundColor: accent, side: BorderSide(color: accent))
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 2nd Line: Status Filter Tabs + View Mode Toggle
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _buildStatusTabs(state, prefs, accent),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('Challan View')),
                          ButtonSegment(value: 1, label: Text('Item-wise View')),
                          ButtonSegment(value: 2, label: Text('Product Ledger')),
                        ],
                        selected: {_viewMode},
                        onSelectionChanged: (v) => setState(() {
                          _viewMode = v.first;
                          _page = 1;
                        }),
                      ),
                      Text(
                        'Showing ${list.length} of ${state.challans.length} challans',
                        style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        // Collapsible Inline Filter Bar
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
                  width: 200,
                  child: AppDropdown<String>(
                    label: 'Supplier / Party',
                    value: safeSupplier,
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: 'All Suppliers', child: Text('All Suppliers')),
                      ...suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() {
                      _supplierFilter = v ?? 'All Suppliers';
                      _challanFilter = 'All Challans';
                      _productFilter = 'All Products';
                      _page = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: AppDropdown<String>(
                    label: 'Challan No',
                    value: safeChallan,
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: 'All Challans', child: Text('All Challans')),
                      ...challanNos.map((c) => DropdownMenuItem(value: c, child: Text('#$c'))),
                    ],
                    onChanged: (v) => setState(() {
                      _challanFilter = v ?? 'All Challans';
                      _page = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: AppDropdown<String>(
                    label: 'Product Name',
                    value: safeProduct,
                    prefs: prefs,
                    items: [
                      const DropdownMenuItem(value: 'All Products', child: Text('All Products')),
                      ...productNames.map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: (v) => setState(() {
                      _productFilter = v ?? 'All Products';
                      _page = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 145,
                  child: AppDropdown<String>(
                    label: AppStrings.colCategory,
                    value: _categoryFilter,
                    prefs: prefs,
                    items: const [
                      DropdownMenuItem(value: AppStrings.catAll, child: Text('All Categories')),
                      DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                      DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                      DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                    ],
                    onChanged: (v) => setState(() {
                      _categoryFilter = v ?? AppStrings.catAll;
                      _productFilter = 'All Products';
                      _page = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: AppDropdown<String>(
                    label: 'Sort By',
                    value: _sortBy,
                    prefs: prefs,
                    items: const [
                      DropdownMenuItem(value: 'newest', child: Text('Date (Newest First)')),
                      DropdownMenuItem(value: 'oldest', child: Text('Date (Oldest First)')),
                      DropdownMenuItem(value: 'challan_asc', child: Text('Challan No (A → Z)')),
                      DropdownMenuItem(value: 'product_asc', child: Text('Product Name (A → Z)')),
                      DropdownMenuItem(value: 'supplier_asc', child: Text('Supplier Name (A → Z)')),
                      DropdownMenuItem(value: 'amount_desc', child: Text('Highest Amount')),
                      DropdownMenuItem(value: 'due_desc', child: Text('Highest Due')),
                    ],
                    onChanged: (v) => setState(() => _sortBy = v ?? 'newest'),
                  ),
                ),
                DateFilterControls(
                  value: _dateFilter,
                  prefs: prefs,
                  onChanged: (v) => setState(() {
                    _dateFilter = v;
                    _page = 1;
                  }),
                ),
                TextButton.icon(
                  onPressed: _resetFilters,
                  icon: const Icon(Icons.clear_all_rounded, size: 16),
                  label: const Text(AppStrings.btnResetFilters),
                ),
              ],
            ),
          ),
        if (_activeFilterCount > 0 && !_showFilters)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 2),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_dateFilter.isActive)
                  InputChip(
                    label: Text(_dateFilter.label()),
                    onDeleted: () => setState(() => _dateFilter = DateFilterValue.all),
                  ),
                if (safeSupplier != 'All Suppliers')
                  InputChip(
                    label: Text('Supplier: $safeSupplier'),
                    onDeleted: () => setState(() => _supplierFilter = 'All Suppliers'),
                  ),
                if (safeChallan != 'All Challans')
                  InputChip(
                    label: Text('Challan: #$safeChallan'),
                    onDeleted: () => setState(() => _challanFilter = 'All Challans'),
                  ),
                if (safeProduct != 'All Products')
                  InputChip(
                    label: Text('Product: $safeProduct'),
                    onDeleted: () => setState(() => _productFilter = 'All Products'),
                  ),
                if (_categoryFilter != AppStrings.catAll)
                  InputChip(
                    label: Text('Category: $_categoryFilter'),
                    onDeleted: () => setState(() => _categoryFilter = AppStrings.catAll),
                  ),
                if (_sortBy != 'newest')
                  InputChip(
                    label: Text('Sort: $_sortBy'),
                    onDeleted: () => setState(() => _sortBy = 'newest'),
                  ),
                TextButton(
                  onPressed: _resetFilters,
                  child: Text('Clear All', style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        // KPI Summary Cards Strip (with consistent left/right margin)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          color: AppTheme.scaffoldBg(context, prefs),
          child: LayoutBuilder(
            builder: (ctx, c) {
              final narrow = c.maxWidth < 760;
              final cards = [
                _kpiCard(ctx, prefs, label: 'Total Challans', value: '${list.length}', sub: '${allFilteredItems.length} items', icon: Icons.receipt_rounded, color: accent),
                _kpiCard(ctx, prefs, label: 'Total Billed', value: '$cur${fmt.format(sumTotal)}', sub: 'Gross challan value', icon: Icons.account_balance_wallet_rounded, color: accent),
                _kpiCard(ctx, prefs, label: 'Total Paid', value: '$cur${fmt.format(sumPaid)}', sub: '${sumTotal > 0 ? ((sumPaid / sumTotal) * 100).toStringAsFixed(0) : "0"}% settled', icon: Icons.check_circle_rounded, color: AppTheme.successGreen),
                _kpiCard(ctx, prefs, label: 'Pending Due', value: '$cur${fmt.format(sumDue)}', sub: '${list.where((x) => x.remainingAmount > 0).length} challans due', icon: Icons.pending_actions_rounded, color: AppTheme.dangerRed),
              ];
              if (narrow) {
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: cards.map((card) => SizedBox(width: (c.maxWidth - 10) / 2, child: card)).toList(),
                );
              }
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(child: cards[i]),
                    if (i < cards.length - 1) const SizedBox(width: 10),
                  ],
                ],
              );
            },
          ),
        ),
        // Challan / Item-wise Excel Table with Left/Right Margin
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: _viewMode == 2
                  ? ProductLedgerView(
                      items: allFilteredItems,
                      prefs: prefs,
                      partyLabel: safeSupplier,
                      onTapEntry: (item) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChallanDetailsScreen(challanNo: item.challanNo, supplierName: item.supplierName),
                        ),
                      ),
                    )
                  : _viewMode == 1
                  ? _buildItemWiseTable(context, state, prefs, accent, cur, pagedItems, startIdx)
                  : ExcelGridTable(
                      prefs: prefs,
                      emptyMessage: 'No challans match the active filters.',
                      columns: const [
                        ExcelColumn(label: '#', flex: 4, align: TextAlign.center),
                        ExcelColumn(label: AppStrings.colDate, flex: 9),
                        ExcelColumn(label: AppStrings.colChallan, flex: 8),
                        ExcelColumn(label: AppStrings.colSupplier, flex: 13),
                        ExcelColumn(label: AppStrings.colCategory, flex: 8),
                        ExcelColumn(label: 'Items & Products', flex: 17),
                        ExcelColumn(label: AppStrings.colAmount, flex: 9, align: TextAlign.right),
                        ExcelColumn(label: AppStrings.colPaid, flex: 8, align: TextAlign.right),
                        ExcelColumn(label: AppStrings.colDue, flex: 8, align: TextAlign.right),
                        ExcelColumn(label: AppStrings.colStatus, flex: 6, align: TextAlign.center),
                        ExcelColumn(label: AppStrings.colAction, flex: 10, align: TextAlign.center),
                      ],
                      rows: [
                        for (int idx = 0; idx < paged.length; idx++)
                          () {
                            final ch = paged[idx];
                            return [
                              Text('${startIdx + idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
                              Text(DateParseUtils.formatDmy(ch.date)),
                          InkWell(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ChallanDetailsScreen(challanNo: ch.challanNo, supplierName: ch.supplierName)),
                            ),
                            child: Text('#${ch.challanNo.isEmpty ? "-" : ch.challanNo}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                          ),
                          Text(ch.supplierName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(ch.categories.join(', '), style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context))),
                          Text(
                            '${ch.items.length} item(s): ${ch.productPreview}',
                            style: TextStyle(fontSize: AppTheme.scaled(11, prefs, context), color: AppTheme.textSecondary(context, prefs)),
                          ),
                          Text('$cur${fmt.format(ch.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text('$cur${fmt.format(ch.paidAmount)}', style: const TextStyle(color: AppTheme.successGreen)),
                          Text('$cur${fmt.format(ch.remainingAmount)}', style: const TextStyle(color: AppTheme.dangerRed)),
                          AppStatusBadge(status: ch.status, prefs: prefs),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Update Challan',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: const Icon(Icons.edit_outlined, size: 15),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChallanFormScreen(existing: ch))),
                              ),
                              IconButton(
                                tooltip: 'Manage Payment & Items',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: Icon(Icons.payments_outlined, size: 15, color: accent),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ChallanDetailsScreen(challanNo: ch.challanNo, supplierName: ch.supplierName)),
                                ),
                              ),
                              IconButton(
                                tooltip: AppStrings.btnPdfPreview,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                                onPressed: () => MaterialPdfService.openPreviewDialog(
                                  context,
                                  title: 'Challan #${ch.challanNo}',
                                  subtitle: 'Supplier: ${ch.supplierName}',
                                  items: ch.items,
                                  prefs: prefs,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete Challan',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: const Icon(Icons.delete_outline_rounded, size: 15, color: AppTheme.dangerRed),
                                onPressed: () async {
                                  final ok = await AppConfirmDialog.show(
                                    context,
                                    title: 'Delete Challan #${ch.challanNo}?',
                                    message: 'Move all ${ch.items.length} item(s) of Challan #${ch.challanNo} (${ch.supplierName}) to Trash?',
                                    confirmLabel: 'Delete',
                                    confirmColor: AppTheme.dangerRed,
                                    icon: Icons.delete_outline_rounded,
                                    prefs: prefs,
                                  );
                                  if (!ok || !context.mounted) return;
                                  await state.deleteChallan(challanNo: ch.challanNo, supplierName: ch.supplierName);
                                  if (context.mounted) AppSnackBar.showInfo(context, message: 'Challan #${ch.challanNo} moved to Trash.');
                                },
                              ),
                            ],
                          ),
                        ];
                      }(),
                      ],
                    ),
            ),
          ),
        ),
        if (_viewMode != 2)
          AppPaginationBar(
            currentPage: safePage,
            totalPages: totalPages,
            totalItems: activeTotal,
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

  Widget _buildItemWiseTable(
    BuildContext context,
    LedgerState state,
    AppPreferences prefs,
    Color accent,
    String cur,
    List<dynamic> items,
    int startIdx,
  ) {
    return ExcelGridTable(
      prefs: prefs,
      emptyMessage: AppStrings.msgNoData,
      columns: const [
        ExcelColumn(label: '#', flex: 4, align: TextAlign.center),
        ExcelColumn(label: AppStrings.colDate, flex: 9),
        ExcelColumn(label: AppStrings.colChallan, flex: 8),
        ExcelColumn(label: AppStrings.colSupplier, flex: 13),
        ExcelColumn(label: AppStrings.colCategory, flex: 8),
        ExcelColumn(label: AppStrings.colProduct, flex: 17),
        ExcelColumn(label: AppStrings.colQty, flex: 6, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colRate, flex: 7, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colAmount, flex: 8, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colPaid, flex: 7, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colDue, flex: 7, align: TextAlign.right),
        ExcelColumn(label: AppStrings.colStatus, flex: 6, align: TextAlign.center),
        ExcelColumn(label: AppStrings.colAction, flex: 7, align: TextAlign.center),
      ],
      rows: () {
        bool sameChallan(dynamic a, dynamic b) {
          final ch = b.challanNo.trim().toLowerCase();
          if (ch.isEmpty) return false;
          return DateParseUtils.dateOnly(a.date) == DateParseUtils.dateOnly(b.date) &&
              a.challanNo.trim().toLowerCase() == ch &&
              a.supplierName.trim().toLowerCase() == b.supplierName.trim().toLowerCase() &&
              a.category.trim().toLowerCase() == b.category.trim().toLowerCase();
        }

        final out = <List<Widget>>[];
        final groupBuf = <dynamic>[];

        for (int idx = 0; idx < items.length; idx++) {
          final m = items[idx];
          final grouped = idx > 0 && sameChallan(items[idx - 1], m);
          groupBuf.add(m);

          out.add([
            Text('${startIdx + idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary(context, prefs))),
            Text(grouped ? '' : DateParseUtils.formatDmy(m.date)),
            grouped
                ? Text('↳', style: TextStyle(color: AppTheme.textSecondary(context, prefs)))
                : Text('#${m.challanNo.isEmpty ? "-" : m.challanNo}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
            Text(grouped ? '' : m.supplierName, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(grouped ? '' : m.category),
            Text(m.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${m.qty}'),
            Text('$cur${m.rate.toStringAsFixed(0)}'),
            Text('$cur${m.amount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs))),
            Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs))),
            Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs))),
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Edit Item',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialFormScreen(existing: m))),
                ),
                IconButton(
                  tooltip: 'Delete Item',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  icon: const Icon(Icons.delete_outline, size: 15, color: AppTheme.dangerRed),
                  onPressed: () async {
                    final ok = await AppConfirmDialog.show(
                      context,
                      title: 'Delete Material?',
                      message: 'Move "${m.productName}" to Trash?',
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
          ]);

          final isGroupEnd = idx == items.length - 1 || !sameChallan(m, items[idx + 1]);
          if (isGroupEnd) {
            final gQty = groupBuf.fold<double>(0.0, (s, x) => s + (x.qty as num).toDouble());
            final gAmt = groupBuf.fold<double>(0.0, (s, x) => s + (x.amount as num).toDouble());
            final gPaid = groupBuf.fold<double>(0.0, (s, x) => s + (x.paidAmount as num).toDouble());
            final gDue = (gAmt - gPaid).clamp(0.0, double.infinity);
            final gStatus = gDue <= 0
                ? AppStrings.statusPaid
                : (gPaid > 0 ? AppStrings.statusPartial : AppStrings.statusUnpaid);
            final chLabel = m.challanNo.trim().isEmpty ? '-' : '#${m.challanNo}';

            out.add([
              Icon(Icons.summarize_outlined, size: 14, color: accent),
              Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
              Text(chLabel, style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
              Text(m.supplierName, style: TextStyle(fontWeight: FontWeight.w700, color: accent)),
              Text('${groupBuf.length} item(s)', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textSecondary(context, prefs))),
              Text('Challan Wise Total', style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
              Text(gQty.toStringAsFixed(gQty == gQty.roundToDouble() ? 0 : 1), style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
              Text('-', style: TextStyle(color: AppTheme.textSecondary(context, prefs))),
              Text('$cur${gAmt.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
              Text('$cur${gPaid.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.successGreen)),
              Text('$cur${gDue.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.dangerRed)),
              AppStatusBadge(status: gStatus, prefs: prefs),
              IconButton(
                tooltip: 'Manage Challan Payment',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: Icon(Icons.payments_outlined, size: 15, color: accent),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChallanDetailsScreen(challanNo: m.challanNo, supplierName: m.supplierName)),
                ),
              ),
            ]);
            groupBuf.clear();
          }
        }
        return out;
      }(),
    );
  }

  Widget _buildStatusTabs(LedgerState state, AppPreferences prefs, Color accent) {
    final allCount = state.challans.length;
    final unpaidCount = state.challans.where((c) => c.status == AppStrings.statusUnpaid).length;
    final partialCount = state.challans.where((c) => c.status == AppStrings.statusPartial).length;
    final paidCount = state.challans.where((c) => c.status == AppStrings.statusPaid).length;

    final tabs = [
      ('All Status', 'All', allCount),
      (AppStrings.statusUnpaid, AppStrings.statusUnpaid, unpaidCount),
      (AppStrings.statusPartial, AppStrings.statusPartial, partialCount),
      (AppStrings.statusPaid, AppStrings.statusPaid, paidCount),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final t in tabs)
            InkWell(
              borderRadius: BorderRadius.circular((prefs.borderRadius - 2).clamp(2, 16)),
              onTap: () => setState(() {
                _statusFilter = t.$1;
                _page = 1;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: _statusFilter == t.$1 ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular((prefs.borderRadius - 2).clamp(2, 16)),
                ),
                child: Text(
                  '${t.$2} (${t.$3})',
                  style: TextStyle(
                    fontSize: AppTheme.scaled(11.5, prefs, context),
                    fontWeight: FontWeight.w700,
                    color: _statusFilter == t.$1 ? AppTheme.contrastText(accent) : AppTheme.textSecondary(context, prefs),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kpiCard(
    BuildContext context,
    AppPreferences prefs, {
    required String label,
    required String value,
    required String sub,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: AppTheme.scaled(10.5, prefs, context), color: AppTheme.textSecondary(context, prefs), fontWeight: FontWeight.w600)),
                Text(value, style: TextStyle(fontSize: AppTheme.scaled(14, prefs, context), fontWeight: FontWeight.w800, color: color)),
                Text(sub, style: TextStyle(fontSize: AppTheme.scaled(10, prefs, context), color: AppTheme.textSecondary(context, prefs))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

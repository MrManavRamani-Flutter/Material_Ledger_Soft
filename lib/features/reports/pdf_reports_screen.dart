import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/date_filter_controls.dart';
import '../../providers/material_state.dart';

/// Advanced PDF Report Builder with editable Header/Footer, Party-wise Challan selector,
/// column/layout toggles, and live preview.
class PdfReportsScreen extends StatefulWidget {
  const PdfReportsScreen({super.key});

  @override
  State<PdfReportsScreen> createState() => _PdfReportsScreenState();
}

class _PdfReportsScreenState extends State<PdfReportsScreen> {
  String _category = AppStrings.catAll;
  String _supplier = 'All Suppliers';
  String _challan = 'All Challans';
  String _product = 'All Products';
  String _status = 'All Status';
  String _sortBy = 'newest';
  DateFilterValue _dateFilter = DateFilterValue.all;

  late TextEditingController _companyCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _subtitleCtrl;
  late TextEditingController _footerCtrl;

  bool _productLedgerFormat = false;
  bool _groupChallan = true;
  bool _showChallanSubtotals = true;
  bool _showPaidDue = true;
  bool _showSummary = true;
  bool _showFooter = true;
  bool _landscape = true;

  @override
  void initState() {
    super.initState();
    final prefs = context.read<LedgerState>().prefs;
    _companyCtrl = TextEditingController(text: prefs.companyName);
    _titleCtrl = TextEditingController(text: 'Material Ledger Statement');
    _subtitleCtrl = TextEditingController(text: '');
    _footerCtrl = TextEditingController(text: prefs.pdfFooterNote);
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    // Party-wise challans dropdown options
    final challanOptions = state.challans
        .where((c) => _supplier == 'All Suppliers' || c.supplierName == _supplier)
        .map((c) => c.challanNo)
        .where((no) => no.trim().isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final safeChallan = challanOptions.contains(_challan) ? _challan : 'All Challans';

    // Available categories for the selected supplier
    final supplierCategories = _supplier == 'All Suppliers'
        ? [AppStrings.catSequence, AppStrings.catBeads, AppStrings.catThread]
        : ({
            ...state.items.where((i) => i.supplierName == _supplier).map((i) => i.category),
            ...state.supplierProducts.where((sp) => sp.supplierName == _supplier).map((sp) => sp.category),
            if (state.supplierPrimaryCategory(_supplier).isNotEmpty) state.supplierPrimaryCategory(_supplier),
          }.toList());
    final safeCategory = (_category == AppStrings.catAll || supplierCategories.contains(_category))
        ? _category
        : AppStrings.catAll;

    final productOptions = state.items
        .where((i) =>
            (_supplier == 'All Suppliers' || i.supplierName == _supplier) &&
            (safeCategory == AppStrings.catAll || i.category == safeCategory))
        .map((i) => i.productName.trim().toUpperCase())
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final safeProduct = productOptions.contains(_product) ? _product : 'All Products';

    final filtered = state.items.where((i) {
      if (safeCategory != AppStrings.catAll && i.category != safeCategory) return false;
      if (_supplier != 'All Suppliers' && i.supplierName != _supplier) return false;
      if (safeChallan != 'All Challans' && i.challanNo.trim() != safeChallan) return false;
      if (safeProduct != 'All Products' && i.productName.trim().toUpperCase() != safeProduct) return false;
      if (_status != 'All Status' && i.paymentStatus != _status) return false;
      if (!_dateFilter.matches(i.date)) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        switch (_sortBy) {
          case 'oldest':
            return DateParseUtils.dateOnly(a.date).compareTo(DateParseUtils.dateOnly(b.date));
          case 'challan_asc':
            return a.challanNo.trim().toLowerCase().compareTo(b.challanNo.trim().toLowerCase());
          case 'product_asc':
            return a.productName.trim().toLowerCase().compareTo(b.productName.trim().toLowerCase());
          case 'supplier_asc':
            return a.supplierName.trim().toLowerCase().compareTo(b.supplierName.trim().toLowerCase());
          case 'amount_desc':
            return b.amount.compareTo(a.amount);
          case 'newest':
          default:
            final dc = DateParseUtils.dateOnly(b.date).compareTo(DateParseUtils.dateOnly(a.date));
            if (dc != 0) return dc;
            final cc = a.challanNo.trim().toLowerCase().compareTo(b.challanNo.trim().toLowerCase());
            if (cc != 0) return cc;
            final sc = a.supplierName.trim().toLowerCase().compareTo(b.supplierName.trim().toLowerCase());
            if (sc != 0) return sc;
            return (a.id ?? 0).compareTo(b.id ?? 0);
        }
      });

    final autoSubtitle = _subtitleCtrl.text.trim().isNotEmpty
        ? _subtitleCtrl.text.trim()
        : [
            _supplier,
            if (safeChallan != 'All Challans') 'Challan #$safeChallan',
            if (safeProduct != 'All Products') safeProduct,
            _status,
            _dateFilter.label(),
          ].join(' • ');

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        if (filtered.isNotEmpty)
          AppShortcuts.action(
            prefs,
            ShortcutAction.pdfPreview,
            () => MaterialPdfService.openPreviewDialog(
              context,
              title: _titleCtrl.text,
              subtitle: autoSubtitle,
              items: filtered,
              prefs: prefs,
              productLedger: _productLedgerFormat,
              partyName: _supplier,
            ),
          ),
      ]),
      child: Row(
      children: [
        // Left Filter & Customization Panel
        Container(
          width: AppTheme.isCompactScreen(context) ? 270 : 330,
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(right: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.picture_as_pdf_rounded, size: 18, color: accent),
                    const SizedBox(width: 8),
                    Text('PDF Report Builder', style: TextStyle(fontSize: AppTheme.scaled(15, prefs, context), fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 14),
                Text('Report Format', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w700, color: accent)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Challan')),
                    ButtonSegment(value: true, label: Text('Product Ledger')),
                  ],
                  selected: {_productLedgerFormat},
                  onSelectionChanged: (v) => setState(() {
                    _productLedgerFormat = v.first;
                    _landscape = !_productLedgerFormat;
                  }),
                ),
                const SizedBox(height: 14),
                Text('Filters', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w700, color: accent)),
                const SizedBox(height: 8),
                AppDropdown<String>(
                  label: AppStrings.colSupplier,
                  value: state.suppliers.any((s) => s.name == _supplier) ? _supplier : 'All Suppliers',
                  prefs: prefs,
                  items: [
                    const DropdownMenuItem(value: 'All Suppliers', child: Text('All Suppliers')),
                    ...state.suppliers.map((s) => DropdownMenuItem(value: s.name, child: Text(s.name))),
                  ],
                  onChanged: (v) => setState(() {
                    _supplier = v ?? 'All Suppliers';
                    _challan = 'All Challans';
                    _product = 'All Products';
                  }),
                ),
                const SizedBox(height: 10),
                AppDropdown<String>(
                  label: 'Challan No (Party-wise)',
                  value: safeChallan,
                  prefs: prefs,
                  items: [
                    const DropdownMenuItem(value: 'All Challans', child: Text('All Challans')),
                    ...challanOptions.map((c) => DropdownMenuItem(value: c, child: Text('Challan #$c'))),
                  ],
                  onChanged: (v) => setState(() => _challan = v ?? 'All Challans'),
                ),
                const SizedBox(height: 10),
                AppDropdown<String>(
                  label: 'Product Name',
                  value: safeProduct,
                  prefs: prefs,
                  items: [
                    const DropdownMenuItem(value: 'All Products', child: Text('All Products')),
                    ...productOptions.map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setState(() => _product = v ?? 'All Products'),
                ),
                const SizedBox(height: 10),
                AppDropdown<String>(
                  label: AppStrings.colCategory,
                  value: safeCategory,
                  prefs: prefs,
                  items: [
                    const DropdownMenuItem(value: AppStrings.catAll, child: Text('All Categories')),
                    ...supplierCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) => setState(() {
                    _category = v ?? AppStrings.catAll;
                    _product = 'All Products';
                  }),
                ),
                const SizedBox(height: 10),
                AppDropdown<String>(
                  label: AppStrings.colStatus,
                  value: _status,
                  prefs: prefs,
                  items: const [
                    DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                    DropdownMenuItem(value: AppStrings.statusUnpaid, child: Text(AppStrings.statusUnpaid)),
                    DropdownMenuItem(value: AppStrings.statusPartial, child: Text(AppStrings.statusPartial)),
                    DropdownMenuItem(value: AppStrings.statusPaid, child: Text(AppStrings.statusPaid)),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'All Status'),
                ),
                const SizedBox(height: 10),
                AppDropdown<String>(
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
                  ],
                  onChanged: (v) => setState(() => _sortBy = v ?? 'newest'),
                ),
                const SizedBox(height: 10),
                DateFilterControls(
                  value: _dateFilter,
                  prefs: prefs,
                  compact: true,
                  onChanged: (v) => setState(() => _dateFilter = v),
                ),
                const Divider(height: 24),
                Text('Editable Header & Footer', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w700, color: accent)),
                const SizedBox(height: 8),
                AppTextField(label: 'Company / Header Name', controller: _companyCtrl, prefs: prefs, onChanged: (_) => setState(() {})),
                const SizedBox(height: 8),
                AppTextField(label: 'Report Title', controller: _titleCtrl, prefs: prefs, onChanged: (_) => setState(() {})),
                const SizedBox(height: 8),
                AppTextField(label: 'Custom Subtitle (optional)', controller: _subtitleCtrl, prefs: prefs, hintText: 'Auto from filters', onChanged: (_) => setState(() {})),
                const SizedBox(height: 8),
                AppTextField(label: 'PDF Footer Note', controller: _footerCtrl, prefs: prefs, onChanged: (_) => setState(() {})),
                const Divider(height: 24),
                Text('Layout & Data Options', style: TextStyle(fontSize: AppTheme.scaled(11.5, prefs, context), fontWeight: FontWeight.w700, color: accent)),
                const SizedBox(height: 4),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Group Same Challan'),
                  value: _groupChallan,
                  onChanged: (v) => setState(() => _groupChallan = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Challan-wise Subtotals'),
                  value: _showChallanSubtotals,
                  onChanged: (v) => setState(() => _showChallanSubtotals = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Paid & Status'),
                  value: _showPaidDue,
                  onChanged: (v) => setState(() => _showPaidDue = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Header Totals'),
                  value: _showSummary,
                  onChanged: (v) => setState(() => _showSummary = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Footer Note'),
                  value: _showFooter,
                  onChanged: (v) => setState(() => _showFooter = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Landscape Orientation'),
                  value: _landscape,
                  onChanged: (v) => setState(() => _landscape = v),
                ),
                const SizedBox(height: 8),
                Text('Matching Items: ${filtered.length}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => setState(() {
                    _category = AppStrings.catAll;
                    _supplier = 'All Suppliers';
                    _challan = 'All Challans';
                    _product = 'All Products';
                    _status = 'All Status';
                    _sortBy = 'newest';
                    _dateFilter = DateFilterValue.all;
                    _companyCtrl.text = prefs.companyName;
                    _titleCtrl.text = 'Material Ledger Statement';
                    _subtitleCtrl.clear();
                    _footerCtrl.text = prefs.pdfFooterNote;
                  }),
                  child: const Text(AppStrings.btnResetFilters),
                ),
              ],
            ),
          ),
        ),
        // Live PDF Preview Pane with Margin
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              child: PdfPreview(
                key: ValueKey(
                  '$_productLedgerFormat|$_supplier|$safeChallan|$safeProduct|$safeCategory|$_status|$_sortBy|'
                  '${_dateFilter.cacheKey()}|'
                  '${_companyCtrl.text}|${_titleCtrl.text}|${_subtitleCtrl.text}|${_footerCtrl.text}|'
                  '$_groupChallan|$_showChallanSubtotals|$_showPaidDue|$_showSummary|$_showFooter|$_landscape|'
                  '${filtered.length}|${filtered.fold<double>(0.0, (s, i) => s + i.amount).toStringAsFixed(2)}',
                ),
                canChangeOrientation: false,
                canChangePageFormat: false,
                build: (_) => _productLedgerFormat
                    ? MaterialPdfService.buildProductLedgerPdf(
                        partyName: _supplier,
                        subtitle: autoSubtitle,
                        items: filtered,
                        prefs: prefs,
                        companyNameOverride: _companyCtrl.text,
                        footerOverride: _footerCtrl.text,
                        showFooter: _showFooter,
                        landscape: _landscape,
                      )
                    : MaterialPdfService.buildMaterialReportPdf(
                        title: _titleCtrl.text,
                        subtitle: autoSubtitle,
                        items: filtered,
                        prefs: prefs,
                        companyNameOverride: _companyCtrl.text,
                        footerOverride: _footerCtrl.text,
                        groupSameChallan: _groupChallan,
                        showChallanSubtotals: _showChallanSubtotals,
                        showPaidDue: _showPaidDue,
                        showSummary: _showSummary,
                        showFooter: _showFooter,
                        landscape: _landscape,
                      ),
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }
}

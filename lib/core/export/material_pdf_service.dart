import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../constants/app_strings.dart';
import '../theme/app_theme.dart';
import '../utils/category_specs.dart';
import '../utils/date_parse_utils.dart';
import '../widgets/product_ledger_view.dart';

/// Modern Material Ledger PDF generator with branded header, company details,
/// KPI summary strip, grouped challan rows, status badges, and page-numbered footer.
abstract final class MaterialPdfService {
  static String _safe(String text) =>
      text.replaceAll('₹', 'Rs. ').replaceAll(RegExp(r'[^\x20-\x7E]'), ' ').trim();

  static String _amt(double v) => 'Rs. ${NumberFormat('#,##,##0.00').format(v)}';

  static bool _isSameChallanGroup(MaterialEntry prev, MaterialEntry curr) {
    final ch = curr.challanNo.trim().toLowerCase();
    if (ch.isEmpty) return false;
    return DateParseUtils.dateOnly(prev.date) == DateParseUtils.dateOnly(curr.date) &&
        prev.challanNo.trim().toLowerCase() == ch &&
        prev.supplierName.trim().toLowerCase() == curr.supplierName.trim().toLowerCase() &&
        prev.category.trim().toLowerCase() == curr.category.trim().toLowerCase();
  }

  static PdfColor _tint(PdfColor base, double factor) {
    return PdfColor(
      base.red + (1.0 - base.red) * factor,
      base.green + (1.0 - base.green) * factor,
      base.blue + (1.0 - base.blue) * factor,
    );
  }

  static Future<Uint8List> buildMaterialReportPdf({
    required String title,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
    String? companyNameOverride,
    String? footerOverride,
    bool groupSameChallan = true,
    bool showChallanSubtotals = true,
    bool showPaidDue = true,
    bool showSummary = true,
    bool showFooter = true,
    bool landscape = true,
  }) async {
    final doc = pw.Document();
    final total = items.fold<double>(0.0, (s, i) => s + i.amount);
    final paid = items.fold<double>(0.0, (s, i) => s + i.paidAmount);
    final due = (total - paid).clamp(0.0, double.infinity);

    final accentFlutter = AppTheme.parseColor(prefs.accentColorHex);
    final accentPdf = PdfColor.fromInt(accentFlutter.toARGB32());
    final accentSoft = _tint(accentPdf, 0.90);
    final headerTextColor = accentFlutter.computeLuminance() > 0.55 ? PdfColors.black : PdfColors.white;

    final companyText = (companyNameOverride != null && companyNameOverride.trim().isNotEmpty)
        ? companyNameOverride.trim()
        : prefs.companyName;
    final footerText = (footerOverride != null && footerOverride.trim().isNotEmpty)
        ? footerOverride.trim()
        : (prefs.pdfFooterNote.trim().isNotEmpty ? prefs.pdfFooterNote.trim() : 'Material Ledger • System Generated Statement');

    final contactParts = [
      if (prefs.companyPhone.trim().isNotEmpty) 'Ph: ${_safe(prefs.companyPhone)}',
      if (prefs.companyGst.trim().isNotEmpty) 'GSTIN: ${_safe(prefs.companyGst)}',
      if (prefs.companyAddress.trim().isNotEmpty) _safe(prefs.companyAddress),
    ];

    final generatedStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 22, 24, 22),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.7)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                showFooter ? _safe(footerText) : '',
                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
              ),
            ],
          ),
        ),
        build: (_) => [
          // Modern Branded Header Card
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: accentSoft,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: accentPdf, width: 1.0),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        _safe(companyText),
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                      ),
                      if (contactParts.isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          contactParts.join('  |  '),
                          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                        ),
                      ],
                      pw.SizedBox(height: 5),
                      if (title.trim().isNotEmpty)
                        pw.Text(
                          _safe(title),
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: accentPdf),
                        ),
                      if (subtitle.trim().isNotEmpty)
                        pw.Text(
                          _safe(subtitle),
                          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800),
                        ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: pw.BoxDecoration(
                        color: accentPdf,
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Text(
                        'MATERIAL LEDGER',
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Generated: $generatedStr',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (showSummary) ...[
            pw.SizedBox(height: 10),
            pw.Row(
              children: [
                _pdfKpiBox('Total Entries', '${items.length} items', PdfColors.grey800),
                pw.SizedBox(width: 8),
                _pdfKpiBox('Total Amount', _amt(total), accentPdf),
                if (showPaidDue) ...[
                  pw.SizedBox(width: 8),
                  _pdfKpiBox('Total Paid', _amt(paid), PdfColors.green800),
                  pw.SizedBox(width: 8),
                  _pdfKpiBox('Balance Due', _amt(due), PdfColors.red700),
                ],
              ],
            ),
          ],
          pw.SizedBox(height: 10),
          // Modern Styled Data Table
          () {
            final showSpecs = items.any((m) => m.mm > 0 || m.mtr > 0 || m.itemType.isNotEmpty);
            final widths = <int, pw.TableColumnWidth>{
              0: const pw.FlexColumnWidth(0.5),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(0.9),
              3: const pw.FlexColumnWidth(1.7),
              4: const pw.FlexColumnWidth(1.0),
              5: const pw.FlexColumnWidth(2.4),
              if (showSpecs) 6: const pw.FlexColumnWidth(1.3),
              if (showSpecs) 7: const pw.FlexColumnWidth(0.7) else 6: const pw.FlexColumnWidth(0.7),
              if (showSpecs) 8: const pw.FlexColumnWidth(1.1) else 7: const pw.FlexColumnWidth(1.1),
              if (showSpecs) 9: const pw.FlexColumnWidth(1.2) else 8: const pw.FlexColumnWidth(1.2),
              if (showPaidDue) (showSpecs ? 10 : 9): const pw.FlexColumnWidth(1.1),
              if (showPaidDue) (showSpecs ? 11 : 10): const pw.FlexColumnWidth(0.9),
            };
            return pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
              columnWidths: widths,
              children: [
                // Header Row
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: accentPdf),
                  children: [
                    _hdrCell('#', headerTextColor, pw.TextAlign.center),
                    _hdrCell('Date', headerTextColor),
                    _hdrCell('Challan', headerTextColor),
                    _hdrCell('Supplier', headerTextColor),
                    _hdrCell('Category', headerTextColor),
                    _hdrCell('Product', headerTextColor),
                    if (showSpecs) _hdrCell('Specs', headerTextColor),
                    _hdrCell('Qty', headerTextColor, pw.TextAlign.right),
                    _hdrCell('Rate', headerTextColor, pw.TextAlign.right),
                    _hdrCell('Amount', headerTextColor, pw.TextAlign.right),
                    if (showPaidDue) _hdrCell('Paid', headerTextColor, pw.TextAlign.right),
                    if (showPaidDue) _hdrCell('Status', headerTextColor, pw.TextAlign.center),
                  ],
                ),
                // Data Rows + Challan-wise Subtotals
                ...() {
                  final tableRows = <pw.TableRow>[];
                  final groupBuffer = <MaterialEntry>[];

                  for (int i = 0; i < items.length; i++) {
                    final m = items[i];
                    final grouped = groupSameChallan && i > 0 && _isSameChallanGroup(items[i - 1], m);
                    groupBuffer.add(m);

                    final specs = [
                      if (m.mm > 0) '${m.mm}mm',
                      if (m.mtr > 0) '${m.mtr}m',
                      if (m.itemType.isNotEmpty) _safe(m.itemType),
                    ].join(' | ');
                    final statusColor = m.paymentStatus == AppStrings.statusPaid
                        ? PdfColors.green800
                        : (m.paymentStatus == AppStrings.statusPartial ? PdfColors.orange800 : PdfColors.red700);
                    tableRows.add(
                      pw.TableRow(
                        decoration: pw.BoxDecoration(
                          color: i.isEven ? PdfColors.white : PdfColors.grey100,
                        ),
                        children: [
                          _cell('${i + 1}', align: pw.TextAlign.center, color: PdfColors.grey700),
                          _cell(grouped ? '' : DateParseUtils.formatDmy(m.date)),
                          _cell(grouped ? '->' : _safe(m.challanNo.isEmpty ? '-' : m.challanNo), bold: !grouped, color: grouped ? PdfColors.grey500 : accentPdf),
                          _cell(grouped ? '' : _safe(m.supplierName), bold: true),
                          _cell(grouped ? '' : _safe(m.category)),
                          _cell(_safe(m.productName), bold: true),
                          if (showSpecs) _cell(specs.isEmpty ? '-' : specs, color: PdfColors.grey700),
                          _cell(m.qty.toStringAsFixed(m.qty == m.qty.roundToDouble() ? 0 : 2), align: pw.TextAlign.right),
                          _cell(_amt(m.rate), align: pw.TextAlign.right),
                          _cell(_amt(m.amount), align: pw.TextAlign.right, bold: true),
                          if (showPaidDue)
                            _cell(
                              (groupSameChallan && showChallanSubtotals) ? '-' : _amt(m.paidAmount),
                              align: (groupSameChallan && showChallanSubtotals) ? pw.TextAlign.center : pw.TextAlign.right,
                              color: (groupSameChallan && showChallanSubtotals) ? PdfColors.grey500 : PdfColors.green800,
                            ),
                          if (showPaidDue)
                            _cell(
                              (groupSameChallan && showChallanSubtotals) ? '-' : _safe(m.paymentStatus),
                              align: pw.TextAlign.center,
                              bold: !(groupSameChallan && showChallanSubtotals),
                              color: (groupSameChallan && showChallanSubtotals) ? PdfColors.grey500 : statusColor,
                            ),
                        ],
                      ),
                    );

                    final isGroupEnd = i == items.length - 1 || !_isSameChallanGroup(m, items[i + 1]);
                    if (isGroupEnd) {
                      if (showChallanSubtotals && groupSameChallan) {
                        final gQty = groupBuffer.fold<double>(0.0, (s, x) => s + x.qty);
                        final gAmt = groupBuffer.fold<double>(0.0, (s, x) => s + x.amount);
                        final gPaid = groupBuffer.fold<double>(0.0, (s, x) => s + x.paidAmount);
                        final gDue = (gAmt - gPaid).clamp(0.0, double.infinity);
                        final chLabel = m.challanNo.trim().isEmpty ? '-' : '#${_safe(m.challanNo)}';
                        tableRows.add(
                          pw.TableRow(
                            decoration: pw.BoxDecoration(color: accentSoft),
                            children: [
                              _cell('', color: accentPdf),
                              _cell('', color: accentPdf),
                              _cell(chLabel, bold: true, color: accentPdf),
                              _cell('Challan Subtotal', bold: true, color: accentPdf),
                              _cell('${groupBuffer.length} item(s)', bold: true, color: PdfColors.grey700),
                              _cell(_safe(m.supplierName), bold: true, color: PdfColors.grey800),
                              if (showSpecs) _cell(''),
                              _cell(gQty.toStringAsFixed(gQty == gQty.roundToDouble() ? 0 : 2), align: pw.TextAlign.right, bold: true, color: accentPdf),
                              _cell('-', align: pw.TextAlign.right, color: PdfColors.grey600),
                              _cell(_amt(gAmt), align: pw.TextAlign.right, bold: true, color: accentPdf),
                              if (showPaidDue) _cell(_amt(gPaid), align: pw.TextAlign.right, bold: true, color: PdfColors.green800),
                              if (showPaidDue)
                                _cell(
                                  gDue <= 0 ? 'Paid' : 'Due: ${_amt(gDue)}',
                                  align: pw.TextAlign.center,
                                  bold: true,
                                  color: gDue <= 0 ? PdfColors.green800 : PdfColors.red700,
                                ),
                            ],
                          ),
                        );
                      }
                      groupBuffer.clear();
                    }
                  }

                  // Grand Total Row
                  if (items.isNotEmpty) {
                    final totalQty = items.fold<double>(0.0, (s, x) => s + x.qty);
                    tableRows.add(
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                        children: [
                          _cell(''),
                          _cell(''),
                          _cell('TOTAL', bold: true, color: PdfColors.black),
                          _cell('Grand Total', bold: true, color: PdfColors.black),
                          _cell('${items.length} item(s)', bold: true, color: PdfColors.grey800),
                          _cell(''),
                          if (showSpecs) _cell(''),
                          _cell(totalQty.toStringAsFixed(totalQty == totalQty.roundToDouble() ? 0 : 2), align: pw.TextAlign.right, bold: true, color: PdfColors.black),
                          _cell('', align: pw.TextAlign.right),
                          _cell(_amt(total), align: pw.TextAlign.right, bold: true, color: PdfColors.black),
                          if (showPaidDue) _cell(_amt(paid), align: pw.TextAlign.right, bold: true, color: PdfColors.green800),
                          if (showPaidDue)
                            _cell(
                              due <= 0 ? 'Paid' : 'Due: ${_amt(due)}',
                              align: pw.TextAlign.center,
                              bold: true,
                              color: due <= 0 ? PdfColors.green800 : PdfColors.red700,
                            ),
                        ],
                      ),
                    );
                  }

                  return tableRows;
                }(),
              ],
            );
          }(),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _pdfKpiBox(String label, String value, PdfColor color) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey50,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
            pw.SizedBox(height: 2),
            pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _hdrCell(String text, PdfColor color, [pw.TextAlign align = pw.TextAlign.left]) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: color),
      ),
    );
  }

  static pw.Widget _cell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
    PdfColor color = PdfColors.grey900,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.8,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  static Future<void> openPreviewDialog(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
    bool productLedger = false,
    String partyName = 'All Suppliers',
  }) async {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 920,
          height: 680,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.picture_as_pdf_rounded, color: accent),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                    IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: PdfPreview(
                  key: ValueKey('$title|$subtitle|$productLedger|$partyName|${items.length}|${items.fold<double>(0.0, (s, i) => s + i.amount).toStringAsFixed(2)}'),
                  canChangeOrientation: false,
                  canChangePageFormat: false,
                  build: (_) => productLedger
                      ? buildProductLedgerPdf(
                          partyName: partyName,
                          subtitle: subtitle,
                          items: items,
                          prefs: prefs,
                        )
                      : buildMaterialReportPdf(
                          title: title,
                          subtitle: subtitle,
                          items: items,
                          prefs: prefs,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Printed Product-wise Grouped Ledger PDF matching the classic Ledger format:
  /// Header (Company + LEDGER + M/s. Party) -> Product Name -> Date | CH NO. | Qty | Rate | Amount -> Product Total -> Group Total.
  static Future<Uint8List> buildProductLedgerPdf({
    required String partyName,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
    String? companyNameOverride,
    String? footerOverride,
    bool showFooter = true,
    bool landscape = false,
  }) async {
    final doc = pw.Document();
    final grouped = ProductLedgerView.groupByProduct(items);
    final grandQty = items.fold<double>(0.0, (s, i) => s + i.qty);
    final grandAmt = items.fold<double>(0.0, (s, i) => s + i.amount);

    final qtyFmt = NumberFormat('#,##,##0.000');
    final amtFmt = NumberFormat('#,##,##0.00');
    final dateFmt = DateFormat('dd/MM/yyyy');

    final companyText = (companyNameOverride != null && companyNameOverride.trim().isNotEmpty)
        ? companyNameOverride.trim()
        : prefs.companyName;
    final footerText = (footerOverride != null && footerOverride.trim().isNotEmpty)
        ? footerOverride.trim()
        : (prefs.pdfFooterNote.trim().isNotEmpty ? prefs.pdfFooterNote.trim() : 'Material Ledger • Product Ledger');

    final contactParts = [
      if (prefs.companyAddress.trim().isNotEmpty) _safe(prefs.companyAddress),
      if (prefs.companyPhone.trim().isNotEmpty) 'Ph: ${_safe(prefs.companyPhone)}',
      if (prefs.companyGst.trim().isNotEmpty) 'GSTIN: ${_safe(prefs.companyGst)}',
    ];

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(
          color: PdfColors.grey200,
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.black, width: 1.0),
            bottom: pw.BorderSide(color: PdfColors.black, width: 1.0),
          ),
        ),
        children: [
          _ledgerCell('Product Name', bold: true, size: 8.5),
          _ledgerCell('DATE', bold: true, size: 8.5),
          _ledgerCell('CH NO.', bold: true, size: 8.5),
          _ledgerCell('Qty', bold: true, size: 8.5, align: pw.TextAlign.right),
          _ledgerCell('Rate', bold: true, size: 8.5, align: pw.TextAlign.right),
          _ledgerCell('Amount', bold: true, size: 8.5, align: pw.TextAlign.right),
        ],
      ),
    ];

    for (final entry in grouped.entries) {
      final prodName = entry.key;
      final prodItems = entry.value;
      final prodQty = prodItems.fold<double>(0.0, (s, i) => s + i.qty);
      final prodAmt = prodItems.fold<double>(0.0, (s, i) => s + i.amount);

      tableRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey100,
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.black, width: 0.9),
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
            ),
          ),
          children: [
            _ledgerCell(_safe(prodName), bold: true, size: 8.5),
            _ledgerCell(''),
            _ledgerCell(''),
            _ledgerCell(''),
            _ledgerCell(''),
            _ledgerCell(''),
          ],
        ),
      );

      for (final item in prodItems) {
        tableRows.add(
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.4)),
            ),
            children: [
              _ledgerCell(''),
              _ledgerCell(dateFmt.format(item.date), size: 8),
              _ledgerCell(_safe(item.challanNo.trim().isEmpty ? '-' : item.challanNo.trim()), size: 8),
              _ledgerCell(qtyFmt.format(item.qty), size: 8, align: pw.TextAlign.right),
              _ledgerCell(CategorySpecs.formatRate(item.rate), size: 8, align: pw.TextAlign.right),
              _ledgerCell(amtFmt.format(item.amount), size: 8, align: pw.TextAlign.right),
            ],
          ),
        );
      }

      tableRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.black, width: 0.8),
              bottom: pw.BorderSide(color: PdfColors.black, width: 0.9),
            ),
          ),
          children: [
            _ledgerCell(''),
            _ledgerCell(''),
            _ledgerCell('Product Total', bold: true, size: 8.5),
            _ledgerCell(qtyFmt.format(prodQty), bold: true, size: 8.5, align: pw.TextAlign.right),
            _ledgerCell(''),
            _ledgerCell(amtFmt.format(prodAmt), bold: true, size: 8.5, align: pw.TextAlign.right),
          ],
        ),
      );
    }

    if (items.isNotEmpty) {
      tableRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey200,
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.black, width: 1.2),
              bottom: pw.BorderSide(color: PdfColors.black, width: 1.2),
            ),
          ),
          children: [
            _ledgerCell(''),
            _ledgerCell(''),
            _ledgerCell('Group Total', bold: true, size: 9),
            _ledgerCell(qtyFmt.format(grandQty), bold: true, size: 9, align: pw.TextAlign.right),
            _ledgerCell(''),
            _ledgerCell(amtFmt.format(grandAmt), bold: true, size: 9, align: pw.TextAlign.right),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 20),
        header: (_) => pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.0),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          _safe(companyText).toUpperCase(),
                          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                        if (contactParts.isNotEmpty) ...[
                          pw.SizedBox(height: 2),
                          pw.Text(contactParts.join('  |  '), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800)),
                        ],
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('LEDGER', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                      if (subtitle.trim().isNotEmpty)
                        pw.Text(_safe(subtitle), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'M/s. : ${_safe(partyName.trim().isEmpty ? 'All Suppliers' : partyName)}',
                style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(showFooter ? _safe(footerText) : '', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
              pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ),
        build: (_) => [
          pw.Table(
            border: const pw.TableBorder(
              left: pw.BorderSide(color: PdfColors.black, width: 1.0),
              right: pw.BorderSide(color: PdfColors.black, width: 1.0),
              bottom: pw.BorderSide(color: PdfColors.black, width: 1.0),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(24),
              1: pw.FlexColumnWidth(14),
              2: pw.FlexColumnWidth(14),
              3: pw.FlexColumnWidth(16),
              4: pw.FlexColumnWidth(14),
              5: pw.FlexColumnWidth(18),
            },
            children: tableRows,
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _ledgerCell(
    String text, {
    bool bold = false,
    double size = 8,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: size,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: PdfColors.black,
        ),
      ),
    );
  }
}

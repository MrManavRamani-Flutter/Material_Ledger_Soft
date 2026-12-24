import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../theme/app_theme.dart';
import '../utils/date_parse_utils.dart';

/// ASCII-safe customizable PDF generator and in-app PDF Preview launcher for Material Ledger.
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

  static Future<Uint8List> buildMaterialReportPdf({
    required String title,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
    String? companyNameOverride,
    String? footerOverride,
    bool groupSameChallan = true,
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
    final headerTextColor = accentFlutter.computeLuminance() > 0.55 ? PdfColors.black : PdfColors.white;

    final companyText = (companyNameOverride != null && companyNameOverride.trim().isNotEmpty)
        ? companyNameOverride.trim()
        : prefs.companyName;
    final footerText = footerOverride ?? prefs.pdfFooterNote;

    final headers = <String>[
      '#',
      'Date',
      'Challan',
      'Supplier',
      'Category',
      'Product',
      'Qty',
      'Rate',
      'Amount',
      if (showPaidDue) 'Paid',
      if (showPaidDue) 'Status',
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(_safe(companyText), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  if (title.trim().isNotEmpty)
                    pw.Text(_safe(title), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: accentPdf)),
                  if (subtitle.trim().isNotEmpty)
                    pw.Text(_safe(subtitle), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
              if (showSummary)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Total: ${_amt(total)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    if (showPaidDue)
                      pw.Text('Paid: ${_amt(paid)}  |  Due: ${_amt(due)}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
            headerDecoration: pw.BoxDecoration(color: accentPdf),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: headers,
            data: [
              for (int i = 0; i < items.length; i++)
                () {
                  final m = items[i];
                  final grouped = groupSameChallan && i > 0 && _isSameChallanGroup(items[i - 1], m);
                  return [
                    '${i + 1}',
                    grouped ? '' : DateParseUtils.formatDmy(m.date),
                    grouped ? '' : _safe(m.challanNo.isEmpty ? '-' : m.challanNo),
                    grouped ? '' : _safe(m.supplierName),
                    grouped ? '' : _safe(m.category),
                    _safe(m.productName),
                    m.qty.toStringAsFixed(m.qty == m.qty.roundToDouble() ? 0 : 2),
                    _amt(m.rate),
                    _amt(m.amount),
                    if (showPaidDue) _amt(m.paidAmount),
                    if (showPaidDue) _safe(m.paymentStatus),
                  ];
                }(),
            ],
          ),
          if (showFooter && footerText.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(_safe(footerText), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          ],
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> openPreviewDialog(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
  }) async {
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 900,
          height: 660,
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
                  canChangeOrientation: false,
                  canChangePageFormat: false,
                  build: (_) => buildMaterialReportPdf(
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
}

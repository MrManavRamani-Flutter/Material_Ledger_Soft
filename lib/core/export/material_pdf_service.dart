import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../utils/date_parse_utils.dart';

/// ASCII-safe PDF generator and in-app PDF Preview launcher for Material Ledger.
abstract final class MaterialPdfService {
  static String _safe(String text) =>
      text.replaceAll('₹', 'Rs. ').replaceAll(RegExp(r'[^\x20-\x7E]'), ' ').trim();

  static String _amt(double v) => 'Rs. ${NumberFormat('#,##,##0.00').format(v)}';

  static Future<Uint8List> buildMaterialReportPdf({
    required String title,
    required String subtitle,
    required List<MaterialEntry> items,
    required AppPreferences prefs,
  }) async {
    final doc = pw.Document();
    final total = items.fold<double>(0.0, (s, i) => s + i.amount);
    final paid = items.fold<double>(0.0, (s, i) => s + i.paidAmount);
    final due = (total - paid).clamp(0.0, double.infinity);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(_safe(prefs.companyName), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text(_safe(title), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                  pw.Text(_safe(subtitle), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Total: ${_amt(total)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Paid: ${_amt(paid)}  |  Due: ${_amt(due)}', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.teal800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: const ['#', 'Date', 'Challan', 'Supplier', 'Category', 'Product', 'Qty', 'Rate', 'Amount', 'Paid', 'Status'],
            data: [
              for (int i = 0; i < items.length; i++)
                [
                  '${i + 1}',
                  DateParseUtils.formatDmy(items[i].date),
                  _safe(items[i].challanNo.isEmpty ? '-' : items[i].challanNo),
                  _safe(items[i].supplierName),
                  _safe(items[i].category),
                  _safe(items[i].productName),
                  items[i].qty.toStringAsFixed(items[i].qty == items[i].qty.roundToDouble() ? 0 : 2),
                  _amt(items[i].rate),
                  _amt(items[i].amount),
                  _amt(items[i].paidAmount),
                  _safe(items[i].paymentStatus),
                ],
            ],
          ),
          if (prefs.pdfFooterNote.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text(_safe(prefs.pdfFooterNote), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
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
                    const Icon(Icons.picture_as_pdf_rounded, color: Colors.teal),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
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


import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/challan_summary.dart';
import '../../models/material_entry.dart';
import '../constants/app_strings.dart';
import '../utils/date_parse_utils.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/product_ledger_view.dart';

/// Excel exporter for Challan Register and Product Ledger views.
abstract final class MaterialExcelService {
  static Future<void> exportChallansOrLedger(
    BuildContext context, {
    required List<ChallanSummary> challans,
    required List<MaterialEntry> items,
    required bool productLedger,
  }) async {
    final book = xl.Excel.createExcel();
    if (productLedger) {
      book.rename('Sheet1', 'Product Ledger');
      final sheet = book['Product Ledger'];
      sheet.appendRow([
        xl.TextCellValue('Product Name'),
        xl.TextCellValue('DATE'),
        xl.TextCellValue('CH NO.'),
        xl.TextCellValue('Qty'),
        xl.TextCellValue('Rate'),
        xl.TextCellValue('Amount'),
      ]);
      final grouped = ProductLedgerView.groupByProduct(items);
      for (final entry in grouped.entries) {
        sheet.appendRow([xl.TextCellValue(entry.key)]);
        double pQty = 0;
        double pAmt = 0;
        for (final it in entry.value) {
          pQty += it.qty;
          pAmt += it.amount;
          sheet.appendRow([
            xl.TextCellValue(''),
            xl.TextCellValue(DateParseUtils.formatDmy(it.date)),
            xl.TextCellValue(it.challanNo),
            xl.DoubleCellValue(it.qty),
            xl.DoubleCellValue(it.rate),
            xl.DoubleCellValue(it.amount),
          ]);
        }
        sheet.appendRow([
          xl.TextCellValue(''),
          xl.TextCellValue(''),
          xl.TextCellValue('Product Total'),
          xl.DoubleCellValue(pQty),
          xl.TextCellValue(''),
          xl.DoubleCellValue(pAmt),
        ]);
      }
      sheet.appendRow([
        xl.TextCellValue(''),
        xl.TextCellValue(''),
        xl.TextCellValue('Group Total'),
        xl.DoubleCellValue(items.fold<double>(0.0, (s, i) => s + i.qty)),
        xl.TextCellValue(''),
        xl.DoubleCellValue(items.fold<double>(0.0, (s, i) => s + i.amount)),
      ]);
    } else {
      book.rename('Sheet1', 'Challans');
      final sheet = book['Challans'];
      sheet.appendRow([
        xl.TextCellValue(AppStrings.colDate),
        xl.TextCellValue(AppStrings.colChallan),
        xl.TextCellValue(AppStrings.colSupplier),
        xl.TextCellValue(AppStrings.colCategory),
        xl.TextCellValue('Items'),
        xl.TextCellValue('Products'),
        xl.TextCellValue(AppStrings.colAmount),
        xl.TextCellValue(AppStrings.colPaid),
        xl.TextCellValue(AppStrings.colDue),
        xl.TextCellValue(AppStrings.colStatus),
      ]);
      for (final ch in challans) {
        sheet.appendRow([
          xl.TextCellValue(DateParseUtils.formatDmy(ch.date)),
          xl.TextCellValue(ch.challanNo),
          xl.TextCellValue(ch.supplierName),
          xl.TextCellValue(ch.categories.join(', ')),
          xl.IntCellValue(ch.items.length),
          xl.TextCellValue(ch.productPreview),
          xl.DoubleCellValue(ch.totalAmount),
          xl.DoubleCellValue(ch.paidAmount),
          xl.DoubleCellValue(ch.remainingAmount),
          xl.TextCellValue(ch.status),
        ]);
      }
    }
    final bytes = book.encode();
    if (bytes == null) return;
    final prefix = productLedger ? 'Product_Ledger' : 'Challan_Register';
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Export Excel',
      fileName: '${prefix}_${DateFormat('dd-MM-yyyy').format(DateTime.now())}.xlsx',
      bytes: Uint8List.fromList(bytes),
    );
    if (uri != null && context.mounted) {
      AppSnackBar.showSuccess(context, message: 'Excel exported: ${uri.toFilePath()}');
    }
  }
}


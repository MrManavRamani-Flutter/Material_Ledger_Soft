import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ledger/core/database/app_database.dart';
import 'package:material_ledger/core/database/backup_restore_service.dart';
import 'package:material_ledger/core/export/material_pdf_service.dart';
import 'package:material_ledger/models/app_preferences.dart';
import 'package:material_ledger/providers/material_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tmpDir;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('material_ledger_test_');
    AppDatabase.instance.configureTestPath('${tmpDir.path}/test.db');
  });

  tearDown(() async {
    await AppDatabase.instance.closeForTest();
    AppDatabase.instance.configureTestPath(null);
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  });

  test('LedgerState seeds real All Over Task material, supplier, and product data', () async {
    final state = LedgerState();
    await state.initialize();

    expect(state.items.length, 8);
    expect(state.suppliers.length, 4);
    expect(state.products.length, 25);
    expect(state.challans.isNotEmpty, isTrue);

    final firstChallan = state.challans.first;
    await state.recordChallanPayment(
      challanNo: firstChallan.challanNo,
      supplierName: firstChallan.supplierName,
      paymentAmount: 100.0,
      paymentDate: DateTime(2026, 12, 24),
    );
    final updated = state.challans.firstWhere(
      (c) => c.challanNo == firstChallan.challanNo && c.supplierName == firstChallan.supplierName,
    );
    expect(updated.paidAmount, closeTo(100.0, 0.01));
  });

  test('MaterialPdfService generates valid non-empty PDF report bytes', () async {
    final state = LedgerState();
    await state.initialize();
    final pdfBytes = await MaterialPdfService.buildMaterialReportPdf(
      title: 'Material Register',
      subtitle: 'All Suppliers',
      items: state.items,
      prefs: const AppPreferences(),
    );
    expect(pdfBytes.length, greaterThan(500));
  });

  test('BackupRestoreService exports JSON and imports legacy .db SQLite cleanly', () async {
    final state = LedgerState();
    await state.initialize();
    final exported = await state.backupService.exportBackupJson();
    final check = state.backupService.verifyIntegrity(exported);
    expect(check.isValid, isTrue);
    expect(check.materialCount, 8);

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final legacyPath = '${tmpDir.path}/legacy_mat.db';
    final db = await openDatabase(
      legacyPath,
      version: 1,
      onCreate: (d, _) async {
        await d.execute('CREATE TABLE material_items (id INTEGER PRIMARY KEY, challan_no TEXT, supplier_name TEXT, date TEXT, category TEXT, product_name TEXT, qty REAL, rate REAL, amount REAL)');
        await d.insert('material_items', {
          'id': 1,
          'challan_no': 'CH-10',
          'supplier_name': 'Khushi Fashion',
          'date': '2026-12-01',
          'category': 'Sequence',
          'product_name': '3mm Gold',
          'qty': 5,
          'rate': 120,
          'amount': 600,
        });
      },
    );
    await db.close();

    final svc = BackupRestoreService(AppDatabase.instance);
    final converted = await svc.convertSqliteFileToJson(legacyPath);
    final preview = svc.verifyIntegrity(converted);
    expect(preview.isValid, isTrue);
    expect(preview.materialCount, 1);
  });
}

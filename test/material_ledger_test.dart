import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ledger/core/constants/app_strings.dart';
import 'package:material_ledger/core/database/app_database.dart';
import 'package:material_ledger/core/database/backup_restore_service.dart';
import 'package:material_ledger/core/export/material_pdf_service.dart';
import 'package:material_ledger/core/utils/category_specs.dart';
import 'package:material_ledger/core/widgets/app_date_input_field.dart';
import 'package:material_ledger/core/widgets/app_shortcuts.dart';
import 'package:material_ledger/core/widgets/date_filter_controls.dart';
import 'package:material_ledger/models/app_preferences.dart';
import 'package:material_ledger/models/material_entry.dart';
import 'package:material_ledger/models/supplier_model.dart';
import 'package:material_ledger/models/supplier_product.dart';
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

  test('LedgerState seeds real Material Ledger material, supplier, and product data', () async {
    final state = LedgerState();
    await state.initialize();

    expect(state.prefs.companyName, 'Material Ledger');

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

  test('LedgerState supports Add, Update, and Delete Challan workflows and AppPreferences defaults', () async {
    const defPrefs = AppPreferences();
    expect(defPrefs.themeMode, 'slate_dark');
    expect(defPrefs.accentColorHex, '#6366F1');
    expect(defPrefs.fontScale, 0.95);

    final state = LedgerState();
    await state.initialize();

    final date = DateTime(2026, 12, 24);
    await state.saveChallan(
      items: [
        MaterialEntry(
          challanNo: 'CH-999',
          supplierName: 'Khushi Fashion',
          date: date,
          category: 'Sequence',
          productName: '3mm Silver',
          qty: 10,
          rate: 50,
          amount: 500,
          paidAmount: 200,
          paymentStatus: 'Partial',
        ),
        MaterialEntry(
          challanNo: 'CH-999',
          supplierName: 'Khushi Fashion',
          date: date,
          category: 'Sequence',
          productName: '5mm Gold',
          qty: 5,
          rate: 100,
          amount: 500,
          paidAmount: 0,
          paymentStatus: 'Unpaid',
        ),
      ],
    );

    final added = state.challans.firstWhere((c) => c.challanNo == 'CH-999');
    expect(added.items.length, 2);
    expect(added.totalAmount, closeTo(1000.0, 0.01));

    await state.saveChallan(
      oldChallanNo: 'CH-999',
      oldSupplierName: 'Khushi Fashion',
      items: [
        MaterialEntry(
          challanNo: 'CH-999',
          supplierName: 'Khushi Fashion',
          date: date,
          category: 'Sequence',
          productName: '3mm Silver',
          qty: 12,
          rate: 50,
          amount: 600,
          paidAmount: 600,
          paymentStatus: 'Paid',
        ),
      ],
    );

    final updated = state.challans.firstWhere((c) => c.challanNo == 'CH-999');
    expect(updated.items.length, 1);
    expect(updated.totalAmount, closeTo(600.0, 0.01));
    expect(updated.status, 'Paid');

    await state.deleteChallan(challanNo: 'CH-999', supplierName: 'Khushi Fashion');
    expect(state.challans.any((c) => c.challanNo == 'CH-999'), isFalse);
    expect(state.trash.isNotEmpty, isTrue);
  });

  test('CategorySpecs and supplierPrimaryCategory reflect Thread vs Sequence vs Beads rules', () async {
    expect(CategorySpecs.usesMm(AppStrings.catSequence), isTrue);
    expect(CategorySpecs.usesMtr(AppStrings.catSequence), isTrue);
    expect(CategorySpecs.defaultUnit(AppStrings.catSequence), 'firka');

    expect(CategorySpecs.usesMm(AppStrings.catBeads), isTrue);
    expect(CategorySpecs.usesMtr(AppStrings.catBeads), isFalse);
    expect(CategorySpecs.defaultUnit(AppStrings.catBeads), 'pcs');

    expect(CategorySpecs.usesMm(AppStrings.catThread), isFalse);
    expect(CategorySpecs.usesMtr(AppStrings.catThread), isFalse);
    expect(CategorySpecs.defaultUnit(AppStrings.catThread), 'piece');

    final state = LedgerState();
    await state.initialize();
    expect(state.supplierPrimaryCategory('BHAGWATI JARI'), AppStrings.catThread);
    expect(state.supplierPrimaryCategory('Khushi Fashion'), AppStrings.catSequence);

    // Verify all suppliers and products are normalized to UPPERCASE
    expect(state.suppliers.every((s) => s.name == s.name.toUpperCase()), isTrue);
    expect(state.products.every((p) => p.name == p.name.toUpperCase()), isTrue);
    expect(state.items.every((m) => m.supplierName == m.supplierName.toUpperCase() && m.productName == m.productName.toUpperCase()), isTrue);
  });

  test('Backup & Restore preserves defaultCategory, UPPERCASE names, and Smart Merge', () async {
    final state = LedgerState();
    await state.initialize();

    await state.saveSupplier(SupplierModel(name: 'new thread vendor', defaultCategory: AppStrings.catThread));
    expect(state.supplierPrimaryCategory('NEW THREAD VENDOR'), AppStrings.catThread);

    final jsonBackup = await state.backupService.exportBackupJson();
    final check = state.backupService.verifyIntegrity(jsonBackup);
    expect(check.isValid, isTrue);

    // Full overwrite restore
    await state.restoreBackupJson(jsonBackup, merge: false);
    final restoredSup = state.suppliers.firstWhere((s) => s.name == 'NEW THREAD VENDOR');
    expect(restoredSup.defaultCategory, AppStrings.catThread);

    // Smart merge restore should not wipe existing suppliers
    await state.restoreBackupJson(jsonBackup, merge: true);
    expect(state.suppliers.any((s) => s.name == 'NEW THREAD VENDOR'), isTrue);
  });

  test('Custom keyboard shortcuts persist in AppPreferences, DB, and Backup/Restore', () async {
    final state = LedgerState();
    await state.initialize();

    final customMap = Map<ShortcutAction, ShortcutBinding>.from(ShortcutBinding.defaults)
      ..[ShortcutAction.save] = const ShortcutBinding(keyName: 'D', ctrl: true, shift: true);
    final encoded = AppShortcuts.encodeMap(customMap);

    await state.updatePreferences(state.prefs.copyWith(shortcutBindingsJson: encoded));
    expect(AppShortcuts.label(state.prefs, ShortcutAction.save), 'Ctrl + Shift + D');

    final backupJson = await state.backupService.exportBackupJson();
    // Reset to default in DB, then restore from backup
    await state.updatePreferences(state.prefs.copyWith(shortcutBindingsJson: ''));
    expect(AppShortcuts.label(state.prefs, ShortcutAction.save), 'Ctrl + S');

    await state.restoreBackupJson(backupJson, merge: false);
    expect(AppShortcuts.label(state.prefs, ShortcutAction.save), 'Ctrl + Shift + D');
  });

  test('CategorySpecs.calculateAmount uses Mtr*Rate*Qty for Sequence and Qty*Rate for Thread/Beads', () async {
    // Sequence with Mtr > 0: 250 * 0.36 * 5 = 450.0
    expect(
      CategorySpecs.calculateAmount(category: AppStrings.catSequence, mtr: 250.0, qty: 5.0, rate: 0.36),
      closeTo(450.0, 0.001),
    );
    // Sequence with Mtr = 1: 1 * 0.36 * 5 = 1.80
    expect(
      CategorySpecs.calculateAmount(category: AppStrings.catSequence, mtr: 1.0, qty: 5.0, rate: 0.36),
      closeTo(1.80, 0.001),
    );
    // Thread ignores Mtr: 10 * 24 = 240.0
    expect(
      CategorySpecs.calculateAmount(category: AppStrings.catThread, mtr: 5.0, qty: 10.0, rate: 24.0),
      closeTo(240.0, 0.001),
    );
    // Beads ignores Mtr: 10 * 50 = 500.0
    expect(
      CategorySpecs.calculateAmount(category: AppStrings.catBeads, mtr: 5.0, qty: 10.0, rate: 50.0),
      closeTo(500.0, 0.001),
    );

    // Rate unlock password persists in DB
    final state = LedgerState();
    await state.initialize();
    expect(state.prefs.rateLockPassword, '1234');
    await state.updatePreferences(state.prefs.copyWith(rateLockPassword: '9988'));
    expect(state.prefs.rateLockPassword, '9988');

    // supplierAvailableCategories only returns categories with linked products
    expect(state.supplierAvailableCategories('BHAGWATI JARI'), {AppStrings.catThread});
    expect(state.supplierAvailableCategories('KHUSHI FASHION'), {AppStrings.catSequence});

    // formatRate preserves exact multi-decimal rates without truncating to 2 decimals
    expect(CategorySpecs.formatRate(0.21667), '0.21667');
    expect(CategorySpecs.formatRate(0.36), '0.36');
    expect(CategorySpecs.formatRate(100.0), '100.00');
    expect(CategorySpecs.formatRate(0.1), '0.10');
  });

  test('Updating 0-rate supplier product updates 0-rate challan items without touching custom non-zero rates', () async {
    final state = LedgerState();
    await state.initialize();

    await state.saveSupplierProduct(SupplierProductModel(
      supplierName: 'KHUSHI FASHION',
      productName: 'ZERO RATE SEQ',
      category: AppStrings.catSequence,
      rate: 0.0,
      unit: 'firka',
      mm: 3.0,
    ));

    // One challan item with rate 0, one with custom non-zero rate 0.50
    await state.saveChallan(
      items: [
        MaterialEntry(
          challanNo: 'CH-ZERO-1',
          supplierName: 'KHUSHI FASHION',
          date: DateTime(2026, 12, 26),
          category: AppStrings.catSequence,
          productName: 'ZERO RATE SEQ',
          mtr: 250.0,
          qty: 4.0,
          rate: 0.0,
          amount: 0.0,
        ),
        MaterialEntry(
          challanNo: 'CH-ZERO-2',
          supplierName: 'KHUSHI FASHION',
          date: DateTime(2026, 12, 26),
          category: AppStrings.catSequence,
          productName: 'ZERO RATE SEQ',
          mtr: 250.0,
          qty: 4.0,
          rate: 0.50,
          amount: 500.0,
        ),
      ],
    );

    final sp = state.supplierProducts.firstWhere((p) => p.productName == 'ZERO RATE SEQ');
    await state.saveSupplierProduct(SupplierProductModel(
      id: sp.id,
      supplierName: sp.supplierName,
      productId: sp.productId,
      productName: sp.productName,
      category: sp.category,
      rate: 0.36,
      unit: sp.unit,
      mm: sp.mm,
      mtr: sp.mtr,
    ));

    final updatedZero = state.items.firstWhere((m) => m.challanNo == 'CH-ZERO-1');
    final untouchedCustom = state.items.firstWhere((m) => m.challanNo == 'CH-ZERO-2');
    expect(updatedZero.rate, closeTo(0.36, 0.001));
    expect(updatedZero.amount, closeTo(360.0, 0.01)); // 250 * 0.36 * 4
    expect(untouchedCustom.rate, closeTo(0.50, 0.001));
    expect(untouchedCustom.amount, closeTo(500.0, 0.01));
  });

  test('DateSlashTextFormatter auto-inserts slashes and preserves middle-edit cursor, and LedgerState remembers last entry', () async {
    const fmt = DateSlashTextFormatter();
    final typed = fmt.formatEditUpdate(
      const TextEditingValue(text: ''),
      const TextEditingValue(text: '26122026', selection: TextSelection.collapsed(offset: 8)),
    );
    expect(typed.text, '26/12/2026');
    expect(typed.selection.baseOffset, 10);

    // Edit in the middle: delete '1' from '26/12/2026' -> '26/2/2026' (cursor at 3)
    final midDelete = fmt.formatEditUpdate(
      const TextEditingValue(text: '26/12/2026', selection: TextSelection.collapsed(offset: 4)),
      const TextEditingValue(text: '26/2/2026', selection: TextSelection.collapsed(offset: 3)),
    );
    expect(midDelete.text, '26/22/026');
    expect(midDelete.selection.baseOffset, 2);

    final state = LedgerState();
    await state.initialize();
    state.rememberEntryContext(date: DateTime(2026, 12, 20), supplier: 'bhagwati jari');
    expect(state.lastEntryDate, DateTime(2026, 12, 20));
    expect(state.lastEntrySupplier, 'BHAGWATI JARI');
  });

  test('findMatchingChallans detects exact duplicates and similar challan numbers', () async {
    final state = LedgerState();
    await state.initialize();

    // Seeded challan #4410 for BHAGWATI JARI
    final exact = state.findMatchingChallans('4410', supplierName: 'BHAGWATI JARI');
    expect(exact.exact.map((c) => c.challanNo), contains('4410'));

    // Similar challan like B-4410 or 04410
    final similar = state.findMatchingChallans('B-4410', supplierName: 'BHAGWATI JARI');
    expect(similar.exact, isEmpty);
    expect(similar.similar.map((c) => c.challanNo), contains('4410'));

    // Editing the same challan ignores itself
    final ignored = state.findMatchingChallans(
      '4410',
      supplierName: 'BHAGWATI JARI',
      ignoreChallanNo: '4410',
      ignoreSupplierName: 'BHAGWATI JARI',
    );
    expect(ignored.exact, isEmpty);
  });

  test('Backup export succeeds when soft-deleted TrashEntry items exist', () async {
    final state = LedgerState();
    await state.initialize();
    final first = state.items.first;
    await state.deleteMaterial(first);
    expect(state.trash, isNotEmpty);

    final jsonStr = await state.backupService.exportBackupJson();
    expect(jsonStr, contains(first.productName));
  });

  test('DateFilterValue matches strictly on MaterialEntry date field (single, month, range)', () {
    final dec15 = DateTime(2026, 12, 15);
    final dec20 = DateTime(2026, 12, 20);
    final nov10 = DateTime(2026, 11, 10);

    final single = DateFilterValue(mode: DateFilterMode.single, singleDate: dec15);
    expect(single.matches(dec15), isTrue);
    expect(single.matches(dec20), isFalse);

    final month = DateFilterValue(mode: DateFilterMode.month, month: DateTime(2026, 12));
    expect(month.matches(dec15), isTrue);
    expect(month.matches(dec20), isTrue);
    expect(month.matches(nov10), isFalse);

    final range = DateFilterValue(
      mode: DateFilterMode.range,
      range: DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 18)),
    );
    expect(range.matches(dec15), isTrue);
    expect(range.matches(dec20), isFalse);
  });
}

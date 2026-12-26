import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../../models/material_product.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_product.dart';
import '../../models/trash_entry.dart';
import '../constants/app_strings.dart';
import '../utils/category_specs.dart';
import '../utils/date_parse_utils.dart';
import 'schema/db_schema.dart';

/// Singleton SQLite manager for Material Ledger using strictly typed [DbTables] and column constants.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  String? _overridePath;

  void configureTestPath(String? path) => _overridePath = path;

  Future<void> closeForTest() async {
    await _db?.close();
    _db = null;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final String dbPath;
    if (_overridePath != null) {
      dbPath = _overridePath!;
    } else {
      final dir = await getApplicationSupportDirectory();
      if (!await dir.exists()) await dir.create(recursive: true);
      dbPath = p.join(dir.path, DbSchema.databaseFileName);
    }
    return openDatabase(
      dbPath,
      version: DbSchema.databaseVersion,
      onCreate: (db, _) => _createTables(db),
      onOpen: (db) => _createTables(db),
    );
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.auth} (
        ${AuthCols.key} TEXT PRIMARY KEY,
        ${AuthCols.value} TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.materialItems} (
        ${MaterialCols.id} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${MaterialCols.challanNo} TEXT DEFAULT '',
        ${MaterialCols.supplierName} TEXT DEFAULT '',
        ${MaterialCols.date} TEXT NOT NULL,
        ${MaterialCols.category} TEXT NOT NULL,
        ${MaterialCols.productName} TEXT NOT NULL,
        ${MaterialCols.itemType} TEXT DEFAULT '',
        ${MaterialCols.mtr} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.mm} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.qty} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.rate} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.amount} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.usedQty} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.paidAmount} REAL NOT NULL DEFAULT 0.0,
        ${MaterialCols.paymentStatus} TEXT NOT NULL DEFAULT 'Unpaid',
        ${MaterialCols.paymentDate} TEXT,
        ${MaterialCols.notes} TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.materialProducts} (
        ${ProductCols.id} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${ProductCols.name} TEXT NOT NULL UNIQUE,
        ${ProductCols.category} TEXT NOT NULL,
        ${ProductCols.defaultRate} REAL NOT NULL DEFAULT 0.0,
        ${ProductCols.unit} TEXT NOT NULL DEFAULT 'pcs',
        ${ProductCols.defaultMtr} REAL NOT NULL DEFAULT 0.0,
        ${ProductCols.defaultMm} REAL NOT NULL DEFAULT 0.0,
        ${ProductCols.notes} TEXT DEFAULT '',
        ${ProductCols.isActive} INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.suppliers} (
        ${SupplierCols.id} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${SupplierCols.name} TEXT NOT NULL UNIQUE,
        ${SupplierCols.defaultCategory} TEXT NOT NULL DEFAULT '',
        ${SupplierCols.phone} TEXT DEFAULT '',
        ${SupplierCols.city} TEXT DEFAULT '',
        ${SupplierCols.gstNo} TEXT DEFAULT '',
        ${SupplierCols.notes} TEXT DEFAULT '',
        ${SupplierCols.isActive} INTEGER NOT NULL DEFAULT 1,
        ${SupplierCols.createdAt} TEXT NOT NULL
      )
    ''');
    final supCols = await db.rawQuery('PRAGMA table_info(${DbTables.suppliers})');
    final hasDefaultCat = supCols.any((c) => c['name'] == SupplierCols.defaultCategory);
    if (!hasDefaultCat) {
      await db.execute(
        'ALTER TABLE ${DbTables.suppliers} ADD COLUMN ${SupplierCols.defaultCategory} TEXT NOT NULL DEFAULT \'\'',
      );
    }

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.supplierProducts} (
        ${SupplierProductCols.id} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${SupplierProductCols.supplierName} TEXT NOT NULL,
        ${SupplierProductCols.productId} INTEGER,
        ${SupplierProductCols.productName} TEXT NOT NULL,
        ${SupplierProductCols.category} TEXT NOT NULL,
        ${SupplierProductCols.rate} REAL NOT NULL DEFAULT 0.0,
        ${SupplierProductCols.mtr} REAL NOT NULL DEFAULT 0.0,
        ${SupplierProductCols.mm} REAL NOT NULL DEFAULT 0.0,
        ${SupplierProductCols.defaultQty} REAL NOT NULL DEFAULT 0.0,
        ${SupplierProductCols.unit} TEXT NOT NULL DEFAULT 'pcs',
        ${SupplierProductCols.notes} TEXT DEFAULT '',
        ${SupplierProductCols.isActive} INTEGER NOT NULL DEFAULT 1,
        ${SupplierProductCols.createdAt} TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.settings} (
        ${SettingsCols.id} INTEGER PRIMARY KEY,
        ${SettingsCols.companyName} TEXT NOT NULL DEFAULT 'Material Ledger',
        ${SettingsCols.companyAddress} TEXT DEFAULT '',
        ${SettingsCols.companyPhone} TEXT DEFAULT '',
        ${SettingsCols.companyGst} TEXT DEFAULT '',
        ${SettingsCols.currencySymbol} TEXT NOT NULL DEFAULT '₹',
        ${SettingsCols.themeMode} TEXT NOT NULL DEFAULT 'slate_dark',
        ${SettingsCols.accentColorHex} TEXT NOT NULL DEFAULT '#6366F1',
        ${SettingsCols.fontScale} REAL NOT NULL DEFAULT 0.95,
        ${SettingsCols.uiDensity} TEXT NOT NULL DEFAULT 'standard',
        ${SettingsCols.borderRadius} REAL NOT NULL DEFAULT 8.0,
        ${SettingsCols.pdfFooterNote} TEXT DEFAULT '',
        ${SettingsCols.shortcutBindings} TEXT DEFAULT '',
        ${SettingsCols.showShortcutHints} INTEGER NOT NULL DEFAULT 1,
        ${SettingsCols.rateLockPassword} TEXT NOT NULL DEFAULT '1234'
      )
    ''');
    final setCols = await db.rawQuery('PRAGMA table_info(${DbTables.settings})');
    if (!setCols.any((c) => c['name'] == SettingsCols.shortcutBindings)) {
      await db.execute(
        'ALTER TABLE ${DbTables.settings} ADD COLUMN ${SettingsCols.shortcutBindings} TEXT DEFAULT \'\'',
      );
    }
    if (!setCols.any((c) => c['name'] == SettingsCols.showShortcutHints)) {
      await db.execute(
        'ALTER TABLE ${DbTables.settings} ADD COLUMN ${SettingsCols.showShortcutHints} INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (!setCols.any((c) => c['name'] == SettingsCols.rateLockPassword)) {
      await db.execute(
        'ALTER TABLE ${DbTables.settings} ADD COLUMN ${SettingsCols.rateLockPassword} TEXT NOT NULL DEFAULT \'1234\'',
      );
    }

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.trash} (
        ${TrashCols.id} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${TrashCols.entryType} TEXT NOT NULL,
        ${TrashCols.title} TEXT NOT NULL,
        ${TrashCols.payload} TEXT NOT NULL,
        ${TrashCols.deletedAt} TEXT NOT NULL
      )
    ''');

    await db.execute(
      'UPDATE OR IGNORE ${DbTables.suppliers} SET ${SupplierCols.name} = UPPER(TRIM(${SupplierCols.name})) WHERE ${SupplierCols.name} != UPPER(TRIM(${SupplierCols.name}))',
    );
    await db.execute(
      'UPDATE OR IGNORE ${DbTables.materialProducts} SET ${ProductCols.name} = UPPER(TRIM(${ProductCols.name})) WHERE ${ProductCols.name} != UPPER(TRIM(${ProductCols.name}))',
    );
    await db.execute(
      'UPDATE ${DbTables.supplierProducts} SET ${SupplierProductCols.supplierName} = UPPER(TRIM(${SupplierProductCols.supplierName})), ${SupplierProductCols.productName} = UPPER(TRIM(${SupplierProductCols.productName}))',
    );
    await db.execute(
      'UPDATE ${DbTables.materialItems} SET ${MaterialCols.supplierName} = UPPER(TRIM(${MaterialCols.supplierName})), ${MaterialCols.productName} = UPPER(TRIM(${MaterialCols.productName}))',
    );
    await db.execute('''
      UPDATE ${DbTables.materialItems}
      SET ${MaterialCols.itemType} = COALESCE(
        (SELECT sp.${SupplierProductCols.unit} FROM ${DbTables.supplierProducts} sp
         WHERE UPPER(TRIM(sp.${SupplierProductCols.supplierName})) = UPPER(TRIM(${DbTables.materialItems}.${MaterialCols.supplierName}))
           AND UPPER(TRIM(sp.${SupplierProductCols.productName})) = UPPER(TRIM(${DbTables.materialItems}.${MaterialCols.productName}))
           AND TRIM(sp.${SupplierProductCols.unit}) != ''
         LIMIT 1),
        (SELECT mp.${ProductCols.unit} FROM ${DbTables.materialProducts} mp
         WHERE UPPER(TRIM(mp.${ProductCols.name})) = UPPER(TRIM(${DbTables.materialItems}.${MaterialCols.productName}))
           AND TRIM(mp.${ProductCols.unit}) != ''
         LIMIT 1),
        ''
      )
      WHERE TRIM(${MaterialCols.itemType}) = ''
    ''');
  }

  Future<bool> seedRealDataIfEmpty(Future<void> Function(String json) restoreFn) async {
    final db = await database;
    final matRows = await db.rawQuery('SELECT COUNT(*) as c FROM ${DbTables.materialItems}');
    final supRows = await db.rawQuery('SELECT COUNT(*) as c FROM ${DbTables.suppliers}');
    if (((matRows.first['c'] as num?)?.toInt() ?? 0) > 0 ||
        ((supRows.first['c'] as num?)?.toInt() ?? 0) > 0) {
      return false;
    }
    try {
      final jsonStr = await rootBundle.loadString('assets/data/real_material_seed.json');
      if (jsonStr.trim().isNotEmpty) {
        await restoreFn(jsonStr);
        return true;
      }
    } catch (_) {
      final file = File('assets/data/real_material_seed.json');
      if (await file.exists()) {
        await restoreFn(await file.readAsString());
        return true;
      }
    }
    return false;
  }

  // --- Material Items ---
  Future<List<MaterialEntry>> getMaterials() async {
    final db = await database;
    final rows = await db.query(DbTables.materialItems, orderBy: '${MaterialCols.id} ASC');
    return rows.map(MaterialEntry.fromMap).toList();
  }

  Future<int> saveMaterial(MaterialEntry entry) async {
    final db = await database;
    final map = entry.toMap();
    if (entry.id == null) {
      return db.insert(DbTables.materialItems, map);
    }
    await db.update(DbTables.materialItems, map, where: '${MaterialCols.id} = ?', whereArgs: [entry.id]);
    return entry.id!;
  }

  Future<void> deleteMaterial(MaterialEntry entry) async {
    if (entry.id == null) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(DbTables.trash, {
        TrashCols.entryType: DbTables.materialItems,
        TrashCols.title: '${entry.productName} • ${entry.supplierName} (Ch: ${entry.challanNo})',
        TrashCols.payload: jsonEncode(entry.toMap()),
        TrashCols.deletedAt: DateTime.now().toIso8601String(),
      });
      await txn.delete(DbTables.materialItems, where: '${MaterialCols.id} = ?', whereArgs: [entry.id]);
    });
  }

  /// Records a partial or full payment across all items belonging to a specific Challan + Supplier.
  Future<void> recordChallanPayment({
    required String challanNo,
    required String supplierName,
    required double paymentAmount,
    required DateTime paymentDate,
    String notes = '',
  }) async {
    final db = await database;
    final dateIso = DateParseUtils.formatIso(paymentDate);
    await db.transaction((txn) async {
      final rows = await txn.query(
        DbTables.materialItems,
        where: 'LOWER(TRIM(${MaterialCols.challanNo})) = LOWER(?) AND LOWER(TRIM(${MaterialCols.supplierName})) = LOWER(?)',
        whereArgs: [challanNo.trim(), supplierName.trim()],
        orderBy: '${MaterialCols.id} ASC',
      );
      if (rows.isEmpty) return;

      double remainingToAllocate = paymentAmount;
      for (final r in rows) {
        final item = MaterialEntry.fromMap(r);
        if (paymentAmount <= 0) {
          await txn.update(
            DbTables.materialItems,
            {
              MaterialCols.paidAmount: 0.0,
              MaterialCols.paymentStatus: AppStrings.statusUnpaid,
              MaterialCols.paymentDate: null,
            },
            where: '${MaterialCols.id} = ?',
            whereArgs: [item.id],
          );
          continue;
        }
        final allocate = remainingToAllocate.clamp(0.0, item.amount);
        remainingToAllocate = (remainingToAllocate - allocate).clamp(0.0, double.infinity);
        final status = MaterialEntry.deriveStatus(item.amount, allocate);
        final nextNotes = notes.trim().isNotEmpty && !item.notes.contains(notes.trim())
            ? (item.notes.isEmpty ? notes.trim() : '${item.notes} | ${notes.trim()}')
            : item.notes;
        await txn.update(
          DbTables.materialItems,
          {
            MaterialCols.paidAmount: allocate,
            MaterialCols.paymentStatus: status,
            MaterialCols.paymentDate: allocate > 0 ? dateIso : null,
            MaterialCols.notes: nextNotes,
          },
          where: '${MaterialCols.id} = ?',
          whereArgs: [item.id],
        );
      }
    });
  }

  /// Replaces all items of an existing challan (or inserts a new challan batch) atomically.
  Future<void> replaceChallanItems({
    String? oldChallanNo,
    String? oldSupplierName,
    required List<MaterialEntry> nextItems,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (oldChallanNo != null && oldSupplierName != null) {
        await txn.delete(
          DbTables.materialItems,
          where: 'LOWER(TRIM(${MaterialCols.challanNo})) = LOWER(?) AND LOWER(TRIM(${MaterialCols.supplierName})) = LOWER(?)',
          whereArgs: [oldChallanNo.trim(), oldSupplierName.trim()],
        );
      }
      for (final item in nextItems) {
        final map = item.toMap()..remove(MaterialCols.id);
        await txn.insert(DbTables.materialItems, map);
      }
    });
  }

  /// Soft-deletes all items of a challan into Trash in a single transaction.
  Future<void> deleteChallan({
    required String challanNo,
    required String supplierName,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        DbTables.materialItems,
        where: 'LOWER(TRIM(${MaterialCols.challanNo})) = LOWER(?) AND LOWER(TRIM(${MaterialCols.supplierName})) = LOWER(?)',
        whereArgs: [challanNo.trim(), supplierName.trim()],
      );
      for (final r in rows) {
        final item = MaterialEntry.fromMap(r);
        await txn.insert(DbTables.trash, {
          TrashCols.entryType: DbTables.materialItems,
          TrashCols.title: '${item.productName} • ${item.supplierName} (Ch: ${item.challanNo})',
          TrashCols.payload: jsonEncode(item.toMap()),
          TrashCols.deletedAt: DateTime.now().toIso8601String(),
        });
      }
      await txn.delete(
        DbTables.materialItems,
        where: 'LOWER(TRIM(${MaterialCols.challanNo})) = LOWER(?) AND LOWER(TRIM(${MaterialCols.supplierName})) = LOWER(?)',
        whereArgs: [challanNo.trim(), supplierName.trim()],
      );
    });
  }

  // --- Products (global unique name guard) ---
  Future<List<MaterialProduct>> getProducts() async {
    final db = await database;
    final rows = await db.query(DbTables.materialProducts, orderBy: '${ProductCols.category} ASC, ${ProductCols.name} ASC');
    return rows.map(MaterialProduct.fromMap).toList();
  }

  Future<int> saveProduct(MaterialProduct product) async {
    final db = await database;
    final map = product.toMap();
    if (product.id == null) {
      final existing = await db.query(
        DbTables.materialProducts,
        where: 'LOWER(TRIM(${ProductCols.name})) = LOWER(?)',
        whereArgs: [product.name.trim()],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final id = (existing.first[ProductCols.id] as num).toInt();
        await db.update(DbTables.materialProducts, map..remove(ProductCols.id), where: '${ProductCols.id} = ?', whereArgs: [id]);
        return id;
      }
      return db.insert(DbTables.materialProducts, map);
    }
    await db.update(DbTables.materialProducts, map, where: '${ProductCols.id} = ?', whereArgs: [product.id]);
    return product.id!;
  }

  Future<void> deleteProduct(int id) async {
    final db = await database;
    await db.delete(DbTables.materialProducts, where: '${ProductCols.id} = ?', whereArgs: [id]);
  }

  // --- Suppliers (with cascade rename) ---
  Future<List<SupplierModel>> getSuppliers() async {
    final db = await database;
    final rows = await db.query(DbTables.suppliers, orderBy: '${SupplierCols.name} ASC');
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<int> saveSupplier(SupplierModel supplier) async {
    final db = await database;
    final map = supplier.toMap();
    if (supplier.id == null) {
      return db.insert(DbTables.suppliers, map, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    final oldRows = await db.query(DbTables.suppliers, where: '${SupplierCols.id} = ?', whereArgs: [supplier.id], limit: 1);
    await db.transaction((txn) async {
      await txn.update(DbTables.suppliers, map, where: '${SupplierCols.id} = ?', whereArgs: [supplier.id]);
      if (oldRows.isNotEmpty) {
        final oldName = (oldRows.first[SupplierCols.name] ?? '').toString().trim();
        final nextName = supplier.name.trim().toUpperCase();
        if (oldName.isNotEmpty && oldName.toUpperCase() != nextName) {
          await txn.update(DbTables.materialItems, {MaterialCols.supplierName: nextName},
              where: 'LOWER(TRIM(${MaterialCols.supplierName})) = LOWER(?)', whereArgs: [oldName]);
          await txn.update(DbTables.supplierProducts, {SupplierProductCols.supplierName: nextName},
              where: 'LOWER(TRIM(${SupplierProductCols.supplierName})) = LOWER(?)', whereArgs: [oldName]);
        }
      }
    });
    return supplier.id!;
  }

  Future<void> deleteSupplier(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(DbTables.suppliers, where: '${SupplierCols.id} = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) {
        final name = (rows.first[SupplierCols.name] ?? '').toString().trim();
        if (name.isNotEmpty) {
          await txn.delete(
            DbTables.supplierProducts,
            where: 'LOWER(TRIM(${SupplierProductCols.supplierName})) = LOWER(?)',
            whereArgs: [name],
          );
        }
      }
      await txn.delete(DbTables.suppliers, where: '${SupplierCols.id} = ?', whereArgs: [id]);
    });
  }

  // --- Supplier Products ---
  Future<List<SupplierProductModel>> getSupplierProducts() async {
    final db = await database;
    final rows = await db.query(DbTables.supplierProducts, orderBy: '${SupplierProductCols.supplierName} ASC, ${SupplierProductCols.productName} ASC');
    return rows.map(SupplierProductModel.fromMap).toList();
  }

  Future<int> saveSupplierProduct(SupplierProductModel sp) async {
    final db = await database;
    final map = sp.toMap();
    return db.transaction((txn) async {
      final int id;
      if (sp.id == null) {
        id = await txn.insert(DbTables.supplierProducts, map);
      } else {
        await txn.update(DbTables.supplierProducts, map, where: '${SupplierProductCols.id} = ?', whereArgs: [sp.id]);
        id = sp.id!;
      }

      // If the product now has a rate > 0, auto-fill any existing Challan items
      // for this supplier + product whose rate is still 0 (leaving non-zero rates untouched).
      if (sp.rate > 0) {
        final zeroRows = await txn.query(
          DbTables.materialItems,
          where:
              'UPPER(TRIM(${MaterialCols.supplierName})) = UPPER(?) AND UPPER(TRIM(${MaterialCols.productName})) = UPPER(?) AND ${MaterialCols.rate} <= 0',
          whereArgs: [sp.supplierName.trim(), sp.productName.trim()],
        );
        for (final r in zeroRows) {
          final item = MaterialEntry.fromMap(r);
          final nextAmount = CategorySpecs.calculateAmount(
            category: item.category,
            mtr: item.mtr,
            qty: item.qty,
            rate: sp.rate,
          );
          await txn.update(
            DbTables.materialItems,
            {
              MaterialCols.rate: sp.rate,
              MaterialCols.amount: nextAmount,
              MaterialCols.paymentStatus: MaterialEntry.deriveStatus(nextAmount, item.paidAmount),
            },
            where: '${MaterialCols.id} = ?',
            whereArgs: [item.id],
          );
        }
      }
      return id;
    });
  }

  Future<void> deleteSupplierProduct(int id) async {
    final db = await database;
    await db.delete(DbTables.supplierProducts, where: '${SupplierProductCols.id} = ?', whereArgs: [id]);
  }

  // --- Trash ---
  Future<List<TrashEntry>> getTrashItems() async {
    final db = await database;
    final rows = await db.query(DbTables.trash, orderBy: '${TrashCols.id} DESC');
    return rows.map(TrashEntry.fromMap).toList();
  }

  Future<void> restoreTrashItem(int trashId) async {
    final db = await database;
    final rows = await db.query(DbTables.trash, where: '${TrashCols.id} = ?', whereArgs: [trashId], limit: 1);
    if (rows.isEmpty) return;
    try {
      final payload = jsonDecode((rows.first[TrashCols.payload] ?? '{}').toString()) as Map<String, dynamic>;
      final entry = MaterialEntry.fromMap(payload).copyWith(id: null);
      await db.transaction((txn) async {
        await txn.insert(DbTables.materialItems, entry.toMap()..remove(MaterialCols.id));
        await txn.delete(DbTables.trash, where: '${TrashCols.id} = ?', whereArgs: [trashId]);
      });
    } catch (_) {
      // Skip corrupted trash payload safely
    }
  }

  Future<void> deleteTrashItem(int trashId) async {
    final db = await database;
    await db.delete(DbTables.trash, where: '${TrashCols.id} = ?', whereArgs: [trashId]);
  }

  Future<void> emptyTrash() async {
    final db = await database;
    await db.delete(DbTables.trash);
  }

  // --- Settings ---
  Future<AppPreferences> getPreferences() async {
    final db = await database;
    final rows = await db.query(DbTables.settings, where: '${SettingsCols.id} = 1', limit: 1);
    if (rows.isEmpty) {
      const def = AppPreferences();
      await db.insert(DbTables.settings, def.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      return def;
    }
    return AppPreferences.fromMap(rows.first);
  }

  Future<void> savePreferences(AppPreferences prefs) async {
    final db = await database;
    await db.insert(DbTables.settings, prefs.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- Auth Store ---
  Future<String?> getAuthValue(String key) async {
    final db = await database;
    final rows = await db.query(
      DbTables.auth,
      columns: [AuthCols.value],
      where: '${AuthCols.key} = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first[AuthCols.value] as String?;
  }

  Future<void> setAuthValue(String key, String value) async {
    final db = await database;
    await db.insert(
      DbTables.auth,
      {AuthCols.key: key, AuthCols.value: value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeAuthValue(String key) async {
    final db = await database;
    await db.delete(
      DbTables.auth,
      where: '${AuthCols.key} = ?',
      whereArgs: [key],
    );
  }
}


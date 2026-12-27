import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/app_preferences.dart';
import '../../models/material_entry.dart';
import '../../models/material_product.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_product.dart';
import 'app_database.dart';
import 'schema/db_schema.dart';

class BackupPreview {
  final bool isValid;
  final String error;
  final String version;
  final String exportedAt;
  final int materialCount;
  final int productCount;
  final int supplierCount;
  final int supplierProductCount;

  const BackupPreview({
    required this.isValid,
    this.error = '',
    this.version = '',
    this.exportedAt = '',
    this.materialCount = 0,
    this.productCount = 0,
    this.supplierCount = 0,
    this.supplierProductCount = 0,
  });
}

/// Handles JSON backup export, old emb_cal .json/.db conversion, integrity check,
/// Smart Merge, and Full Overwrite restores using typed [DbSchema] keys.
class BackupRestoreService {
  final AppDatabase _appDb;
  BackupRestoreService(this._appDb);

  Future<String> exportBackupJson() async {
    final items = await _appDb.getMaterials();
    final products = await _appDb.getProducts();
    final suppliers = await _appDb.getSuppliers();
    final sp = await _appDb.getSupplierProducts();
    final prefs = await _appDb.getPreferences();
    final trash = await _appDb.getTrashItems();
    final db = await _appDb.database;
    final authRows = await db.query(DbTables.auth);

    final payload = {
      BackupKeys.app: 'Material Ledger',
      BackupKeys.version: '1.0.0',
      BackupKeys.exportedAt: DateTime.now().toIso8601String(),
      BackupKeys.materialItems: items.map((e) => e.toMap()).toList(),
      BackupKeys.materialProducts: products.map((e) => e.toMap()).toList(),
      BackupKeys.suppliers: suppliers.map((e) => e.toMap()).toList(),
      BackupKeys.supplierProducts: sp.map((e) => e.toMap()).toList(),
      BackupKeys.settings: prefs.toMap(),
      BackupKeys.trash: trash.map((e) => e.toMap()).toList(),
      BackupKeys.auth: authRows
          .where((r) => r[AuthCols.key] != 'auth_session_v1')
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<String> convertSqliteFileToJson(String dbPath) async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = await openDatabase(dbPath, options: OpenDatabaseOptions(readOnly: true));
    try {
      final tblRows = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'");
      final present = tblRows.map((r) => (r['name'] ?? '').toString()).toSet();

      Future<List<Map<String, dynamic>>> readFirst(List<String> names) async {
        for (final name in names) {
          if (present.contains(name)) {
            final rows = await db.query(name);
            return rows.map((e) => Map<String, dynamic>.from(e)).toList();
          }
        }
        return const [];
      }

      final items = await readFirst([DbTables.materialItems, BackupKeys.legacyMaterials]);
      final products = await readFirst([DbTables.materialProducts]);
      final suppliers = await readFirst([DbTables.suppliers]);
      final sp = await readFirst([DbTables.supplierProducts]);
      final settingsRows = await readFirst([DbTables.settings, BackupKeys.legacySettings]);
      final trashRows = await readFirst([DbTables.trash]);

      final payload = {
        BackupKeys.app: 'Material Ledger',
        BackupKeys.version: 'Legacy SQLite (.db)',
        BackupKeys.exportedAt: DateTime.now().toIso8601String(),
        BackupKeys.materialItems: items,
        BackupKeys.materialProducts: products,
        BackupKeys.suppliers: suppliers,
        BackupKeys.supplierProducts: sp,
        if (trashRows.isNotEmpty) BackupKeys.trash: trashRows,
        if (settingsRows.isNotEmpty) BackupKeys.settings: settingsRows.first,
      };
      return const JsonEncoder.withIndent('  ').convert(payload);
    } finally {
      await db.close();
    }
  }

  Map<String, dynamic>? _unwrapRoot(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is List) return {BackupKeys.materialItems: decoded};
    if (decoded is Map) {
      final raw = Map<String, dynamic>.from(decoded);
      if (raw['data'] is Map &&
          !raw.containsKey(BackupKeys.materialItems) &&
          !raw.containsKey(BackupKeys.legacyMaterials)) {
        return Map<String, dynamic>.from(raw['data'] as Map);
      }
      return raw;
    }
    return null;
  }

  List _pickList(Map<String, dynamic> data, List<String> keys) {
    for (final k in keys) {
      final val = data[k];
      if (val is List) return val;
    }
    return const [];
  }

  BackupPreview verifyIntegrity(String jsonString) {
    try {
      final data = _unwrapRoot(jsonString);
      if (data == null) {
        return const BackupPreview(isValid: false, error: 'Root must be a JSON object or array.');
      }
      final items = _pickList(data, [BackupKeys.materialItems, BackupKeys.legacyMaterials]);
      final products = _pickList(data, [BackupKeys.materialProducts]);
      final suppliers = _pickList(data, [BackupKeys.suppliers]);
      final sp = _pickList(data, [BackupKeys.supplierProducts]);
      if (items.isEmpty && products.isEmpty && suppliers.isEmpty && sp.isEmpty) {
        return const BackupPreview(isValid: false, error: 'No material, product, or supplier data found.');
      }
      return BackupPreview(
        isValid: true,
        version: (data[BackupKeys.version] ?? 'Legacy').toString(),
        exportedAt: (data[BackupKeys.exportedAt] ?? data['backup_timestamp'] ?? '').toString(),
        materialCount: items.length,
        productCount: products.length,
        supplierCount: suppliers.length,
        supplierProductCount: sp.length,
      );
    } catch (e) {
      return BackupPreview(isValid: false, error: 'Invalid backup JSON: $e');
    }
  }

  Future<void> restoreFromJson(String jsonString, {bool merge = false}) async {
    final data = _unwrapRoot(jsonString);
    if (data == null) throw const FormatException('Invalid JSON root.');

    final db = await _appDb.database;
    final matCount = ((await db.rawQuery('SELECT COUNT(*) as c FROM ${DbTables.materialItems}')).first['c'] as num?)?.toInt() ?? 0;
    final supCount = ((await db.rawQuery('SELECT COUNT(*) as c FROM ${DbTables.suppliers}')).first['c'] as num?)?.toInt() ?? 0;
    final effectiveMerge = merge && (matCount > 0 || supCount > 0);

    await db.transaction((txn) async {
      if (!effectiveMerge) {
        await txn.delete(DbTables.materialItems);
        await txn.delete(DbTables.materialProducts);
        await txn.delete(DbTables.suppliers);
        await txn.delete(DbTables.supplierProducts);
        await txn.delete(DbTables.settings);
      }

      for (final raw in _pickList(data, [BackupKeys.suppliers])) {
        if (raw is! Map) continue;
        final s = SupplierModel.fromMap(Map<String, dynamic>.from(raw));
        if (s.name.isEmpty) continue;
        if (effectiveMerge) {
          final ex = await txn.query(DbTables.suppliers, where: 'LOWER(${SupplierCols.name}) = LOWER(?)', whereArgs: [s.name]);
          if (ex.isNotEmpty) {
            await txn.update(DbTables.suppliers, s.toMap()..remove(SupplierCols.id), where: '${SupplierCols.id} = ?', whereArgs: [ex.first[SupplierCols.id]]);
            continue;
          }
        }
        await txn.insert(DbTables.suppliers, s.toMap()..remove(SupplierCols.id), conflictAlgorithm: ConflictAlgorithm.replace);
      }

      final prodUnitMap = <String, String>{};
      for (final raw in _pickList(data, [BackupKeys.materialProducts])) {
        if (raw is! Map) continue;
        final p = MaterialProduct.fromMap(Map<String, dynamic>.from(raw));
        if (p.name.isEmpty) continue;
        if (p.unit.trim().isNotEmpty) prodUnitMap[p.name] = p.unit.trim();
        final ex = await txn.query(DbTables.materialProducts, where: 'LOWER(${ProductCols.name}) = LOWER(?)', whereArgs: [p.name]);
        if (ex.isNotEmpty) {
          await txn.update(DbTables.materialProducts, p.toMap()..remove(ProductCols.id), where: '${ProductCols.id} = ?', whereArgs: [ex.first[ProductCols.id]]);
          continue;
        }
        await txn.insert(DbTables.materialProducts, p.toMap()..remove(ProductCols.id), conflictAlgorithm: ConflictAlgorithm.replace);
      }

      final spUnitMap = <String, String>{};
      for (final raw in _pickList(data, [BackupKeys.supplierProducts])) {
        if (raw is! Map) continue;
        final sp = SupplierProductModel.fromMap(Map<String, dynamic>.from(raw));
        if (sp.supplierName.isEmpty || sp.productName.isEmpty) continue;
        if (sp.unit.trim().isNotEmpty) {
          spUnitMap['${sp.supplierName}|${sp.productName}'] = sp.unit.trim();
        }
        if (effectiveMerge) {
          final ex = await txn.query(
            DbTables.supplierProducts,
            where: 'LOWER(${SupplierProductCols.supplierName}) = LOWER(?) AND LOWER(${SupplierProductCols.productName}) = LOWER(?)',
            whereArgs: [sp.supplierName, sp.productName],
          );
          if (ex.isNotEmpty) {
            await txn.update(DbTables.supplierProducts, sp.toMap()..remove(SupplierProductCols.id), where: '${SupplierProductCols.id} = ?', whereArgs: [ex.first[SupplierProductCols.id]]);
            continue;
          }
        }
        await txn.insert(DbTables.supplierProducts, sp.toMap()..remove(SupplierProductCols.id));
      }

      for (final raw in _pickList(data, [BackupKeys.materialItems, BackupKeys.legacyMaterials])) {
        if (raw is! Map) continue;
        var item = MaterialEntry.fromMap(Map<String, dynamic>.from(raw));
        if (item.productName.isEmpty) continue;
        if (item.itemType.trim().isEmpty) {
          final fallbackUnit = spUnitMap['${item.supplierName}|${item.productName}'] ?? prodUnitMap[item.productName] ?? '';
          if (fallbackUnit.isNotEmpty) {
            item = item.copyWith(itemType: fallbackUnit);
          }
        }
        if (effectiveMerge) {
          final ex = await txn.query(
            DbTables.materialItems,
            where: 'LOWER(${MaterialCols.challanNo}) = LOWER(?) AND LOWER(${MaterialCols.supplierName}) = LOWER(?) AND LOWER(${MaterialCols.productName}) = LOWER(?) AND ${MaterialCols.date} = ?',
            whereArgs: [item.challanNo, item.supplierName, item.productName, item.toMap()[MaterialCols.date]],
          );
          if (ex.isNotEmpty) {
            await txn.update(DbTables.materialItems, item.toMap()..remove(MaterialCols.id), where: '${MaterialCols.id} = ?', whereArgs: [ex.first[MaterialCols.id]]);
            continue;
          }
        }
        await txn.insert(DbTables.materialItems, item.toMap()..remove(MaterialCols.id));
      }

      final rawSettings = data[BackupKeys.settings] ?? data[BackupKeys.legacySettings];
      if (rawSettings is Map && !effectiveMerge) {
        final sMap = Map<String, dynamic>.from(rawSettings);
        final rawMode = (sMap[SettingsCols.themeMode] ?? '').toString();
        final isFromLedger = AppPreferences.validThemes.contains(rawMode) && rawMode != 'teal_dark';
        final rawCompany = (sMap[SettingsCols.companyName] ?? '').toString().trim();
        final prefs = AppPreferences.fromMap({
          ...sMap,
          SettingsCols.companyName: (rawCompany.isEmpty || rawCompany.toLowerCase() == 'all over task')
              ? 'Material Ledger'
              : rawCompany,
          if (!isFromLedger) SettingsCols.themeMode: 'slate_dark',
          if (!isFromLedger) SettingsCols.accentColorHex: '#6366F1',
        });
        await txn.insert(DbTables.settings, prefs.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }

      if (!effectiveMerge) {
        await txn.delete(DbTables.trash);
        for (final raw in _pickList(data, [BackupKeys.trash])) {
          if (raw is! Map) continue;
          final m = Map<String, dynamic>.from(raw)..remove(TrashCols.id);
          await txn.insert(DbTables.trash, m);
        }
      }

      for (final raw in _pickList(data, [BackupKeys.auth])) {
        if (raw is! Map) continue;
        final k = (raw[AuthCols.key] ?? '').toString();
        final v = (raw[AuthCols.value] ?? '').toString();
        if (k.isEmpty || k == 'auth_session_v1') continue;
        await txn.insert(
          DbTables.auth,
          {AuthCols.key: k, AuthCols.value: v},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}


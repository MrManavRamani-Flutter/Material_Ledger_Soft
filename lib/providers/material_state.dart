import 'package:flutter/material.dart';
import '../core/constants/app_strings.dart';
import '../core/database/app_database.dart';
import '../core/database/backup_restore_service.dart';
import '../models/app_preferences.dart';
import '../models/challan_summary.dart';
import '../models/material_entry.dart';
import '../models/material_product.dart';
import '../models/supplier_model.dart';
import '../models/supplier_product.dart';
import '../models/trash_entry.dart';

export '../models/challan_summary.dart';

class LedgerState extends ChangeNotifier {
  final AppDatabase _db;
  late final BackupRestoreService _backup = BackupRestoreService(_db);

  LedgerState({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  bool _isReady = false;
  List<MaterialEntry> _items = [];
  List<MaterialProduct> _products = [];
  List<SupplierModel> _suppliers = [];
  List<SupplierProductModel> _supplierProducts = [];
  List<TrashEntry> _trash = [];
  AppPreferences _prefs = const AppPreferences();
  DateTime? _lastEntryDate;
  String? _lastEntrySupplier;

  bool get isReady => _isReady;
  DateTime get lastEntryDate => _lastEntryDate ?? DateTime.now();
  String get lastEntrySupplier => _lastEntrySupplier ?? (activeSuppliers.firstOrNull?.name ?? '');

  void rememberEntryContext({DateTime? date, String? supplier}) {
    if (date != null) _lastEntryDate = date;
    if (supplier != null && supplier.trim().isNotEmpty) {
      _lastEntrySupplier = supplier.trim().toUpperCase();
    }
  }
  List<MaterialEntry> get items => _items;
  List<MaterialProduct> get products => _products;
  List<SupplierModel> get suppliers => _suppliers;
  List<SupplierModel> get activeSuppliers => _suppliers.where((s) => s.isActive).toList();
  List<SupplierProductModel> get supplierProducts => _supplierProducts;
  List<TrashEntry> get trash => _trash;
  AppPreferences get prefs => _prefs;
  BackupRestoreService get backupService => _backup;

  Future<void> initialize() async {
    await _db.seedRealDataIfEmpty((json) => _backup.restoreFromJson(json));
    await reloadAll();
    _isReady = true;
    notifyListeners();
  }

  Future<void> reloadAll() async {
    _items = await _db.getMaterials();
    _products = await _db.getProducts();
    _suppliers = await _db.getSuppliers();
    _supplierProducts = await _db.getSupplierProducts();
    _trash = await _db.getTrashItems();
    _prefs = await _db.getPreferences();
    notifyListeners();
  }

  double get totalSpend => _items.fold(0.0, (s, i) => s + i.amount);
  double get totalPaid => _items.fold(0.0, (s, i) => s + i.paidAmount);
  double get totalPending => _items.fold(0.0, (s, i) => s + i.remainingAmount);

  double supplierPaid(String supplierName) => _items
      .where((i) => i.supplierName.toLowerCase() == supplierName.toLowerCase())
      .fold(0.0, (s, i) => s + i.paidAmount);

  double supplierPending(String supplierName) => _items
      .where((i) => i.supplierName.toLowerCase() == supplierName.toLowerCase())
      .fold(0.0, (s, i) => s + i.remainingAmount);

  /// Infers a supplier's primary category from their configured defaultCategory,
  /// linked products, or past challans.
  String supplierPrimaryCategory(String supplierName) {
    final target = supplierName.trim().toLowerCase();
    if (target.isEmpty) return AppStrings.catSequence;

    final sup = _suppliers.where((s) => s.name.trim().toLowerCase() == target).firstOrNull;
    if (sup != null && sup.defaultCategory.isNotEmpty) {
      return sup.defaultCategory;
    }

    final counts = <String, int>{};
    for (final sp in _supplierProducts) {
      if (sp.supplierName.trim().toLowerCase() == target) {
        counts[sp.category] = (counts[sp.category] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) {
      for (final m in _items) {
        if (m.supplierName.trim().toLowerCase() == target) {
          counts[m.category] = (counts[m.category] ?? 0) + 1;
        }
      }
    }
    if (counts.isEmpty) return AppStrings.catSequence;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  /// Returns the set of categories a supplier actually has linked products in
  /// (or their configured default/primary category if no products are linked yet).
  Set<String> supplierAvailableCategories(String supplierName) {
    final target = supplierName.trim().toLowerCase();
    if (target.isEmpty) {
      return {AppStrings.catSequence, AppStrings.catBeads, AppStrings.catThread};
    }
    final cats = _supplierProducts
        .where((sp) => sp.supplierName.trim().toLowerCase() == target)
        .map((sp) => sp.category)
        .toSet();
    if (cats.isNotEmpty) return cats;
    return {supplierPrimaryCategory(supplierName)};
  }

  List<ChallanSummary> get challans {
    final map = <String, List<MaterialEntry>>{};
    for (final item in _items) {
      final key = '${item.challanNo.trim().toLowerCase()}|${item.supplierName.trim().toLowerCase()}';
      map.putIfAbsent(key, () => []).add(item);
    }
    final list = map.values.map((group) {
      group.sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
      return ChallanSummary(
        challanNo: group.first.challanNo,
        supplierName: group.first.supplierName,
        date: group.first.date,
        items: group,
      );
    }).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Finds existing challans matching [challanNo] (exact duplicate or similar, e.g. B-4410 vs 4410).
  ({List<ChallanSummary> exact, List<ChallanSummary> similar}) findMatchingChallans(
    String challanNo, {
    String supplierName = '',
    String? ignoreChallanNo,
    String? ignoreSupplierName,
  }) {
    final raw = challanNo.trim().toLowerCase();
    if (raw.isEmpty) return (exact: const [], similar: const []);

    final alnum = raw.replaceAll(RegExp(r'[^a-z0-9]'), '');
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');
    final supLower = supplierName.trim().toLowerCase();
    final igNo = (ignoreChallanNo ?? '').trim().toLowerCase();
    final igSup = (ignoreSupplierName ?? '').trim().toLowerCase();

    final exact = <ChallanSummary>[];
    final similar = <ChallanSummary>[];

    for (final ch in challans) {
      final chNo = ch.challanNo.trim().toLowerCase();
      final chSup = ch.supplierName.trim().toLowerCase();
      if (chNo.isEmpty) continue;
      if (igNo.isNotEmpty && chNo == igNo && chSup == igSup) continue;

      if (chNo == raw) {
        if (supLower.isEmpty || chSup == supLower) {
          exact.add(ch);
        } else {
          similar.add(ch);
        }
        continue;
      }

      final chAlnum = chNo.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final chDigits = chNo.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');
      final matchesAlnum = alnum.isNotEmpty && chAlnum == alnum;
      final matchesDigits = digits.length >= 3 && chDigits.isNotEmpty && chDigits == digits;
      final matchesContains = alnum.length >= 3 && chAlnum.length >= 3 && (chAlnum.contains(alnum) || alnum.contains(chAlnum));

      if (matchesAlnum || matchesDigits || matchesContains) {
        similar.add(ch);
      }
    }

    return (exact: exact, similar: similar);
  }

  Future<void> saveMaterial(MaterialEntry entry) async {
    rememberEntryContext(date: entry.date, supplier: entry.supplierName);
    await _db.saveMaterial(entry);
    await reloadAll();
  }

  Future<void> deleteMaterial(MaterialEntry entry) async {
    await _db.deleteMaterial(entry);
    await reloadAll();
  }

  Future<void> saveChallan({
    String? oldChallanNo,
    String? oldSupplierName,
    required List<MaterialEntry> items,
  }) async {
    if (items.isNotEmpty) {
      rememberEntryContext(date: items.first.date, supplier: items.first.supplierName);
    }
    await _db.replaceChallanItems(
      oldChallanNo: oldChallanNo,
      oldSupplierName: oldSupplierName,
      nextItems: items,
    );
    await reloadAll();
  }

  Future<void> deleteChallan({
    required String challanNo,
    required String supplierName,
  }) async {
    await _db.deleteChallan(challanNo: challanNo, supplierName: supplierName);
    await reloadAll();
  }

  Future<void> recordChallanPayment({
    required String challanNo,
    required String supplierName,
    required double paymentAmount,
    required DateTime paymentDate,
    String notes = '',
  }) async {
    await _db.recordChallanPayment(
      challanNo: challanNo,
      supplierName: supplierName,
      paymentAmount: paymentAmount,
      paymentDate: paymentDate,
      notes: notes,
    );
    await reloadAll();
  }

  Future<int> saveProduct(MaterialProduct p) async {
    final id = await _db.saveProduct(p);
    await reloadAll();
    return id;
  }

  Future<void> deleteProduct(int id) async {
    await _db.deleteProduct(id);
    await reloadAll();
  }

  Future<void> saveSupplier(SupplierModel s) async {
    await _db.saveSupplier(s);
    await reloadAll();
  }

  Future<void> deleteSupplier(int id) async {
    await _db.deleteSupplier(id);
    await reloadAll();
  }

  Future<void> saveSupplierProduct(SupplierProductModel sp) async {
    await _db.saveSupplierProduct(sp);
    await reloadAll();
  }

  Future<void> deleteSupplierProduct(int id) async {
    await _db.deleteSupplierProduct(id);
    await reloadAll();
  }

  Future<void> restoreFromTrash(int trashId) async {
    await _db.restoreTrashItem(trashId);
    await reloadAll();
  }

  Future<void> deleteTrashItem(int trashId) async {
    await _db.deleteTrashItem(trashId);
    await reloadAll();
  }

  Future<void> emptyTrash() async {
    await _db.emptyTrash();
    await reloadAll();
  }

  Future<void> updatePreferences(AppPreferences next) async {
    _prefs = next;
    notifyListeners();
    await _db.savePreferences(next);
  }

  Future<void> restoreBackupJson(String json, {required bool merge}) async {
    await _backup.restoreFromJson(json, merge: merge);
    await reloadAll();
  }
}

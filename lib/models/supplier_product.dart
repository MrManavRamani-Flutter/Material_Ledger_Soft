import '../core/database/schema/db_schema.dart';
import 'material_entry.dart';

/// Immutable OOP domain model mapping a Supplier to their specific Product rates & specs.
class SupplierProductModel {
  final int? id;
  final String supplierName;
  final int? productId;
  final String productName;
  final String category;
  final double rate;
  final double mtr;
  final double mm;
  final double defaultQty;
  final String unit;
  final String notes;
  final bool isActive;
  final DateTime createdAt;

  SupplierProductModel({
    this.id,
    required this.supplierName,
    this.productId,
    required this.productName,
    required this.category,
    this.rate = 0.0,
    this.mtr = 0.0,
    this.mm = 0.0,
    this.defaultQty = 0.0,
    this.unit = 'pcs',
    this.notes = '',
    this.isActive = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      if (id != null) SupplierProductCols.id: id,
      SupplierProductCols.supplierName: supplierName.trim().toUpperCase(),
      SupplierProductCols.productId: productId,
      SupplierProductCols.productName: productName.trim().toUpperCase(),
      SupplierProductCols.category: MaterialEntry.normalizeCategory(category),
      SupplierProductCols.rate: rate,
      SupplierProductCols.mtr: mtr,
      SupplierProductCols.mm: mm,
      SupplierProductCols.defaultQty: defaultQty,
      SupplierProductCols.unit: unit.trim().isEmpty ? 'pcs' : unit.trim(),
      SupplierProductCols.notes: notes.trim(),
      SupplierProductCols.isActive: isActive ? 1 : 0,
      SupplierProductCols.createdAt: createdAt.toIso8601String(),
    };
  }

  factory SupplierProductModel.fromMap(Map<String, dynamic> map) {
    return SupplierProductModel(
      id: (map[SupplierProductCols.id] as num?)?.toInt(),
      supplierName: (map[SupplierProductCols.supplierName] ?? '').toString().trim().toUpperCase(),
      productId: (map[SupplierProductCols.productId] as num?)?.toInt(),
      productName: (map[SupplierProductCols.productName] ?? '').toString().trim().toUpperCase(),
      category: MaterialEntry.normalizeCategory((map[SupplierProductCols.category] ?? '').toString()),
      rate: (map[SupplierProductCols.rate] as num?)?.toDouble() ?? 0.0,
      mtr: (map[SupplierProductCols.mtr] as num?)?.toDouble() ?? 0.0,
      mm: (map[SupplierProductCols.mm] as num?)?.toDouble() ?? 0.0,
      defaultQty: (map[SupplierProductCols.defaultQty] as num?)?.toDouble() ?? 0.0,
      unit: (map[SupplierProductCols.unit] ?? 'pcs').toString().trim(),
      notes: (map[SupplierProductCols.notes] ?? '').toString().trim(),
      isActive: ((map[SupplierProductCols.isActive] as num?)?.toInt() ?? 1) == 1,
      createdAt: DateTime.tryParse((map[SupplierProductCols.createdAt] ?? '').toString()) ?? DateTime.now(),
    );
  }
}


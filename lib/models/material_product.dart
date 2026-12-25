import '../core/database/schema/db_schema.dart';
import 'material_entry.dart';

/// Immutable OOP domain model for a Material Product in the master catalog.
class MaterialProduct {
  final int? id;
  final String name;
  final String category;
  final double defaultRate;
  final String unit;
  final double defaultMtr;
  final double defaultMm;
  final String notes;
  final bool isActive;

  const MaterialProduct({
    this.id,
    required this.name,
    required this.category,
    this.defaultRate = 0.0,
    this.unit = 'pcs',
    this.defaultMtr = 0.0,
    this.defaultMm = 0.0,
    this.notes = '',
    this.isActive = true,
  });

  MaterialProduct copyWith({
    int? id,
    String? name,
    String? category,
    double? defaultRate,
    String? unit,
    double? defaultMtr,
    double? defaultMm,
    String? notes,
    bool? isActive,
  }) {
    return MaterialProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      defaultRate: defaultRate ?? this.defaultRate,
      unit: unit ?? this.unit,
      defaultMtr: defaultMtr ?? this.defaultMtr,
      defaultMm: defaultMm ?? this.defaultMm,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) ProductCols.id: id,
      ProductCols.name: name.trim().toUpperCase(),
      ProductCols.category: MaterialEntry.normalizeCategory(category),
      ProductCols.defaultRate: defaultRate,
      ProductCols.unit: unit.trim().isEmpty ? 'pcs' : unit.trim(),
      ProductCols.defaultMtr: defaultMtr,
      ProductCols.defaultMm: defaultMm,
      ProductCols.notes: notes.trim(),
      ProductCols.isActive: isActive ? 1 : 0,
    };
  }

  factory MaterialProduct.fromMap(Map<String, dynamic> map) {
    return MaterialProduct(
      id: (map[ProductCols.id] as num?)?.toInt(),
      name: (map[ProductCols.name] ?? '').toString().trim().toUpperCase(),
      category: MaterialEntry.normalizeCategory((map[ProductCols.category] ?? '').toString()),
      defaultRate: (map[ProductCols.defaultRate] as num?)?.toDouble() ?? 0.0,
      unit: (map[ProductCols.unit] ?? 'pcs').toString().trim(),
      defaultMtr: (map[ProductCols.defaultMtr] as num?)?.toDouble() ?? 0.0,
      defaultMm: (map[ProductCols.defaultMm] as num?)?.toDouble() ?? 0.0,
      notes: (map[ProductCols.notes] ?? '').toString().trim(),
      isActive: ((map[ProductCols.isActive] as num?)?.toInt() ?? 1) == 1,
    );
  }
}


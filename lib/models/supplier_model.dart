import '../core/database/schema/db_schema.dart';

/// Immutable OOP domain model for a Material Supplier / Vendor.
class SupplierModel {
  final int? id;
  final String name;
  final String defaultCategory;
  final String phone;
  final String city;
  final String gstNo;
  final String notes;
  final bool isActive;
  final DateTime createdAt;

  SupplierModel({
    this.id,
    required this.name,
    this.defaultCategory = '',
    this.phone = '',
    this.city = '',
    this.gstNo = '',
    this.notes = '',
    this.isActive = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  SupplierModel copyWith({
    int? id,
    String? name,
    String? defaultCategory,
    String? phone,
    String? city,
    String? gstNo,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return SupplierModel(
      id: id ?? this.id,
      name: name ?? this.name,
      defaultCategory: defaultCategory ?? this.defaultCategory,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      gstNo: gstNo ?? this.gstNo,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) SupplierCols.id: id,
      SupplierCols.name: name.trim().toUpperCase(),
      SupplierCols.defaultCategory: defaultCategory.trim(),
      SupplierCols.phone: phone.trim(),
      SupplierCols.city: city.trim(),
      SupplierCols.gstNo: gstNo.trim(),
      SupplierCols.notes: notes.trim(),
      SupplierCols.isActive: isActive ? 1 : 0,
      SupplierCols.createdAt: createdAt.toIso8601String(),
    };
  }

  factory SupplierModel.fromMap(Map<String, dynamic> map) {
    return SupplierModel(
      id: (map[SupplierCols.id] as num?)?.toInt(),
      name: (map[SupplierCols.name] ?? '').toString().trim().toUpperCase(),
      defaultCategory: (map[SupplierCols.defaultCategory] ?? '').toString().trim(),
      phone: (map[SupplierCols.phone] ?? '').toString().trim(),
      city: (map[SupplierCols.city] ?? '').toString().trim(),
      gstNo: (map[SupplierCols.gstNo] ?? '').toString().trim(),
      notes: (map[SupplierCols.notes] ?? '').toString().trim(),
      isActive: ((map[SupplierCols.isActive] as num?)?.toInt() ?? 1) == 1,
      createdAt: DateTime.tryParse((map[SupplierCols.createdAt] ?? '').toString()) ?? DateTime.now(),
    );
  }
}


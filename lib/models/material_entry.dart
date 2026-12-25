import '../core/constants/app_strings.dart';
import '../core/database/schema/db_schema.dart';
import '../core/utils/date_parse_utils.dart';

/// Immutable OOP domain model for a Material Purchase / Challan line item.
class MaterialEntry {
  final int? id;
  final String challanNo;
  final String supplierName;
  final DateTime date;
  final String category; // Sequence, Beads, Thread
  final String productName;
  final String itemType;
  final double mtr;
  final double mm;
  final double qty;
  final double rate;
  final double amount;
  final double usedQty;
  final double paidAmount;
  final String paymentStatus; // Unpaid, Partial, Paid
  final DateTime? paymentDate;
  final String notes;

  const MaterialEntry({
    this.id,
    required this.challanNo,
    required this.supplierName,
    required this.date,
    required this.category,
    required this.productName,
    this.itemType = '',
    this.mtr = 0.0,
    this.mm = 0.0,
    this.qty = 0.0,
    this.rate = 0.0,
    this.amount = 0.0,
    this.usedQty = 0.0,
    this.paidAmount = 0.0,
    this.paymentStatus = AppStrings.statusUnpaid,
    this.paymentDate,
    this.notes = '',
  });

  double get remainingAmount => (amount - paidAmount).clamp(0.0, double.infinity);
  bool get isPaid => paymentStatus == AppStrings.statusPaid || (amount > 0 && paidAmount >= amount - 0.01);
  bool get isPartial => !isPaid && paidAmount > 0.01;

  static String deriveStatus(double amount, double paidAmount) {
    if (amount > 0 && paidAmount >= amount - 0.01) return AppStrings.statusPaid;
    if (paidAmount > 0.01) return AppStrings.statusPartial;
    return AppStrings.statusUnpaid;
  }

  static String normalizeCategory(String raw) {
    final c = raw.trim().toLowerCase();
    if (c == 'dhaga' || c == 'daga' || c == 'thread') return AppStrings.catThread;
    if (c == 'beads' || c == 'moti') return AppStrings.catBeads;
    return AppStrings.catSequence;
  }

  MaterialEntry copyWith({
    int? id,
    String? challanNo,
    String? supplierName,
    DateTime? date,
    String? category,
    String? productName,
    String? itemType,
    double? mtr,
    double? mm,
    double? qty,
    double? rate,
    double? amount,
    double? usedQty,
    double? paidAmount,
    String? paymentStatus,
    DateTime? paymentDate,
    bool clearPaymentDate = false,
    String? notes,
  }) {
    final nextQty = qty ?? this.qty;
    final nextRate = rate ?? this.rate;
    final nextAmount = amount ?? ((qty != null || rate != null) ? nextQty * nextRate : this.amount);
    final nextPaid = (paidAmount ?? this.paidAmount).clamp(0.0, nextAmount > 0 ? nextAmount : double.infinity);
    final nextStatus = paymentStatus ?? deriveStatus(nextAmount, nextPaid);
    return MaterialEntry(
      id: id ?? this.id,
      challanNo: challanNo ?? this.challanNo,
      supplierName: supplierName ?? this.supplierName,
      date: date ?? this.date,
      category: category ?? this.category,
      productName: productName ?? this.productName,
      itemType: itemType ?? this.itemType,
      mtr: mtr ?? this.mtr,
      mm: mm ?? this.mm,
      qty: nextQty,
      rate: nextRate,
      amount: nextAmount,
      usedQty: usedQty ?? this.usedQty,
      paidAmount: nextPaid,
      paymentStatus: nextStatus,
      paymentDate: clearPaymentDate ? null : (paymentDate ?? this.paymentDate),
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) MaterialCols.id: id,
      MaterialCols.challanNo: challanNo.trim(),
      MaterialCols.supplierName: supplierName.trim().toUpperCase(),
      MaterialCols.date: DateParseUtils.formatIso(date),
      MaterialCols.category: normalizeCategory(category),
      MaterialCols.productName: productName.trim().toUpperCase(),
      MaterialCols.itemType: itemType.trim(),
      MaterialCols.mtr: mtr,
      MaterialCols.mm: mm,
      MaterialCols.qty: qty,
      MaterialCols.rate: rate,
      MaterialCols.amount: amount,
      MaterialCols.usedQty: usedQty,
      MaterialCols.paidAmount: paidAmount,
      MaterialCols.paymentStatus: deriveStatus(amount, paidAmount),
      MaterialCols.paymentDate: paymentDate != null ? DateParseUtils.formatIso(paymentDate!) : null,
      MaterialCols.notes: notes.trim(),
    };
  }

  factory MaterialEntry.fromMap(Map<String, dynamic> map) {
    final qty = (map[MaterialCols.qty] as num?)?.toDouble() ?? 0.0;
    final rate = (map[MaterialCols.rate] as num?)?.toDouble() ?? 0.0;
    final rawAmount = (map[MaterialCols.amount] as num?)?.toDouble() ?? 0.0;
    final amount = rawAmount > 0 ? rawAmount : qty * rate;
    final rawStatus = (map[MaterialCols.paymentStatus] ?? AppStrings.statusUnpaid).toString().trim();
    final rawPaid = (map[MaterialCols.paidAmount] as num?)?.toDouble();
    final paidAmount = rawPaid ?? (rawStatus.toLowerCase() == 'paid' ? amount : 0.0);
    return MaterialEntry(
      id: (map[MaterialCols.id] as num?)?.toInt(),
      challanNo: (map[MaterialCols.challanNo] ?? '').toString().trim(),
      supplierName: (map[MaterialCols.supplierName] ?? '').toString().trim().toUpperCase(),
      date: DateParseUtils.parseFlexible((map[MaterialCols.date] ?? '').toString()) ?? DateTime.now(),
      category: normalizeCategory((map[MaterialCols.category] ?? AppStrings.catSequence).toString()),
      productName: (map[MaterialCols.productName] ?? '').toString().trim().toUpperCase(),
      itemType: (map[MaterialCols.itemType] ?? '').toString().trim(),
      mtr: (map[MaterialCols.mtr] as num?)?.toDouble() ?? 0.0,
      mm: (map[MaterialCols.mm] as num?)?.toDouble() ?? 0.0,
      qty: qty,
      rate: rate,
      amount: amount,
      usedQty: (map[MaterialCols.usedQty] as num?)?.toDouble() ?? 0.0,
      paidAmount: paidAmount.clamp(0.0, amount > 0 ? amount : double.infinity),
      paymentStatus: deriveStatus(amount, paidAmount),
      paymentDate: DateParseUtils.parseFlexible((map[MaterialCols.paymentDate] ?? '').toString()),
      notes: (map[MaterialCols.notes] ?? '').toString().trim(),
    );
  }
}


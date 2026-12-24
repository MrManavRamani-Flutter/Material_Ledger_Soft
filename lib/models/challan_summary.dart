import 'material_entry.dart';

/// Aggregated Challan summary grouped by (challanNo, supplierName).
class ChallanSummary {
  final String challanNo;
  final String supplierName;
  final DateTime date;
  final List<MaterialEntry> items;

  const ChallanSummary({
    required this.challanNo,
    required this.supplierName,
    required this.date,
    required this.items,
  });

  double get totalAmount => items.fold(0.0, (s, i) => s + i.amount);
  double get paidAmount => items.fold(0.0, (s, i) => s + i.paidAmount);
  double get remainingAmount => (totalAmount - paidAmount).clamp(0.0, double.infinity);
  String get status => MaterialEntry.deriveStatus(totalAmount, paidAmount);
}


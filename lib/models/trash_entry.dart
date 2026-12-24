import '../core/database/schema/db_schema.dart';

/// Typed model for the `deleted_entries` (Soft Trash) table.
class TrashEntry {
  final int? id;
  final String entryType;
  final String title;
  final String payload;
  final DateTime deletedAt;

  const TrashEntry({
    this.id,
    required this.entryType,
    required this.title,
    required this.payload,
    required this.deletedAt,
  });

  TrashEntry copyWith({
    int? id,
    String? entryType,
    String? title,
    String? payload,
    DateTime? deletedAt,
  }) {
    return TrashEntry(
      id: id ?? this.id,
      entryType: entryType ?? this.entryType,
      title: title ?? this.title,
      payload: payload ?? this.payload,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) TrashCols.id: id,
      TrashCols.entryType: entryType,
      TrashCols.title: title,
      TrashCols.payload: payload,
      TrashCols.deletedAt: deletedAt.toIso8601String(),
    };
  }

  factory TrashEntry.fromMap(Map<String, dynamic> map) {
    return TrashEntry(
      id: (map[TrashCols.id] as num?)?.toInt(),
      entryType: (map[TrashCols.entryType] ?? '').toString(),
      title: (map[TrashCols.title] ?? '').toString(),
      payload: (map[TrashCols.payload] ?? '{}').toString(),
      deletedAt: DateTime.tryParse((map[TrashCols.deletedAt] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

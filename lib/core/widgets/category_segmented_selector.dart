import 'package:flutter/material.dart';
import '../constants/app_strings.dart';

/// Reusable segmented category selector for Sequence, Beads, and Thread (with optional All).
class CategorySegmentedSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final bool includeAll;

  const CategorySegmentedSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.includeAll = false,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: [
        if (includeAll) const ButtonSegment(value: AppStrings.catAll, label: Text('All')),
        const ButtonSegment(value: AppStrings.catSequence, label: Text(AppStrings.catSequence)),
        const ButtonSegment(value: AppStrings.catBeads, label: Text(AppStrings.catBeads)),
        const ButtonSegment(value: AppStrings.catThread, label: Text(AppStrings.catThread)),
      ],
      selected: {value},
      onSelectionChanged: (sel) => onChanged(sel.first),
    );
  }
}


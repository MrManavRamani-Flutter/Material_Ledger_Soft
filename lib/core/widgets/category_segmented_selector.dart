import 'package:flutter/material.dart';
import '../constants/app_strings.dart';

/// Reusable segmented category selector for Sequence, Beads, and Thread (with optional All).
class CategorySegmentedSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final bool includeAll;
  final Set<String>? enabledCategories;

  const CategorySegmentedSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.includeAll = false,
    this.enabledCategories,
  });

  bool _isEnabled(String cat) => enabledCategories == null || enabledCategories!.contains(cat);

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: [
        if (includeAll) const ButtonSegment(value: AppStrings.catAll, label: Text('All')),
        ButtonSegment(
          value: AppStrings.catSequence,
          label: const Text(AppStrings.catSequence),
          enabled: _isEnabled(AppStrings.catSequence),
        ),
        ButtonSegment(
          value: AppStrings.catBeads,
          label: const Text(AppStrings.catBeads),
          enabled: _isEnabled(AppStrings.catBeads),
        ),
        ButtonSegment(
          value: AppStrings.catThread,
          label: const Text(AppStrings.catThread),
          enabled: _isEnabled(AppStrings.catThread),
        ),
      ],
      selected: {value},
      onSelectionChanged: (sel) => onChanged(sel.first),
    );
  }
}


import 'package:flutter/material.dart';
import '../../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Column definition for zero-horizontal-scroll responsive [ExcelGridTable].
class ExcelColumn {
  final String label;
  final int flex;
  final TextAlign align;

  const ExcelColumn({
    required this.label,
    this.flex = 10,
    this.align = TextAlign.left,
  });
}

/// Reusable Excel-format bordered table that fits 100% inside the viewport width
/// without requiring horizontal scrolling.
class ExcelGridTable extends StatelessWidget {
  final List<ExcelColumn> columns;
  final List<List<Widget>> rows;
  final AppPreferences prefs;
  final String emptyMessage;

  const ExcelGridTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.prefs,
    this.emptyMessage = 'No records found.',
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.border(context, prefs);
    final headerBg = AppTheme.surfaceSubtle(context, prefs);
    final rowH = AppTheme.rowHeight(prefs);

    return Column(
      children: [
        // Sticky Excel Header Row
        Container(
          height: rowH,
          decoration: BoxDecoration(
            color: headerBg,
            border: Border(
              top: BorderSide(color: borderColor),
              bottom: BorderSide(color: borderColor, width: 1.4),
            ),
          ),
          child: Row(
            children: [
              for (int c = 0; c < columns.length; c++)
                Expanded(
                  flex: columns[c].flex,
                  child: Container(
                    height: double.infinity,
                    alignment: columns[c].align == TextAlign.right
                        ? Alignment.centerRight
                        : (columns[c].align == TextAlign.center ? Alignment.center : Alignment.centerLeft),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: borderColor.withValues(alpha: 0.5))),
                    ),
                    child: Text(
                      columns[c].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTheme.scaled(11.5, prefs),
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary(context, prefs),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Body
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    emptyMessage,
                    style: TextStyle(
                      fontSize: AppTheme.scaled(13, prefs),
                      color: AppTheme.textSecondary(context, prefs),
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (ctx, idx) {
                    final cells = rows[idx];
                    final isEven = idx % 2 == 0;
                    return Container(
                      height: rowH + 2,
                      decoration: BoxDecoration(
                        color: isEven
                            ? AppTheme.cardBg(ctx, prefs)
                            : AppTheme.surfaceSubtle(ctx, prefs).withValues(alpha: 0.45),
                        border: Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.55))),
                      ),
                      child: Row(
                        children: [
                          for (int c = 0; c < columns.length; c++)
                            Expanded(
                              flex: columns[c].flex,
                              child: Container(
                                height: double.infinity,
                                alignment: columns[c].align == TextAlign.right
                                    ? Alignment.centerRight
                                    : (columns[c].align == TextAlign.center
                                        ? Alignment.center
                                        : Alignment.centerLeft),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  border: Border(right: BorderSide(color: borderColor.withValues(alpha: 0.35))),
                                ),
                                child: c < cells.length ? cells[c] : const SizedBox.shrink(),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}


import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/export/material_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_parse_utils.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../providers/material_state.dart';

/// Dedicated full-screen PDF Export & Live Preview hub for Material Ledger.
class PdfReportsScreen extends StatefulWidget {
  const PdfReportsScreen({super.key});

  @override
  State<PdfReportsScreen> createState() => _PdfReportsScreenState();
}

class _PdfReportsScreenState extends State<PdfReportsScreen> {
  String _category = AppStrings.catAll;
  String _supplier = 'All Suppliers';
  String _status = 'All Status';
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final filtered = state.items.where((i) {
      if (_category != AppStrings.catAll && i.category != _category) return false;
      if (_supplier != 'All Suppliers' && i.supplierName != _supplier) return false;
      if (_status != 'All Status' && i.paymentStatus != _status) return false;
      if (_range != null) {
        final d = DateParseUtils.dateOnly(i.date);
        if (d.isBefore(DateParseUtils.dateOnly(_range!.start)) || d.isAfter(DateParseUtils.dateOnly(_range!.end))) {
          return false;
        }
      }
      return true;
    }).toList();

    return Row(
      children: [
        // Left Filter Panel
        Container(
          width: AppTheme.isCompactScreen(context) ? 240 : 300,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context, prefs),
            border: Border(right: BorderSide(color: AppTheme.border(context, prefs))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PDF Report Builder', style: TextStyle(fontSize: AppTheme.scaled(16, prefs), fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              AppDropdown<String>(
                label: AppStrings.colCategory,
                value: _category,
                prefs: prefs,
                items: const [
                  DropdownMenuItem(value: AppStrings.catAll, child: Text('All Categories')),
                  DropdownMenuItem(value: AppStrings.catSequence, child: Text(AppStrings.catSequence)),
                  DropdownMenuItem(value: AppStrings.catBeads, child: Text(AppStrings.catBeads)),
                  DropdownMenuItem(value: AppStrings.catThread, child: Text(AppStrings.catThread)),
                ],
                onChanged: (v) => setState(() => _category = v ?? AppStrings.catAll),
              ),
              const SizedBox(height: 12),
              AppDropdown<String>(
                label: AppStrings.colSupplier,
                value: state.suppliers.any((s) => s.name == _supplier) ? _supplier : 'All Suppliers',
                prefs: prefs,
                items: [
                  const DropdownMenuItem(value: 'All Suppliers', child: Text('All Suppliers')),
                  ...state.suppliers.map((s) => DropdownMenuItem(value: s.name, child: Text(s.name))),
                ],
                onChanged: (v) => setState(() => _supplier = v ?? 'All Suppliers'),
              ),
              const SizedBox(height: 12),
              AppDropdown<String>(
                label: AppStrings.colStatus,
                value: _status,
                prefs: prefs,
                items: const [
                  DropdownMenuItem(value: 'All Status', child: Text('All Status')),
                  DropdownMenuItem(value: AppStrings.statusUnpaid, child: Text(AppStrings.statusUnpaid)),
                  DropdownMenuItem(value: AppStrings.statusPartial, child: Text(AppStrings.statusPartial)),
                  DropdownMenuItem(value: AppStrings.statusPaid, child: Text(AppStrings.statusPaid)),
                ],
                onChanged: (v) => setState(() => _status = v ?? 'All Status'),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final p = await showDateRangePicker(context: context, firstDate: DateTime(2015), lastDate: DateTime(2050), initialDateRange: _range);
                  if (p != null && mounted) setState(() => _range = p);
                },
                icon: const Icon(Icons.date_range_rounded, size: 16),
                label: Text(_range == null ? 'All Dates' : '${DateParseUtils.formatDmy(_range!.start)} → ${DateParseUtils.formatDmy(_range!.end)}'),
              ),
              const SizedBox(height: 16),
              Text('Matching Items: ${filtered.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _category = AppStrings.catAll;
                    _supplier = 'All Suppliers';
                    _status = 'All Status';
                    _range = null;
                  }),
                  child: const Text(AppStrings.btnResetFilters),
                ),
              ),
            ],
          ),
        ),
        // Live PDF Preview Pane
        Expanded(
          child: PdfPreview(
            canChangeOrientation: false,
            canChangePageFormat: false,
            build: (_) => MaterialPdfService.buildMaterialReportPdf(
              title: 'Material Ledger Report ($_category)',
              subtitle: '$_supplier • $_status',
              items: filtered,
              prefs: prefs,
            ),
          ),
        ),
      ],
    );
  }
}


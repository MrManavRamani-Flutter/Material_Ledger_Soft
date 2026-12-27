import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/database/backup_restore_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_confirm_dialog.dart';
import '../../core/widgets/app_shortcuts.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../core/widgets/excel_grid_table.dart';
import '../../providers/material_state.dart';

/// Full-screen Backup, Restore (.json & old .db), and Soft Trash recovery dashboard.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  String? _pendingJson;
  BackupPreview? _preview;
  String _selectedName = '';
  bool _busy = false;

  Future<void> _export(LedgerState state) async {
    setState(() => _busy = true);
    try {
      final jsonStr = await state.backupService.exportBackupJson();
      final bytes = utf8.encode(jsonStr);
      final stamp = DateFormat('dd-MMM-yyyy_HH-mm-ss').format(DateTime.now());
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Save Material Ledger Backup',
        fileName: 'MaterialLedger_Backup_$stamp.json',
        bytes: bytes,
      );
      if (uri != null && mounted) AppSnackBar.showSuccess(context, message: 'Backup saved: ${uri.toFilePath()}');
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, message: 'Backup failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile(LedgerState state) async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: AppStrings.btnChooseRestore,
        type: FileType.custom,
        allowedExtensions: ['json', 'txt', 'db'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final isSqlite = bytes.length >= 15 && ascii.decode(bytes.sublist(0, 15), allowInvalid: true) == 'SQLite format 3';
      final String content;
      if (picked.name.toLowerCase().endsWith('.db') || isSqlite) {
        final tmpDir = await getTemporaryDirectory();
        final tmp = File('${tmpDir.path}${Platform.pathSeparator}mat_legacy_${DateTime.now().millisecondsSinceEpoch}.db');
        try {
          await tmp.writeAsBytes(bytes, flush: true);
          content = await state.backupService.convertSqliteFileToJson(tmp.path);
        } finally {
          if (await tmp.exists()) await tmp.delete();
        }
      } else {
        content = utf8.decode(bytes);
      }
      final preview = state.backupService.verifyIntegrity(content);
      if (!preview.isValid) {
        if (mounted) AppSnackBar.showError(context, message: preview.error);
        return;
      }
      if (!mounted) return;
      setState(() {
        _pendingJson = content;
        _preview = preview;
        _selectedName = picked.name;
      });
      AppSnackBar.showSuccess(context, message: 'Verified "${picked.name}" (${preview.materialCount} materials).');
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, message: 'Invalid backup: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(LedgerState state, {required bool merge}) async {
    if (_pendingJson == null) return;
    final ok = await AppConfirmDialog.show(
      context,
      title: merge ? 'Confirm Smart Merge?' : 'Confirm Full Overwrite?',
      message: merge
          ? 'This will merge ${_preview?.materialCount ?? 0} materials and suppliers from "$_selectedName" into your existing database.'
          : 'WARNING: This will replace ALL existing materials, suppliers, products, and settings with "$_selectedName". This cannot be undone.',
      confirmLabel: merge ? 'Smart Merge' : 'Full Overwrite',
      confirmColor: merge ? AppTheme.parseColor(state.prefs.accentColorHex) : AppTheme.dangerRed,
      icon: merge ? Icons.merge_type_rounded : Icons.warning_amber_rounded,
      prefs: state.prefs,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await state.restoreBackupJson(_pendingJson!, merge: merge);
      if (mounted) {
        setState(() {
          _pendingJson = null;
          _preview = null;
          _selectedName = '';
        });
        AppSnackBar.showSuccess(context, message: AppStrings.msgRestored);
      }
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, message: 'Restore failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LedgerState>();
    final prefs = state.prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.save, () {
          if (!_busy) _export(state);
        }),
        AppShortcuts.action(prefs, ShortcutAction.openFile, () {
          if (!_busy) _pickFile(state);
        }),
      ]),
      child: Padding(
        padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Live Database Status Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context, prefs),
              borderRadius: BorderRadius.circular(prefs.borderRadius),
              border: Border.all(color: AppTheme.border(context, prefs)),
            ),
            child: Wrap(
              spacing: 24,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Database & Backup Center', style: TextStyle(fontSize: AppTheme.scaled(17, prefs), fontWeight: FontWeight.w800)),
                Text('Materials: ${state.items.length}', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                Text('Suppliers: ${state.suppliers.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Catalog Products: ${state.products.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Trash: ${state.trash.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Full-Width Responsive Export / Restore Row
          LayoutBuilder(
            builder: (ctx, c) {
              final narrow = c.maxWidth < 780;
              final exportCard = _card(
                context,
                prefs,
                title: 'Export Material Backup (.json)',
                subtitle: 'Creates a portable JSON snapshot of all Materials, Suppliers, Catalog & Theme Settings.',
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : () => _export(state),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: ShortcutButtonLabel(text: AppStrings.btnCreateBackup, action: ShortcutAction.save, prefs: prefs, onAccent: true),
                  style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                ),
              );
              final importCard = _card(
                context,
                prefs,
                title: 'Import / Restore (.json or Old .db)',
                subtitle: 'Supports Material Ledger JSON and legacy .json / .db SQLite backup files.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pickFile(state),
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: ShortcutButtonLabel(text: AppStrings.btnChooseRestore, action: ShortcutAction.openFile, prefs: prefs),
                    ),
                    if (_preview != null) ...[
                      const SizedBox(height: 10),
                      Text('File: $_selectedName (${_preview!.version})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('Items: ${_preview!.materialCount} • Suppliers: ${_preview!.supplierCount} • Products: ${_preview!.productCount}'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          ElevatedButton(
                            onPressed: _busy ? null : () => _restore(state, merge: true),
                            style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: AppTheme.contrastText(accent)),
                            child: const Text('Smart Merge'),
                          ),
                          ElevatedButton(
                            onPressed: _busy ? null : () => _restore(state, merge: false),
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.dangerRed, foregroundColor: Colors.white),
                            child: const Text('Full Overwrite'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [exportCard, const SizedBox(height: 12), importCard],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: exportCard),
                  const SizedBox(width: 16),
                  Expanded(child: importCard),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          // Full-Width Trash Excel Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.cardBg(context, prefs),
                borderRadius: BorderRadius.circular(prefs.borderRadius),
                border: Border.all(color: AppTheme.border(context, prefs)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Text('Soft-Deleted Trash (${state.trash.length})', style: TextStyle(fontSize: AppTheme.scaled(15, prefs), fontWeight: FontWeight.w800)),
                        const Spacer(),
                        if (state.trash.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await AppConfirmDialog.show(
                                context,
                                title: 'Empty Trash?',
                                message: 'Permanently delete all ${state.trash.length} item(s) in Trash? This cannot be undone.',
                                confirmLabel: 'Empty Trash',
                                confirmColor: AppTheme.dangerRed,
                                icon: Icons.delete_forever_rounded,
                                prefs: prefs,
                              );
                              if (!ok || !context.mounted) return;
                              await state.emptyTrash();
                              if (context.mounted) AppSnackBar.showInfo(context, message: 'Trash emptied.');
                            },
                            icon: const Icon(Icons.delete_forever_rounded, size: 16, color: AppTheme.dangerRed),
                            label: const Text('Empty Trash', style: TextStyle(color: AppTheme.dangerRed)),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ExcelGridTable(
                      prefs: prefs,
                      emptyMessage: 'Trash is empty.',
                      columns: const [
                        ExcelColumn(label: AppStrings.colId, flex: 7),
                        ExcelColumn(label: 'Deleted Record', flex: 50),
                        ExcelColumn(label: 'Deleted At', flex: 23),
                        ExcelColumn(label: AppStrings.colAction, flex: 20, align: TextAlign.center),
                      ],
                      rows: state.trash.map((t) {
                        return [
                          Text('#${t.id ?? "-"}'),
                          Text(t.title),
                          Text(DateFormat('dd-MM-yyyy HH:mm').format(t.deletedAt)),
                          Wrap(
                            spacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  if (t.id == null) return;
                                  final ok = await AppConfirmDialog.show(
                                    context,
                                    title: 'Restore Record?',
                                    message: 'Restore "${t.title}" back to your active ledger?',
                                    confirmLabel: 'Restore',
                                    icon: Icons.restore_rounded,
                                    prefs: prefs,
                                  );
                                  if (!ok || !context.mounted) return;
                                  await state.restoreFromTrash(t.id!);
                                  if (context.mounted) AppSnackBar.showSuccess(context, message: 'Record restored.');
                                },
                                child: const Text('Restore'),
                              ),
                              IconButton(
                                tooltip: 'Delete Permanently',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: const Icon(Icons.delete_forever_outlined, size: 16, color: AppTheme.dangerRed),
                                onPressed: () async {
                                  if (t.id == null) return;
                                  final ok = await AppConfirmDialog.show(
                                    context,
                                    title: 'Delete Permanently?',
                                    message: 'Permanently delete "${t.title}"? This cannot be undone.',
                                    confirmLabel: 'Delete',
                                    confirmColor: AppTheme.dangerRed,
                                    icon: Icons.delete_forever_rounded,
                                    prefs: prefs,
                                  );
                                  if (!ok || !context.mounted) return;
                                  await state.deleteTrashItem(t.id!);
                                  if (context.mounted) AppSnackBar.showInfo(context, message: 'Permanently deleted.');
                                },
                              ),
                            ],
                          ),
                        ];
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _card(BuildContext context, dynamic prefs, {required String title, required String subtitle, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context, prefs),
        borderRadius: BorderRadius.circular(prefs.borderRadius),
        border: Border.all(color: AppTheme.border(context, prefs)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: AppTheme.scaled(16, prefs), fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: AppTheme.scaled(12, prefs), color: AppTheme.textSecondary(context, prefs))),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

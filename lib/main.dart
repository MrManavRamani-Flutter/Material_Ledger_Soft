import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/backup_restore/backup_restore_screen.dart';
import 'features/materials/challans_screen.dart';
import 'features/materials/materials_sheet_screen.dart';
import 'features/reports/pdf_reports_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/suppliers/suppliers_catalog_screen.dart';
import 'providers/material_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => LedgerState(),
      child: const MaterialLedgerApp(),
    ),
  );
}

class MaterialLedgerApp extends StatefulWidget {
  const MaterialLedgerApp({super.key});

  @override
  State<MaterialLedgerApp> createState() => _MaterialLedgerAppState();
}

class _MaterialLedgerAppState extends State<MaterialLedgerApp> {
  bool _booted = false;

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<LedgerState>().prefs;
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(prefs),
      home: _booted
          ? const _MainShell()
          : SplashScreen(onReady: () => setState(() => _booted = true)),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<LedgerState>().prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    const pages = [
      MaterialsSheetScreen(),
      MaterialsSheetScreen(lockedCategory: AppStrings.catSequence),
      MaterialsSheetScreen(lockedCategory: AppStrings.catBeads),
      MaterialsSheetScreen(lockedCategory: AppStrings.catThread),
      ChallansScreen(),
      SuppliersCatalogScreen(),
      PdfReportsScreen(),
      BackupRestoreScreen(),
      SettingsScreen(),
    ];

    NavigationRailDestination navItem(IconData icon, IconData activeIcon, String label) {
      return NavigationRailDestination(
        icon: Tooltip(message: label, child: Icon(icon)),
        selectedIcon: Tooltip(message: label, child: Icon(activeIcon)),
        label: Text(label),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: false, // Icon-only sidebar; hover shows section name via Tooltip
            minWidth: 64,
            backgroundColor: AppTheme.cardBg(context, prefs),
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Tooltip(
                message: '${AppStrings.appTitle} ${AppStrings.versionLabel}',
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset('assets/icons/app_icon.png', width: 34, height: 34),
                    ),
                    const SizedBox(height: 4),
                    Text(AppStrings.versionLabel, style: TextStyle(fontSize: 10, color: AppTheme.textSecondary(context, prefs))),
                  ],
                ),
              ),
            ),
            selectedIconTheme: IconThemeData(color: accent),
            destinations: [
              navItem(Icons.inventory_2_outlined, Icons.inventory_2_rounded, AppStrings.navAllMaterials),
              navItem(Icons.auto_awesome_outlined, Icons.auto_awesome_rounded, AppStrings.navSequence),
              navItem(Icons.blur_circular_outlined, Icons.blur_circular_rounded, AppStrings.navBeads),
              navItem(Icons.line_style_outlined, Icons.line_style_rounded, AppStrings.navThread),
              navItem(Icons.receipt_long_outlined, Icons.receipt_long_rounded, AppStrings.navChallans),
              navItem(Icons.storefront_outlined, Icons.storefront_rounded, AppStrings.navSuppliers),
              navItem(Icons.picture_as_pdf_outlined, Icons.picture_as_pdf_rounded, AppStrings.navPdfReports),
              navItem(Icons.backup_outlined, Icons.backup_rounded, AppStrings.navBackup),
              navItem(Icons.palette_outlined, Icons.palette_rounded, AppStrings.navSettings),
            ],
          ),
          VerticalDivider(width: 1, color: AppTheme.border(context, prefs)),
          Expanded(child: pages[_index]),
        ],
      ),
    );
  }
}

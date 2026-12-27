import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_shortcuts.dart';
import 'features/auth/login_screen.dart';
import 'features/backup_restore/backup_restore_screen.dart';
import 'features/materials/challan_form_screen.dart';
import 'features/materials/challans_screen.dart';
import 'features/reports/pdf_reports_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/suppliers/suppliers_catalog_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/material_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LedgerState()),
      ],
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
    final auth = context.watch<AuthProvider>();
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(prefs),
      builder: (ctx, child) {
        final vp = AppTheme.viewportFactor(ctx);
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(
            textScaler: TextScaler.linear(vp),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: !_booted
          ? SplashScreen(onReady: () => setState(() => _booted = true))
          : auth.isLoading
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                )
              : !auth.isAuthenticated
                  ? const LoginScreen()
                  : const _MainShell(),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final auth = context.read<AuthProvider>();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      auth.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      auth.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<LedgerState>().prefs;
    final accent = AppTheme.parseColor(prefs.accentColorHex);
    final pages = [
      ChallansScreen(onAddChallan: () => setState(() => _index = 1)),
      const ChallanFormScreen(isEmbeddedTab: true),
      const SuppliersCatalogScreen(),
      const PdfReportsScreen(),
      const BackupRestoreScreen(),
      const SettingsScreen(),
    ];

    NavigationRailDestination navItem(IconData icon, IconData activeIcon, String label, ShortcutAction action, int number) {
      Widget buildIcon(IconData ic, {required bool selected}) {
        final iconColor = selected ? AppTheme.contrastText(accent) : AppTheme.textSecondary(context, prefs);
        if (!prefs.showShortcutHints) return Icon(ic, color: iconColor);
        return SizedBox(
          width: 34,
          height: 28,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(ic, color: iconColor),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSubtle(context, prefs),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: accent.withValues(alpha: 0.55), width: 0.8),
                  ),
                  child: Text(
                    '$number',
                    style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary(context, prefs)),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return NavigationRailDestination(
        icon: Tooltip(message: label, child: buildIcon(icon, selected: false)),
        selectedIcon: Tooltip(message: label, child: buildIcon(activeIcon, selected: true)),
        label: Text(label),
      );
    }

    return AppShortcutScope(
      bindings: AppShortcuts.merge([
        AppShortcuts.action(prefs, ShortcutAction.navChallans, () => setState(() => _index = 0)),
        AppShortcuts.action(prefs, ShortcutAction.navAddChallan, () => setState(() => _index = 1)),
        AppShortcuts.action(prefs, ShortcutAction.navSuppliers, () => setState(() => _index = 2)),
        AppShortcuts.action(prefs, ShortcutAction.navReports, () => setState(() => _index = 3)),
        AppShortcuts.action(prefs, ShortcutAction.navBackup, () => setState(() => _index = 4)),
        AppShortcuts.action(prefs, ShortcutAction.navSettings, () => setState(() => _index = 5)),
        AppShortcuts.action(prefs, ShortcutAction.showHelp, () => AppShortcuts.showHelpDialog(context, prefs)),
        AppShortcuts.mod(LogicalKeyboardKey.slash, () => AppShortcuts.showHelpDialog(context, prefs)),
      ]),
      child: Scaffold(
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
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Logout (${context.read<AuthProvider>().currentUser?.username ?? 'Operator'})',
                          icon: const Icon(Icons.logout_rounded, size: 20, color: Colors.redAccent),
                          onPressed: () => context.read<AuthProvider>().logout(),
                        ),
                        IconButton(
                          tooltip: 'Keyboard Shortcuts (${AppShortcuts.label(prefs, ShortcutAction.showHelp)})',
                          icon: const Icon(Icons.keyboard_rounded, size: 20),
                          onPressed: () => AppShortcuts.showHelpDialog(context, prefs),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              indicatorColor: accent,
              selectedIconTheme: IconThemeData(color: AppTheme.contrastText(accent)),
              unselectedIconTheme: IconThemeData(color: AppTheme.textSecondary(context, prefs)),
              destinations: [
                navItem(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Challans & Ledger (${AppShortcuts.label(prefs, ShortcutAction.navChallans)})', ShortcutAction.navChallans, 1),
                navItem(Icons.add_box_outlined, Icons.add_box_rounded, 'Add Challan (${AppShortcuts.label(prefs, ShortcutAction.navAddChallan)})', ShortcutAction.navAddChallan, 2),
                navItem(Icons.storefront_outlined, Icons.storefront_rounded, '${AppStrings.navSuppliers} (${AppShortcuts.label(prefs, ShortcutAction.navSuppliers)})', ShortcutAction.navSuppliers, 3),
                navItem(Icons.picture_as_pdf_outlined, Icons.picture_as_pdf_rounded, '${AppStrings.navPdfReports} (${AppShortcuts.label(prefs, ShortcutAction.navReports)})', ShortcutAction.navReports, 4),
                navItem(Icons.backup_outlined, Icons.backup_rounded, '${AppStrings.navBackup} (${AppShortcuts.label(prefs, ShortcutAction.navBackup)})', ShortcutAction.navBackup, 5),
                navItem(Icons.palette_outlined, Icons.palette_rounded, '${AppStrings.navSettings} (${AppShortcuts.label(prefs, ShortcutAction.navSettings)})', ShortcutAction.navSettings, 6),
              ],
            ),
            VerticalDivider(width: 1, color: AppTheme.border(context, prefs)),
            Expanded(child: pages[_index]),
          ],
        ),
      ),
    );
  }
}

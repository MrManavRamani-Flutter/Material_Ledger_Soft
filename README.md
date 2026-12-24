# Material Ledger

**Precision Embroidery Material, Challan & Supplier Hub** built with Flutter Desktop (`macOS` & `Windows`) and SQLite (`sqflite_common_ffi`).

---

## Key Features

- **All Materials Ledger (`MaterialsSheetScreen`)**
  - Clean 2-line header with search autocomplete, batch entry, PDF preview, Excel export, and collapsible cascading filters (`Supplier / Party`, `Material / Product`, `Status`, `Date Range`).
  - Dedicated 2nd-line category tabs (`All`, `Sequence`, `Beads`, `Thread`) with live KPI chips (`Items`, `Total`, `Paid`, `Due`).
  - **Smart Challan Visual Grouping**: Consecutive rows sharing the same **Date + Challan + Supplier + Category** display header fields only on the first row in both the UI grid, Excel export, and PDF reports.
- **Challan Register & Full-Screen Challan Editor (`ChallansScreen`, `ChallanFormScreen`)**
  - Add new multi-item challans, update existing challans, record partial/full payments, preview/print PDF invoices, and soft-delete challans to Trash.
  - Confirmation dialogs (`AppConfirmDialog`) on all updates, deletes, resets, and overwrite restores.
- **Suppliers & Product Catalog (`SuppliersCatalogScreen`)**
  - Manage supplier profiles (city, phone, GSTIN, paid/due balances) and global/supplier-specific product catalogs with fixed 1-meter/catalog rate locking.
- **PDF Reports & Preview (`PdfReportsScreen`, `MaterialPdfService`)**
  - Dedicated **Material Ledger** A4 PDF format with branded header card (company name, address, phone, GSTIN), 4-box KPI summary strip (`Total Entries`, `Total Amount`, `Total Paid`, `Balance Due`), styled table with `Specs` and status colors, same-challan grouping, editable header/footer, party-wise challan filter, and `Page X of Y` footer.
- **Sequential Default Index (`#`) & Multi-Line Wrapping**
  - Every data table (`Challans`, `Item-wise View`, `Challan Details`, `Suppliers`, `Supplier Products`) displays a sequential `#` index (`1, 2, 3...`) and wraps multi-line text cleanly without ellipsis.
- **Database, Backup & Restore (`BackupRestoreScreen`, `BackupRestoreService`)**
  - Export full `.json` snapshots, import `.json` or legacy `.db` SQLite files with integrity preview, choose **Smart Merge** or **Full Overwrite**, and recover items from **Soft-Deleted Trash**.
- **Theme Studio & Settings (`SettingsScreen`, `AppTheme`)**
  - 6 themes (`Midnight Slate` default, `Obsidian Charcoal`, `Nordic Deep Blue`, `Warm Espresso Dark`, `Warm Paper Light`, `Soft Porcelain Light`, plus `Classic Emerald Dark`), 12 accent colors + custom hex, live font scaling (`80%–130%`, default `95%`), UI density (`compact`, `standard`, `comfortable`), corner radius, and business/PDF branding.

---

## Database Schema & Typed Models

Every SQLite table defined in `lib/core/database/schema/db_schema.dart` has a dedicated immutable Dart model in `lib/models/`:

| SQLite Table (`DbTables`) | Dart Model (`lib/models/`) | Purpose |
|---|---|---|
| `material_items` | `MaterialEntry` (`material_entry.dart`) | Material & challan line items, quantities, rates, and payments |
| `material_products` | `MaterialProduct` (`material_product.dart`) | Global embroidery product catalog & default specs/rates |
| `suppliers` | `SupplierModel` (`supplier_model.dart`) | Supplier directory (contact, city, GSTIN, active status) |
| `supplier_products` | `SupplierProductModel` (`supplier_product.dart`) | Supplier-specific rates, specs, and default quantities |
| `app_settings` | `AppPreferences` (`app_preferences.dart`) | Theme, accent color, font scale, density, radius, and PDF branding |
| `deleted_entries` | `TrashEntry` (`trash_entry.dart`) | Soft-deleted records stored for one-click Trash recovery |
| *(Aggregated View)* | `ChallanSummary` (`challan_summary.dart`) | Grouped challan totals, paid/due balances, and status |

---

## Project Structure

```text
lib/
├── core/
│   ├── constants/        # AppStrings
│   ├── database/         # AppDatabase, BackupRestoreService, schema/db_schema.dart
│   ├── export/           # MaterialPdfService
│   ├── theme/            # AppTheme (multi-theme palettes & scaled TextTheme)
│   ├── utils/            # DateParseUtils
│   └── widgets/          # Reusable UI (AppConfirmDialog, AppPageHeader, AppStatChip,
│                         # AppStatusBadge, AppDropdown, AppTextField, ExcelGridTable, etc.)
├── features/
│   ├── backup_restore/   # BackupRestoreScreen
│   ├── materials/        # MaterialsSheetScreen, ChallansScreen, ChallanFormScreen,
│   │                     # AddMaterialBatchScreen, AddEditMaterialDialog, ChallanDetailsDialog
│   ├── reports/          # PdfReportsScreen
│   ├── settings/         # SettingsScreen
│   ├── splash/           # SplashScreen
│   └── suppliers/        # SuppliersCatalogScreen, SupplierFormScreen, SupplierProductBatchScreen
├── models/               # Typed models for all 6 DB tables + ChallanSummary
├── providers/            # LedgerState (ChangeNotifier)
└── main.dart             # App entry & 6-item NavigationRail shell
```

All Dart source files are kept modular and well under 1,000 lines per file.

---

## Development & Build

```bash
# Static analysis
flutter analyze

# Run unit & database tests
flutter test

# Build & install macOS release
flutter build macos --release
rm -rf "/Applications/Material Ledger.app"
cp -R "build/macos/Build/Products/Release/Material Ledger.app" "/Applications/Material Ledger.app"
```

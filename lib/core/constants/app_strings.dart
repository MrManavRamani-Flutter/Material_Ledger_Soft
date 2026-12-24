/// Centralized string repository for Material Ledger.
abstract final class AppStrings {
  static const String appTitle = 'Material Ledger';
  static const String appTagline = 'Precision Embroidery Materials, Challan & Supplier Hub';
  static const String versionLabel = 'v1.1.0';

  // Sidebar Navigation (Icon-only with hover tooltip)
  static const String navAllMaterials = 'All Materials';
  static const String navSequence = 'Sequence';
  static const String navBeads = 'Beads';
  static const String navThread = 'Thread';
  static const String navChallans = 'Challan Register';
  static const String navSuppliers = 'Suppliers & Catalog';
  static const String navPdfReports = 'PDF Reports & Preview';
  static const String navBackup = 'Backup & Restore';
  static const String navSettings = 'Theme & Settings';

  // Categories
  static const String catAll = 'All';
  static const String catSequence = 'Sequence';
  static const String catBeads = 'Beads';
  static const String catThread = 'Thread';

  // Payment Statuses
  static const String statusUnpaid = 'Unpaid';
  static const String statusPartial = 'Partial';
  static const String statusPaid = 'Paid';

  // Columns
  static const String colId = '#ID';
  static const String colDate = 'Date';
  static const String colChallan = 'Challan';
  static const String colSupplier = 'Supplier / Party';
  static const String colCategory = 'Category';
  static const String colProduct = 'Product';
  static const String colSpecs = 'Specs';
  static const String colQty = 'Qty';
  static const String colRate = 'Rate';
  static const String colAmount = 'Amount';
  static const String colPaid = 'Paid';
  static const String colDue = 'Due';
  static const String colStatus = 'Status';
  static const String colNotes = 'Notes';
  static const String colAction = 'Action';

  // Actions
  static const String btnAddMaterial = 'Add Material (Batch)';
  static const String btnAddSupplier = 'Add Supplier';
  static const String btnAddSupplierProducts = 'Multi-Product Entry';
  static const String btnAddProduct = 'Add Product';
  static const String btnSave = 'Save';
  static const String btnSaveAll = 'Save All';
  static const String btnUpdate = 'Update';
  static const String btnCancel = 'Cancel';
  static const String btnPdfPreview = 'PDF Preview';
  static const String btnExportExcel = 'Export Excel';
  static const String btnFilters = 'Filters';
  static const String btnHideFilters = 'Hide Filters';
  static const String btnResetFilters = 'Reset Filters';
  static const String btnCreateBackup = 'Create JSON Backup';
  static const String btnChooseRestore = 'Choose .json or .db File';
  static const String btnResetDefaults = 'Reset Defaults';

  // Alerts
  static const String msgSaved = 'Material record(s) saved.';
  static const String msgUpdated = 'Material record updated.';
  static const String msgDeleted = 'Moved to Trash.';
  static const String msgRestored = 'Database restored successfully.';
  static const String msgSettingsSaved = 'Theme & settings saved.';
  static const String msgNoData = 'No material records match the active filters.';

  // Splash
  static const String splashBoot = 'Initializing Material Ledger & local database...';
  static const String splashReady = 'Ready';
}

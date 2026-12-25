/// Typed SQLite schema constants for Material Ledger.
/// Zero raw string literals for tables or columns exist outside this file.
abstract final class DbSchema {
  static const int databaseVersion = 1;
  static const String databaseFileName = 'material_ledger.db';
}

abstract final class DbTables {
  static const String materialItems = 'material_items';
  static const String materialProducts = 'material_products';
  static const String suppliers = 'suppliers';
  static const String supplierProducts = 'supplier_products';
  static const String settings = 'app_settings';
  static const String trash = 'deleted_entries';
  static const String auth = 'auth_store';
}

abstract final class MaterialCols {
  static const String id = 'id';
  static const String challanNo = 'challan_no';
  static const String supplierName = 'supplier_name';
  static const String date = 'date';
  static const String category = 'category';
  static const String productName = 'product_name';
  static const String itemType = 'item_type';
  static const String mtr = 'mtr';
  static const String mm = 'mm';
  static const String qty = 'qty';
  static const String rate = 'rate';
  static const String amount = 'amount';
  static const String usedQty = 'used_qty';
  static const String paidAmount = 'paid_amount';
  static const String paymentStatus = 'payment_status';
  static const String paymentDate = 'payment_date';
  static const String notes = 'notes';
}

abstract final class ProductCols {
  static const String id = 'id';
  static const String name = 'name';
  static const String category = 'category';
  static const String defaultRate = 'default_rate';
  static const String unit = 'unit';
  static const String defaultMtr = 'default_mtr';
  static const String defaultMm = 'default_mm';
  static const String notes = 'notes';
  static const String isActive = 'is_active';
}

abstract final class SupplierCols {
  static const String id = 'id';
  static const String name = 'name';
  static const String defaultCategory = 'default_category';
  static const String phone = 'phone';
  static const String city = 'city';
  static const String gstNo = 'gst_no';
  static const String notes = 'notes';
  static const String isActive = 'is_active';
  static const String createdAt = 'created_at';
}

abstract final class SupplierProductCols {
  static const String id = 'id';
  static const String supplierName = 'supplier_name';
  static const String productId = 'product_id';
  static const String productName = 'product_name';
  static const String category = 'category';
  static const String rate = 'rate';
  static const String mtr = 'mtr';
  static const String mm = 'mm';
  static const String defaultQty = 'default_qty';
  static const String unit = 'unit';
  static const String notes = 'notes';
  static const String isActive = 'is_active';
  static const String createdAt = 'created_at';
}

abstract final class SettingsCols {
  static const String id = 'id';
  static const String companyName = 'company_name';
  static const String companyAddress = 'company_address';
  static const String companyPhone = 'company_phone';
  static const String companyGst = 'company_gst';
  static const String currencySymbol = 'currency_symbol';
  static const String themeMode = 'theme_mode';
  static const String accentColorHex = 'accent_color_hex';
  static const String fontScale = 'font_scale';
  static const String uiDensity = 'ui_density';
  static const String borderRadius = 'border_radius';
  static const String pdfFooterNote = 'pdf_footer_note';
  static const String shortcutBindings = 'shortcut_bindings';
  static const String showShortcutHints = 'show_shortcut_hints';
  static const String rateLockPassword = 'rate_lock_password';
}

abstract final class TrashCols {
  static const String id = 'id';
  static const String entryType = 'entry_type';
  static const String title = 'title';
  static const String payload = 'payload';
  static const String deletedAt = 'deleted_at';
}

abstract final class AuthCols {
  static const String key = 'auth_key';
  static const String value = 'auth_value';
}

abstract final class BackupKeys {
  static const String app = 'app';
  static const String version = 'version';
  static const String exportedAt = 'exported_at';
  static const String materialItems = 'material_items';
  static const String legacyMaterials = 'materials';
  static const String materialProducts = 'material_products';
  static const String suppliers = 'suppliers';
  static const String supplierProducts = 'supplier_products';
  static const String settings = 'app_settings';
  static const String legacySettings = 'settings';
  static const String trash = 'deleted_entries';
  static const String auth = 'auth_store';
}


/// SQLite schema definitions for Modules 1-5 (Offline-First Single Source of Truth).
/// All monetary values are integer Rupiah; normal stock is always stored in Pak.
abstract final class LocalSchema {
  static const int version = 7;

  static const List<String> createTableStatements = [
    // Module 1: Auth & Master Data
    '''
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      username TEXT NOT NULL UNIQUE,
      role TEXT NOT NULL CHECK(role IN ('bos', 'kru')),
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS warehouses (
      id INTEGER PRIMARY KEY,
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      address TEXT,
      phone TEXT,
      payable_balance INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS products (
      id INTEGER PRIMARY KEY,
      warehouse_id INTEGER REFERENCES warehouses(id),
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      description TEXT,
      pak_per_bal INTEGER NOT NULL CHECK(pak_per_bal > 0),
      pak_per_dus INTEGER,
      default_modal_pak INTEGER,
      default_sell_price_pak INTEGER NOT NULL,
      image_local_path TEXT,
      image_url TEXT,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS bs_categories (
      id INTEGER PRIMARY KEY,
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      default_warehouse_id INTEGER REFERENCES warehouses(id),
      deduction_value INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS vehicles (
      id INTEGER PRIMARY KEY,
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      plate_number TEXT,
      vehicle_type TEXT NOT NULL DEFAULT 'Box',
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS stores (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      code TEXT NOT NULL UNIQUE,
      qr_token TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      owner_name TEXT,
      phone TEXT,
      address TEXT,
      deposit_balance INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS store_product_prices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      store_id INTEGER NOT NULL REFERENCES stores(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      sell_price_pak INTEGER NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(store_id, product_id)
    )
    ''',

    // Module 2: Trip Lifecycle, Warehouse Purchases, Stock Ledger & Transfers
    '''
    CREATE TABLE IF NOT EXISTS trips (
      id INTEGER PRIMARY KEY,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_code TEXT NOT NULL UNIQUE,
      status TEXT NOT NULL CHECK(status IN ('prep', 'active', 'closed')),
      opening_cash INTEGER NOT NULL DEFAULT 0,
      primary_device_id TEXT,
      started_at TEXT,
      closed_at TEXT,
      created_by INTEGER NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS trip_vehicles (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      deduction_priority INTEGER NOT NULL,
      UNIQUE(trip_id, vehicle_id)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS warehouse_purchases (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
      invoice_no TEXT,
      source_type TEXT NOT NULL CHECK(source_type IN ('manual', 'ocr')),
      total_cost INTEGER,
      paid_amount INTEGER NOT NULL DEFAULT 0,
      payment_status TEXT NOT NULL DEFAULT 'paid' CHECK(payment_status IN ('paid', 'partial', 'unpaid')),
      bs_origin_total INTEGER NOT NULL DEFAULT 0,
      bs_credit_actual INTEGER NOT NULL DEFAULT 0,
      bs_variance INTEGER NOT NULL DEFAULT 0,
      purchased_at TEXT NOT NULL,
      created_by INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS warehouse_purchase_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      purchase_id INTEGER NOT NULL REFERENCES warehouse_purchases(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      qty_bal INTEGER NOT NULL DEFAULT 0,
      qty_pak_remainder INTEGER NOT NULL DEFAULT 0,
      qty_pak_total INTEGER NOT NULL,
      unit_cost_pak INTEGER,
      subtotal_cost INTEGER
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS stock_mutations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      direction TEXT NOT NULL CHECK(direction IN ('in', 'out')),
      type TEXT NOT NULL CHECK(type IN (
        'carry_over', 'purchase_in', 'transfer_in', 'transfer_out',
        'sale_out', 'revision_in', 'revision_out', 'transit_damage'
      )),
      qty_pak INTEGER NOT NULL CHECK(qty_pak > 0),
      unit_cost_pak INTEGER,
      reference_type TEXT NOT NULL,
      reference_id INTEGER NOT NULL,
      reason TEXT,
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS stock_transfers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      from_vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      to_vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      qty_pak INTEGER NOT NULL CHECK(qty_pak > 0),
      unit_cost_pak INTEGER,
      notes TEXT,
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',

    // Module 3: Visits, POS Invoices, BS Returns, Deposits, Payments, Expenses & Audit
    '''
    CREATE TABLE IF NOT EXISTS store_visits (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      store_id INTEGER NOT NULL REFERENCES stores(id),
      visit_mode TEXT NOT NULL CHECK(visit_mode IN ('new_sale', 'pay_receivable', 'bs_return_only')),
      entry_method TEXT NOT NULL CHECK(entry_method IN ('qr_scan', 'manual_code')),
      manual_code_reason TEXT,
      arrears_override_reason TEXT,
      started_at TEXT NOT NULL,
      ended_at TEXT,
      created_by INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS invoices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      store_id INTEGER NOT NULL REFERENCES stores(id),
      visit_id INTEGER NOT NULL REFERENCES store_visits(id),
      invoice_no TEXT NOT NULL UNIQUE,
      gross_total INTEGER NOT NULL,
      bs_deduction_total INTEGER NOT NULL DEFAULT 0,
      deposit_used INTEGER NOT NULL DEFAULT 0,
      net_payable INTEGER NOT NULL,
      paid_amount INTEGER NOT NULL DEFAULT 0,
      cash_received INTEGER NOT NULL DEFAULT 0,
      change_amount INTEGER NOT NULL DEFAULT 0,
      payment_status TEXT NOT NULL CHECK(payment_status IN ('paid', 'partial', 'unpaid')),
      due_date TEXT,
      is_revised INTEGER NOT NULL DEFAULT 0,
      printed_at TEXT,
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS invoice_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_id INTEGER NOT NULL REFERENCES invoices(id),
      product_id INTEGER NOT NULL REFERENCES products(id),
      qty_bal INTEGER NOT NULL DEFAULT 0,
      qty_pak_remainder INTEGER NOT NULL DEFAULT 0,
      qty_pak_total INTEGER NOT NULL,
      sell_price_pak INTEGER NOT NULL,
      subtotal INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS invoice_item_allocations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_item_id INTEGER NOT NULL REFERENCES invoice_items(id),
      vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
      qty_pak INTEGER NOT NULL,
      unit_cost_pak INTEGER
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS bs_returns (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      store_id INTEGER NOT NULL REFERENCES stores(id),
      visit_id INTEGER NOT NULL REFERENCES store_visits(id),
      invoice_id INTEGER REFERENCES invoices(id),
      total_bs_value INTEGER NOT NULL,
      deducted_to_invoice INTEGER NOT NULL DEFAULT 0,
      excess_to_deposit INTEGER NOT NULL DEFAULT 0,
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS bs_return_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      bs_return_id INTEGER NOT NULL REFERENCES bs_returns(id),
      bs_category_id INTEGER NOT NULL REFERENCES bs_categories(id),
      product_id INTEGER REFERENCES products(id),
      warehouse_id INTEGER REFERENCES warehouses(id),
      qty_pak INTEGER NOT NULL,
      unit_value INTEGER NOT NULL,
      subtotal_value INTEGER NOT NULL,
      notes TEXT
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS store_deposit_mutations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      store_id INTEGER NOT NULL REFERENCES stores(id),
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      direction TEXT NOT NULL CHECK(direction IN ('credit', 'debit')),
      amount INTEGER NOT NULL CHECK(amount > 0),
      reference_type TEXT NOT NULL,
      reference_id INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS payments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      store_id INTEGER NOT NULL REFERENCES stores(id),
      visit_id INTEGER REFERENCES store_visits(id),
      invoice_id INTEGER REFERENCES invoices(id),
      method TEXT NOT NULL CHECK(method IN ('cash', 'bank_transfer')),
      payment_scope TEXT NOT NULL CHECK(payment_scope IN ('new_invoice', 'old_receivable')),
      amount INTEGER NOT NULL,
      cash_received INTEGER NOT NULL DEFAULT 0,
      change_amount INTEGER NOT NULL DEFAULT 0,
      validation_status TEXT NOT NULL DEFAULT 'confirmed' CHECK(validation_status IN ('confirmed', 'pending', 'rejected')),
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS trip_expenses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      category TEXT NOT NULL,
      description TEXT NOT NULL,
      amount INTEGER NOT NULL CHECK(amount > 0),
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS audit_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      actor_id INTEGER NOT NULL,
      action TEXT NOT NULL,
      target_type TEXT NOT NULL,
      target_id INTEGER NOT NULL,
      reason TEXT NOT NULL,
      before_json TEXT,
      after_json TEXT,
      device_id TEXT NOT NULL,
      created_at TEXT NOT NULL
    )
    ''',

    // Module 4: Per-Warehouse Alias Dictionary & OCR Drafts
    '''
    CREATE TABLE IF NOT EXISTS product_aliases (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      server_id INTEGER UNIQUE,
      warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
      raw_alias TEXT NOT NULL,
      normalized_alias TEXT NOT NULL,
      product_id INTEGER NOT NULL REFERENCES products(id),
      created_at TEXT NOT NULL,
      UNIQUE(warehouse_id, normalized_alias)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS ocr_drafts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL REFERENCES trips(id),
      warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
      invoice_no TEXT,
      photo_path TEXT,
      raw_ocr_text TEXT NOT NULL,
      items_json TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft', 'finalized')),
      created_by INTEGER NOT NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',

    // Local Offline Sync & Session Tables
    '''
    CREATE TABLE IF NOT EXISTS trip_closings (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      client_uuid TEXT NOT NULL UNIQUE,
      trip_id INTEGER NOT NULL UNIQUE REFERENCES trips(id),
      opening_cash INTEGER NOT NULL DEFAULT 0,
      cash_new_invoices INTEGER NOT NULL DEFAULT 0,
      cash_old_receivables INTEGER NOT NULL DEFAULT 0,
      total_expenses INTEGER NOT NULL DEFAULT 0,
      kas_wajib_setor INTEGER NOT NULL DEFAULT 0,
      gross_revenue INTEGER NOT NULL DEFAULT 0,
      total_hpp INTEGER NOT NULL DEFAULT 0,
      gross_profit INTEGER NOT NULL DEFAULT 0,
      bs_variance_total INTEGER NOT NULL DEFAULT 0,
      crew_commission INTEGER NOT NULL DEFAULT 0,
      net_profit INTEGER NOT NULL DEFAULT 0,
      reconciliation_note TEXT,
      bs_recap_json TEXT NOT NULL,
      closed_by INTEGER NOT NULL,
      closed_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS sync_server_receipts (
      client_uuid TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id INTEGER NOT NULL,
      received_count INTEGER NOT NULL DEFAULT 1,
      first_received_at TEXT NOT NULL,
      last_received_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS sync_queue (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      client_uuid TEXT NOT NULL UNIQUE,
      entity_type TEXT NOT NULL,
      entity_id INTEGER NOT NULL,
      http_method TEXT NOT NULL,
      endpoint TEXT NOT NULL,
      payload_json TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'syncing', 'synced', 'failed')),
      retry_count INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      created_at TEXT NOT NULL,
      synced_at TEXT
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS local_session (
      id INTEGER PRIMARY KEY CHECK(id = 1),
      user_id INTEGER,
      user_name TEXT,
      role TEXT CHECK(role IN ('bos', 'kru')),
      auth_token TEXT,
      device_id TEXT NOT NULL,
      is_primary_writer INTEGER NOT NULL DEFAULT 1,
      is_online_simulated INTEGER NOT NULL DEFAULT 1,
      active_trip_id INTEGER,
      last_bootstrap_at TEXT
    )
    ''',
  ];

  static const List<String> createIndexStatements = [
    'CREATE INDEX IF NOT EXISTS idx_stock_mutations_lookup ON stock_mutations(trip_id, product_id, vehicle_id)',
    'CREATE INDEX IF NOT EXISTS idx_invoices_trip_store ON invoices(trip_id, store_id)',
    'CREATE INDEX IF NOT EXISTS idx_payments_trip_store ON payments(trip_id, store_id)',
    'CREATE INDEX IF NOT EXISTS idx_product_aliases_lookup ON product_aliases(warehouse_id, normalized_alias)',
    'CREATE INDEX IF NOT EXISTS idx_sync_queue_status ON sync_queue(status, created_at)',
    'CREATE UNIQUE INDEX IF NOT EXISTS idx_trips_client_uuid ON trips(client_uuid)',
  ];
}

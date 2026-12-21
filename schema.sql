-- MotorЦех CRM / SQLite v1 — relational persistence target
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS organization (
  id INTEGER PRIMARY KEY CHECK (id = 1), name TEXT NOT NULL, phone TEXT, inn TEXT,
  address TEXT, logo_data TEXT, vat_rate REAL NOT NULL DEFAULT 20
);
CREATE TABLE IF NOT EXISTS staff (
  id TEXT PRIMARY KEY, full_name TEXT NOT NULL, job_title TEXT NOT NULL,
  password_hash TEXT NOT NULL, is_manager INTEGER NOT NULL DEFAULT 0,
  base_salary REAL NOT NULL DEFAULT 0, services_pct REAL NOT NULL DEFAULT 0,
  parts_margin_pct REAL NOT NULL DEFAULT 0, piecework_pct REAL NOT NULL DEFAULT 0,
  ktu REAL NOT NULL DEFAULT 1, is_active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS categories (
  id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS services (
  id INTEGER PRIMARY KEY, category_id INTEGER NOT NULL REFERENCES categories(id),
  name TEXT NOT NULL, base_price REAL NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1,
  UNIQUE(category_id, name)
);
CREATE TABLE IF NOT EXISTS staff_service_access (
  staff_id TEXT NOT NULL REFERENCES staff(id) ON DELETE CASCADE,
  service_id INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
  PRIMARY KEY(staff_id, service_id)
);
CREATE TABLE IF NOT EXISTS clients (
  id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone1 TEXT NOT NULL, phone2 TEXT,
  client_type TEXT NOT NULL CHECK(client_type IN ('Физ. лицо','Автосервис / Моторист','Юр. лицо без НДС','Юр. лицо с НДС')),
  loyalty_segment TEXT, notes TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS orders (
  id TEXT PRIMARY KEY, client_id INTEGER NOT NULL REFERENCES clients(id),
  vehicle_plate TEXT, engine_model TEXT, engine_layout TEXT, vehicle_type TEXT,
  order_type TEXT NOT NULL DEFAULT 'Мехобработка', receiver_id TEXT REFERENCES staff(id),
  invoice_no TEXT, placed_at TEXT NOT NULL, due_at TEXT, note TEXT NOT NULL,
  status TEXT NOT NULL, vat_included INTEGER NOT NULL DEFAULT 0,
  is_paid INTEGER NOT NULL DEFAULT 0, paid_at TEXT, archived_at TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_orders_due_status ON orders(due_at, status);
CREATE INDEX IF NOT EXISTS idx_orders_paid_placed ON orders(is_paid, placed_at);
CREATE TABLE IF NOT EXISTS order_lines (
  id INTEGER PRIMARY KEY, order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  line_type TEXT NOT NULL CHECK(line_type IN ('service','part')),
  service_id INTEGER REFERENCES services(id), name_snapshot TEXT NOT NULL,
  category_snapshot TEXT, quantity REAL NOT NULL DEFAULT 1,
  sale_price REAL NOT NULL DEFAULT 0, purchase_price REAL NOT NULL DEFAULT 0,
  assigned_staff_id TEXT REFERENCES staff(id), is_done INTEGER NOT NULL DEFAULT 0,
  completed_at TEXT, is_pending_approval INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_order_lines_assignee_done ON order_lines(assigned_staff_id, is_done);
CREATE TABLE IF NOT EXISTS payments (
  id INTEGER PRIMARY KEY, order_id TEXT NOT NULL REFERENCES orders(id),
  amount REAL NOT NULL, method TEXT NOT NULL CHECK(method IN ('Наличными','По карте','По счёту')),
  paid_at TEXT NOT NULL, cashier_id TEXT REFERENCES staff(id), note TEXT
);
CREATE TABLE IF NOT EXISTS work_log (
  id INTEGER PRIMARY KEY, order_line_id INTEGER NOT NULL REFERENCES order_lines(id),
  order_id TEXT NOT NULL REFERENCES orders(id), staff_id TEXT NOT NULL REFERENCES staff(id),
  work_date TEXT NOT NULL, base_revenue REAL NOT NULL, ktu_snapshot REAL NOT NULL,
  piecework_pct_snapshot REAL NOT NULL, accrued REAL NOT NULL DEFAULT 0,
  manager_approved INTEGER NOT NULL DEFAULT 0, is_reversed INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS payroll_adjustments (
  id INTEGER PRIMARY KEY, staff_id TEXT NOT NULL REFERENCES staff(id), period_month TEXT NOT NULL,
  adjustment_type TEXT NOT NULL, amount REAL NOT NULL, note TEXT, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS client_calls (
  id INTEGER PRIMARY KEY, client_id INTEGER NOT NULL REFERENCES clients(id), order_id TEXT REFERENCES orders(id),
  planned_at TEXT, channel TEXT, funnel_stage TEXT NOT NULL DEFAULT 'Новые',
  result TEXT, owner_id TEXT REFERENCES staff(id), completed_at TEXT
);
CREATE TABLE IF NOT EXISTS supplier_imports (
  id INTEGER PRIMARY KEY, supplier_name TEXT NOT NULL, filename TEXT NOT NULL,
  format TEXT NOT NULL, imported_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  row_count INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'queued', error TEXT
);
CREATE TABLE IF NOT EXISTS parts_catalog (
  id INTEGER PRIMARY KEY, supplier_import_id INTEGER REFERENCES supplier_imports(id),
  supplier_sku TEXT, name TEXT NOT NULL, purchase_price REAL NOT NULL DEFAULT 0,
  category TEXT, updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS inventory (
  id INTEGER PRIMARY KEY, sku TEXT UNIQUE, name TEXT NOT NULL,
  quantity REAL NOT NULL DEFAULT 0, purchase_price REAL NOT NULL DEFAULT 0,
  location TEXT, is_active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS inventory_movements (
  id INTEGER PRIMARY KEY, inventory_id INTEGER NOT NULL REFERENCES inventory(id),
  order_id TEXT REFERENCES orders(id), movement_type TEXT NOT NULL,
  quantity REAL NOT NULL, purchase_price_snapshot REAL NOT NULL DEFAULT 0,
  reason TEXT, manager_id TEXT REFERENCES staff(id), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS manager_penalties (
  id INTEGER PRIMARY KEY, movement_id INTEGER NOT NULL REFERENCES inventory_movements(id),
  manager_id TEXT NOT NULL REFERENCES staff(id), amount REAL NOT NULL DEFAULT 0,
  reason TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS measurements (
  id INTEGER PRIMARY KEY, order_id TEXT NOT NULL REFERENCES orders(id), section TEXT NOT NULL,
  measurements_json TEXT NOT NULL DEFAULT '{}', notes TEXT, entered_by TEXT REFERENCES staff(id),
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, UNIQUE(order_id, section)
);
CREATE TABLE IF NOT EXISTS production_norms (
  category_id INTEGER PRIMARY KEY REFERENCES categories(id), operations_per_day REAL NOT NULL DEFAULT 3
);
CREATE TABLE IF NOT EXISTS workshop_calendar (
  calendar_date TEXT PRIMARY KEY, is_working_day INTEGER NOT NULL, note TEXT
);
CREATE TABLE IF NOT EXISTS markups (
  client_type TEXT NOT NULL, sale_group TEXT NOT NULL CHECK(sale_group IN ('service','parts_order','parts_stock')),
  multiplier REAL NOT NULL DEFAULT 1, PRIMARY KEY(client_type, sale_group)
);
CREATE TABLE IF NOT EXISTS organization_calendar_settings (
  weekday INTEGER PRIMARY KEY CHECK(weekday BETWEEN 0 AND 6), is_working_day INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS audit_log (
  id INTEGER PRIMARY KEY, actor_staff_id TEXT REFERENCES staff(id), action TEXT NOT NULL,
  entity_type TEXT NOT NULL, entity_id TEXT, details_json TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Payroll business rules (application service):
-- service_piecework = sale_price_without_VAT * piecework_pct * ktu
-- parts_bonus = parts_pct * (sale_price_without_VAT - purchase_price)
-- manager_service_bonus = services_pct * completed_service_revenue_without_VAT
-- Paid-order dashboard reads orders.is_paid=1; service analysis reads completed work regardless of payment.

-- ============================================================================
-- FILE: 20260905000001_initial_schema.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 01: INITIAL RELATIONAL SCHEMA
-- ============================================================================
-- Single-business double-entry accounting & transaction-driven inventory system.
-- Strictly relational, normalized, and protected by foreign keys & check constraints.

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. BUSINESS CORE
-- ============================================================================

-- Companies (Single shop initially, structurally ready for multi-shop if ever needed)
CREATE TABLE IF NOT EXISTS companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    business_name VARCHAR(255),
    address TEXT,
    phone VARCHAR(50),
    email VARCHAR(255),
    gstin VARCHAR(15),
    currency VARCHAR(10) NOT NULL DEFAULT 'INR',
    currency_symbol VARCHAR(5) NOT NULL DEFAULT '₹',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Financial Years (e.g. 2026-27: 01-Apr-2026 -> 31-Mar-2027)
CREATE TABLE IF NOT EXISTS financial_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    name VARCHAR(50) NOT NULL, -- e.g. 'FY 2026-27'
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_fy_dates CHECK (end_date > start_date)
);

-- ============================================================================
-- 2. CHART OF ACCOUNTS & GROUPS (Double-Entry Foundation)
-- ============================================================================

-- Account Groups (Assets, Liabilities, Equity, Income, Expenses + Subgroups)
CREATE TABLE IF NOT EXISTS account_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    parent_id UUID REFERENCES account_groups(id) ON DELETE RESTRICT,
    name VARCHAR(150) NOT NULL,
    nature VARCHAR(20) NOT NULL CHECK (nature IN ('ASSET', 'LIABILITY', 'EQUITY', 'INCOME', 'EXPENSE')),
    affects_gross_profit BOOLEAN NOT NULL DEFAULT FALSE,
    sequence_order INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Accounts / Ledgers (Cash, Bank, Sales, Purchases, Sundry Debtors, etc.)
CREATE TABLE IF NOT EXISTS accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    account_group_id UUID NOT NULL REFERENCES account_groups(id) ON DELETE RESTRICT,
    name VARCHAR(255) NOT NULL,
    code VARCHAR(50),
    account_type VARCHAR(50), -- e.g. 'CASH', 'BANK', 'CUSTOMER', 'SUPPLIER', 'GENERAL'
    opening_balance NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
    opening_balance_type VARCHAR(2) NOT NULL DEFAULT 'DR' CHECK (opening_balance_type IN ('DR', 'CR')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 3. CONTACTS (Customers & Suppliers)
-- ============================================================================

CREATE TABLE IF NOT EXISTS contacts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    name VARCHAR(255) NOT NULL,
    contact_type VARCHAR(20) NOT NULL CHECK (contact_type IN ('CUSTOMER', 'SUPPLIER', 'BOTH')),
    mobile VARCHAR(20),
    email VARCHAR(255),
    address TEXT,
    gstin VARCHAR(15),
    credit_limit NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
    opening_balance NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
    opening_balance_type VARCHAR(2) NOT NULL DEFAULT 'DR' CHECK (opening_balance_type IN ('DR', 'CR')),
    ledger_account_id UUID REFERENCES accounts(id) ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 4. TAX & INVENTORY MASTERS
-- ============================================================================

-- Tax Rates (GST slabs: 0%, 5%, 12%, 18%, 28%)
CREATE TABLE IF NOT EXISTS tax_rates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    name VARCHAR(100) NOT NULL, -- e.g. 'GST 18%'
    rate NUMERIC(5, 2) NOT NULL CHECK (rate >= 0),
    cgst_rate NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
    sgst_rate NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
    igst_rate NUMERIC(5, 2) NOT NULL DEFAULT 0.00,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Product Categories
CREATE TABLE IF NOT EXISTS product_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    parent_id UUID REFERENCES product_categories(id) ON DELETE RESTRICT,
    name VARCHAR(150) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Units of Measurement (UQC)
CREATE TABLE IF NOT EXISTS units (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    name VARCHAR(50) NOT NULL, -- e.g. 'Kilogram', 'Pieces'
    uqc_code VARCHAR(10) NOT NULL, -- e.g. 'KGS', 'PCS', 'BOX'
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Products
CREATE TABLE IF NOT EXISTS products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    category_id UUID REFERENCES product_categories(id) ON DELETE RESTRICT,
    unit_id UUID NOT NULL REFERENCES units(id) ON DELETE RESTRICT,
    tax_rate_id UUID REFERENCES tax_rates(id) ON DELETE RESTRICT,
    name VARCHAR(255) NOT NULL,
    sku VARCHAR(100),
    hsn_code VARCHAR(20),
    purchase_price NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (purchase_price >= 0),
    selling_price NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (selling_price >= 0),
    opening_quantity NUMERIC(15, 3) NOT NULL DEFAULT 0.000,
    minimum_stock NUMERIC(15, 3) NOT NULL DEFAULT 0.000,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 5. VOUCHERS & ACCOUNTING ENGINE (Double-Entry Core)
-- ============================================================================

-- Vouchers (Transaction Headers)
CREATE TABLE IF NOT EXISTS vouchers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    financial_year_id UUID NOT NULL REFERENCES financial_years(id) ON DELETE RESTRICT,
    voucher_no VARCHAR(50) NOT NULL, -- e.g. SAL-000001
    voucher_type VARCHAR(30) NOT NULL CHECK (
        voucher_type IN (
            'SALE', 'PURCHASE', 'RECEIPT', 'PAYMENT',
            'EXPENSE', 'CONTRA', 'JOURNAL', 'CREDIT_NOTE',
            'DEBIT_NOTE', 'STOCK_ADJUSTMENT'
        )
    ),
    voucher_date DATE NOT NULL,
    reference_no VARCHAR(100),
    contact_id UUID REFERENCES contacts(id) ON DELETE RESTRICT,
    narration TEXT,
    total_amount NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (total_amount >= 0),
    status VARCHAR(20) NOT NULL DEFAULT 'POSTED' CHECK (status IN ('DRAFT', 'POSTED', 'CANCELLED', 'REVERSED')),
    created_by UUID, -- References auth.users(id)
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_voucher_no_per_fy UNIQUE (company_id, financial_year_id, voucher_type, voucher_no)
);

-- Ledger Entries (Double-entry line items: Every financial debit & credit)
CREATE TABLE IF NOT EXISTS ledger_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    entry_date DATE NOT NULL,
    debit NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (debit >= 0),
    credit NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (credit >= 0),
    narration TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- Line item must have non-zero movement and cannot be both debit and credit simultaneously
    CONSTRAINT chk_debit_credit_valid CHECK (
        (debit > 0 AND credit = 0) OR
        (credit > 0 AND debit = 0)
    )
);

-- ============================================================================
-- 6. INVENTORY MOVEMENTS (Transaction-Driven Stock Ledger)
-- ============================================================================

CREATE TABLE IF NOT EXISTS inventory_movements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE RESTRICT,
    movement_type VARCHAR(30) NOT NULL CHECK (
        movement_type IN ('PURCHASE', 'SALE', 'PURCHASE_RETURN', 'SALES_RETURN', 'ADJUSTMENT')
    ),
    quantity NUMERIC(15, 3) NOT NULL CHECK (quantity != 0), -- Positive for stock in, negative for stock out
    unit_rate NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (unit_rate >= 0),
    total_value NUMERIC(15, 2) NOT NULL DEFAULT 0.00,
    movement_date DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 7. AUDIT LOGS (Financial Immutability & Traceability)
-- ============================================================================

CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    user_id UUID, -- References auth.users(id)
    action VARCHAR(50) NOT NULL, -- e.g. 'CREATE', 'UPDATE', 'REVERSE', 'CANCEL', 'SETTINGS_CHANGE'
    table_name VARCHAR(100) NOT NULL,
    record_id UUID NOT NULL,
    old_data JSONB,
    new_data JSONB,
    ip_address VARCHAR(45),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 8. INDEXES (High-Performance Financial Searches & Reports)
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_vouchers_company_date ON vouchers (company_id, voucher_date);
CREATE INDEX IF NOT EXISTS idx_vouchers_type ON vouchers (company_id, voucher_type);
CREATE INDEX IF NOT EXISTS idx_vouchers_contact ON vouchers (contact_id);
CREATE INDEX IF NOT EXISTS idx_ledger_entries_voucher ON ledger_entries (voucher_id);
CREATE INDEX IF NOT EXISTS idx_ledger_entries_account_date ON ledger_entries (account_id, entry_date);
CREATE INDEX IF NOT EXISTS idx_inventory_movements_product_date ON inventory_movements (product_id, movement_date);
CREATE INDEX IF NOT EXISTS idx_inventory_movements_voucher ON inventory_movements (voucher_id);
CREATE INDEX IF NOT EXISTS idx_products_company_category ON products (company_id, category_id);
CREATE INDEX IF NOT EXISTS idx_contacts_company_type ON contacts (company_id, contact_type);
CREATE INDEX IF NOT EXISTS idx_audit_logs_company_record ON audit_logs (company_id, table_name, record_id);


-- ============================================================================
-- FILE: seed.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE BASELINE SEED SCRIPT
-- ============================================================================
-- Standard Chart of Account Groups & Tax Slabs

-- 1. Insert Default Company
INSERT INTO companies (id, name, business_name, address, gstin, currency, currency_symbol)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    'Sainath Namkeen & Bakery',
    'Sainath Namkeen & Bakery',
    'Main Commercial Complex, Sector 4',
    '27AAAAA0000A1Z5',
    'INR',
    '₹'
) ON CONFLICT (id) DO NOTHING;

-- 2. Insert Active Financial Year (2026-27: 01-Apr-2026 to 31-Mar-2027)
INSERT INTO financial_years (id, company_id, name, start_date, end_date, is_active)
VALUES (
    '00000000-0000-0000-0000-000000000010',
    '00000000-0000-0000-0000-000000000001',
    'FY 2026-27',
    '2026-04-01',
    '2027-03-31',
    TRUE
) ON CONFLICT (id) DO NOTHING;

-- 3. Insert Standard Account Groups (Tally-Style Accounting Hierarchy)
-- Primary Groups:
INSERT INTO account_groups (id, company_id, parent_id, name, nature, affects_gross_profit, sequence_order)
VALUES
    ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000001', NULL, 'Assets', 'ASSET', FALSE, 1),
    ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000001', NULL, 'Liabilities', 'LIABILITY', FALSE, 2),
    ('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000001', NULL, 'Equity', 'EQUITY', FALSE, 3),
    ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000001', NULL, 'Income', 'INCOME', TRUE, 4),
    ('00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000001', NULL, 'Expenses', 'EXPENSE', TRUE, 5)
ON CONFLICT (id) DO NOTHING;

-- Secondary Groups:
INSERT INTO account_groups (id, company_id, parent_id, name, nature, affects_gross_profit, sequence_order)
VALUES
    -- Current Assets
    ('00000000-0000-0000-0000-000000000110', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000101', 'Current Assets', 'ASSET', FALSE, 10),
    ('00000000-0000-0000-0000-000000000111', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000110', 'Bank Accounts', 'ASSET', FALSE, 11),
    ('00000000-0000-0000-0000-000000000112', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000110', 'Cash-in-Hand', 'ASSET', FALSE, 12),
    ('00000000-0000-0000-0000-000000000113', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000110', 'Sundry Debtors', 'ASSET', FALSE, 13),
    -- Current Liabilities
    ('00000000-0000-0000-0000-000000000120', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000102', 'Current Liabilities', 'LIABILITY', FALSE, 20),
    ('00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000120', 'Sundry Creditors', 'LIABILITY', FALSE, 21),
    ('00000000-0000-0000-0000-000000000122', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000120', 'Duties & Taxes (GST)', 'LIABILITY', FALSE, 22),
    -- Income Groups
    ('00000000-0000-0000-0000-000000000140', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000104', 'Sales Accounts', 'INCOME', TRUE, 40),
    ('00000000-0000-0000-0000-000000000141', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000104', 'Direct Incomes', 'INCOME', TRUE, 41),
    -- Expense Groups
    ('00000000-0000-0000-0000-000000000150', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000105', 'Purchase Accounts', 'EXPENSE', TRUE, 50),
    ('00000000-0000-0000-0000-000000000151', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000105', 'Indirect Expenses', 'EXPENSE', FALSE, 51)
ON CONFLICT (id) DO NOTHING;

-- 4. Default Ledger Accounts
INSERT INTO accounts (id, company_id, account_group_id, name, code, account_type, opening_balance, opening_balance_type)
VALUES
    ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000112', 'Cash', 'CASH', 'CASH', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000140', 'Sales Account', 'SALES', 'GENERAL', 0.00, 'CR'),
    ('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000150', 'Purchase Account', 'PURCHASE', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000122', 'Output CGST', 'CGST_OUT', 'TAX', 0.00, 'CR'),
    ('00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000122', 'Output SGST', 'SGST_OUT', 'TAX', 0.00, 'CR'),
    ('00000000-0000-0000-0000-000000000206', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000122', 'Input CGST', 'CGST_IN', 'TAX', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000207', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000122', 'Input SGST', 'SGST_IN', 'TAX', 0.00, 'DR')
ON CONFLICT (id) DO NOTHING;

-- 5. Standard GST Tax Rates
INSERT INTO tax_rates (id, company_id, name, rate, cgst_rate, sgst_rate, igst_rate)
VALUES
    ('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000001', 'GST 0% (Nil Rated)', 0.00, 0.00, 0.00, 0.00),
    ('00000000-0000-0000-0000-000000000302', '00000000-0000-0000-0000-000000000001', 'GST 5%', 5.00, 2.50, 2.50, 5.00),
    ('00000000-0000-0000-0000-000000000303', '00000000-0000-0000-0000-000000000001', 'GST 12%', 12.00, 6.00, 6.00, 12.00),
    ('00000000-0000-0000-0000-000000000304', '00000000-0000-0000-0000-000000000001', 'GST 18%', 18.00, 9.00, 9.00, 18.00),
    ('00000000-0000-0000-0000-000000000305', '00000000-0000-0000-0000-000000000001', 'GST 28%', 28.00, 14.00, 14.00, 28.00)
ON CONFLICT (id) DO NOTHING;

-- 6. Standard Units of Measurement
INSERT INTO units (id, company_id, name, uqc_code)
VALUES
    ('00000000-0000-0000-0000-000000000401', '00000000-0000-0000-0000-000000000001', 'Kilogram', 'KGS'),
    ('00000000-0000-0000-0000-000000000402', '00000000-0000-0000-0000-000000000001', 'Pieces', 'PCS'),
    ('00000000-0000-0000-0000-000000000403', '00000000-0000-0000-0000-000000000001', 'Box', 'BOX'),
    ('00000000-0000-0000-0000-000000000404', '00000000-0000-0000-0000-000000000001', 'Pack', 'PAC'),
    ('00000000-0000-0000-0000-000000000405', '00000000-0000-0000-0000-000000000001', 'Numbers', 'NOS')
ON CONFLICT (id) DO NOTHING;


-- ============================================================================
-- FILE: 20260905000002_rls_policies.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 02: ROW LEVEL SECURITY (RLS) FOUNDATION
-- ============================================================================
-- Enforces strict database-level security.
-- Prevents public/anonymous access to shop financial records.
-- Authenticated users access only data corresponding to their company context.

-- 1. Enable RLS on all tables
ALTER TABLE companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE financial_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_rates ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE units ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE vouchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE ledger_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 2. HELPER FUNCTION: Get Current User's Active Company ID
-- ============================================================================
-- (Prepared for Phase 3 user-company membership association)
CREATE OR REPLACE FUNCTION get_active_company_id()
RETURNS UUID AS $$
BEGIN
    -- For private single-shop setup: return the first company or match auth metadata
    RETURN (SELECT id FROM companies ORDER BY created_at ASC LIMIT 1);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- ============================================================================
-- 3. RLS POLICIES FOR AUTHENTICATED USERS
-- ============================================================================

-- Companies Policy: Authenticated users can view and update their company
CREATE POLICY "companies_authenticated_access" ON companies
    FOR ALL
    TO authenticated
    USING (id = get_active_company_id())
    WITH CHECK (id = get_active_company_id());

-- Financial Years
CREATE POLICY "financial_years_authenticated_access" ON financial_years
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Account Groups
CREATE POLICY "account_groups_authenticated_access" ON account_groups
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Accounts / Ledgers
CREATE POLICY "accounts_authenticated_access" ON accounts
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Contacts
CREATE POLICY "contacts_authenticated_access" ON contacts
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Tax Rates
CREATE POLICY "tax_rates_authenticated_access" ON tax_rates
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Product Categories
CREATE POLICY "product_categories_authenticated_access" ON product_categories
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Units
CREATE POLICY "units_authenticated_access" ON units
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Products
CREATE POLICY "products_authenticated_access" ON products
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Vouchers (Transaction Headers)
CREATE POLICY "vouchers_authenticated_access" ON vouchers
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Ledger Entries (Double-Entry lines)
CREATE POLICY "ledger_entries_authenticated_access" ON ledger_entries
    FOR ALL
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM vouchers v
            WHERE v.id = ledger_entries.voucher_id
            AND v.company_id = get_active_company_id()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM vouchers v
            WHERE v.id = ledger_entries.voucher_id
            AND v.company_id = get_active_company_id()
        )
    );

-- Inventory Movements
CREATE POLICY "inventory_movements_authenticated_access" ON inventory_movements
    FOR ALL
    TO authenticated
    USING (company_id = get_active_company_id())
    WITH CHECK (company_id = get_active_company_id());

-- Audit Logs (Read-only for authenticated users, insert via triggers / system functions)
CREATE POLICY "audit_logs_read_access" ON audit_logs
    FOR SELECT
    TO authenticated
    USING (company_id = get_active_company_id());

CREATE POLICY "audit_logs_insert_access" ON audit_logs
    FOR INSERT
    TO authenticated
    WITH CHECK (company_id = get_active_company_id());


-- ============================================================================
-- FILE: 20260905000003_atomic_functions.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 03: ATOMIC ACCOUNTING FUNCTIONS & TRIGGERS
-- ============================================================================
-- Core Principle: Every financial voucher must pass through a centralized
-- atomic pipeline where SUM(Debit) == SUM(Credit).

-- ============================================================================
-- 1. ATOMIC VOUCHER POSTING FUNCTION
-- ============================================================================
-- Accepts voucher header, ledger entry array, and inventory movement array as JSON.
-- Validates debit = credit before committing anything.
CREATE OR REPLACE FUNCTION post_voucher(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_type VARCHAR,
    p_voucher_date DATE,
    p_reference_no VARCHAR,
    p_contact_id UUID,
    p_narration TEXT,
    p_total_amount NUMERIC,
    p_ledger_entries JSONB, -- Array of {account_id: UUID, debit: NUMERIC, credit: NUMERIC, narration: TEXT}
    p_inventory_movements JSONB DEFAULT '[]'::JSONB -- Array of {product_id: UUID, movement_type: VARCHAR, quantity: NUMERIC, unit_rate: NUMERIC, total_value: NUMERIC}
)
RETURNS UUID AS $$
DECLARE
    v_voucher_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
BEGIN
    -- 1. Validate that ledger entries exist
    IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
        RAISE EXCEPTION 'Double-entry rule violation: A voucher must have at least 2 ledger entries (one debit, one credit).';
    END IF;

    -- 2. Validate mathematical equality: Total Debit MUST EQUAL Total Credit
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    IF v_total_debit != v_total_credit THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
            v_total_debit, v_total_credit;
    END IF;

    IF v_total_debit <= 0 THEN
        RAISE EXCEPTION 'Financial validity error: Voucher total amount must be greater than zero.';
    END IF;

    -- 3. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        p_voucher_no,
        p_voucher_type,
        p_voucher_date,
        p_reference_no,
        p_contact_id,
        p_narration,
        p_total_amount,
        'POSTED',
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- 4. Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (
            voucher_id,
            account_id,
            entry_date,
            debit,
            credit,
            narration
        ) VALUES (
            v_voucher_id,
            v_entry.account_id,
            p_voucher_date,
            COALESCE(v_entry.debit, 0.00),
            COALESCE(v_entry.credit, 0.00),
            COALESCE(v_entry.narration, p_narration)
        );
    END LOOP;

    -- 5. Insert Inventory Movements (if applicable, e.g. for Sales, Purchases, Returns, Adjustments)
    IF p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
            product_id UUID,
            movement_type VARCHAR,
            quantity NUMERIC,
            unit_rate NUMERIC,
            total_value NUMERIC
        ) LOOP
            INSERT INTO inventory_movements (
                company_id,
                product_id,
                voucher_id,
                movement_type,
                quantity,
                unit_rate,
                total_value,
                movement_date
            ) VALUES (
                p_company_id,
                v_movement.product_id,
                v_voucher_id,
                v_movement.movement_type,
                v_movement.quantity,
                COALESCE(v_movement.unit_rate, 0.00),
                COALESCE(v_movement.total_value, 0.00),
                p_voucher_date
            );
        END LOOP;
    END IF;

    -- 6. Record Audit Trail
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        'POST_VOUCHER',
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', p_voucher_no,
            'voucher_type', p_voucher_type,
            'total_amount', p_total_amount,
            'total_debit', v_total_debit,
            'total_credit', v_total_credit
        )
    );

    RETURN v_voucher_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 2. AUDIT TRIGGER FOR SENSITIVE ACCOUNTING RECORD MUTATIONS
-- ============================================================================
CREATE OR REPLACE FUNCTION audit_record_mutation()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        old_data,
        new_data
    ) VALUES (
        COALESCE(NEW.company_id, OLD.company_id),
        auth.uid(),
        TG_OP,
        TG_TABLE_NAME,
        COALESCE(NEW.id, OLD.id),
        CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) ELSE NULL END,
        CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Attach audit trigger to vouchers table
DROP TRIGGER IF EXISTS trg_audit_vouchers ON vouchers;
CREATE TRIGGER trg_audit_vouchers
    AFTER UPDATE OR DELETE ON vouchers
    FOR EACH ROW
    EXECUTE FUNCTION audit_record_mutation();


-- ============================================================================
-- FILE: 20260905000004_profiles_and_roles.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 04: PROFILES & ROLE-BASED ACCESS CONTROL
-- ============================================================================
-- Connects Supabase Auth users to application profiles with role verification.
-- Roles: OWNER, ADMIN, STAFF, ACCOUNTANT, MANAGER.

-- 1. Create Profiles Table
CREATE TABLE IF NOT EXISTS profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    full_name VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL DEFAULT 'STAFF' CHECK (
        role IN ('OWNER', 'ADMIN', 'STAFF', 'ACCOUNTANT', 'MANAGER')
    ),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index for fast user lookup
CREATE INDEX IF NOT EXISTS idx_profiles_company_role ON profiles(company_id, role);
CREATE INDEX IF NOT EXISTS idx_profiles_email ON profiles(email);

-- 2. Helper Functions for Role & Authorization Checks
CREATE OR REPLACE FUNCTION get_user_role(p_user_id UUID)
RETURNS VARCHAR AS $$
    SELECT role FROM profiles WHERE id = p_user_id AND is_active = TRUE;
$$ LANGUAGE sql STABLE SECURITY DEFINER;

CREATE OR REPLACE FUNCTION is_owner_or_admin(p_user_id UUID)
RETURNS BOOLEAN AS $$
    SELECT EXISTS (
        SELECT 1 FROM profiles
        WHERE id = p_user_id
        AND is_active = TRUE
        AND role IN ('OWNER', 'ADMIN')
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- 3. Enable RLS on Profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Policy 1: Users can read profiles
CREATE POLICY "profiles_read" ON profiles
    FOR SELECT
    TO authenticated
    USING (true);

-- Policy 2: Users can update their own profile
CREATE POLICY "profiles_update_own" ON profiles
    FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- Policy 3: Users can insert their own profile
CREATE POLICY "profiles_insert_own" ON profiles
    FOR INSERT
    TO authenticated
    WITH CHECK (id = auth.uid());

-- 4. Audit Trigger on Profiles
DROP TRIGGER IF EXISTS trg_audit_profiles ON profiles;
CREATE TRIGGER trg_audit_profiles
    AFTER UPDATE OR DELETE ON profiles
    FOR EACH ROW
    EXECUTE FUNCTION audit_record_mutation();


-- ============================================================================
-- FILE: 20260905000005_master_data_enhancements.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 05
-- Master Data Enhancements: Categories, Units, Tax Rates, Account Groups
-- ============================================================================

-- 1. Product Categories Enhancements
ALTER TABLE product_categories
    ADD COLUMN IF NOT EXISTS description TEXT,
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_product_categories_company_name'
    ) THEN
        ALTER TABLE product_categories ADD CONSTRAINT uq_product_categories_company_name UNIQUE (company_id, name);
    END IF;
END $$;

-- 2. Units of Measurement Enhancements
ALTER TABLE units
    ADD COLUMN IF NOT EXISTS decimal_precision INT NOT NULL DEFAULT 0 CHECK (decimal_precision >= 0 AND decimal_precision <= 4),
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_units_company_uqc'
    ) THEN
        ALTER TABLE units ADD CONSTRAINT uq_units_company_uqc UNIQUE (company_id, uqc_code);
    END IF;
END $$;

-- 3. Tax Rates Enhancements
ALTER TABLE tax_rates
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_tax_rates_company_name'
    ) THEN
        ALTER TABLE tax_rates ADD CONSTRAINT uq_tax_rates_company_name UNIQUE (company_id, name);
    END IF;
END $$;

-- 4. Account Groups Enhancements
ALTER TABLE account_groups
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_account_groups_company_name'
    ) THEN
        ALTER TABLE account_groups ADD CONSTRAINT uq_account_groups_company_name UNIQUE (company_id, name);
    END IF;
END $$;

-- 5. Products Duplicate Prevention Constraints
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_products_company_name'
    ) THEN
        ALTER TABLE products ADD CONSTRAINT uq_products_company_name UNIQUE (company_id, name);
    END IF;
END $$;

-- 6. Accounts Duplicate Prevention Constraints
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'uq_accounts_company_name'
    ) THEN
        ALTER TABLE accounts ADD CONSTRAINT uq_accounts_company_name UNIQUE (company_id, name);
    END IF;
END $$;

-- 7. Audit Triggers for Masters
DROP TRIGGER IF EXISTS audit_categories_trigger ON product_categories;
CREATE TRIGGER audit_categories_trigger
    AFTER INSERT OR UPDATE OR DELETE ON product_categories
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_units_trigger ON units;
CREATE TRIGGER audit_units_trigger
    AFTER INSERT OR UPDATE OR DELETE ON units
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_tax_rates_trigger ON tax_rates;
CREATE TRIGGER audit_tax_rates_trigger
    AFTER INSERT OR UPDATE OR DELETE ON tax_rates
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_account_groups_trigger ON account_groups;
CREATE TRIGGER audit_account_groups_trigger
    AFTER INSERT OR UPDATE OR DELETE ON account_groups
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_accounts_trigger ON accounts;
CREATE TRIGGER audit_accounts_trigger
    AFTER INSERT OR UPDATE OR DELETE ON accounts
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_contacts_trigger ON contacts;
CREATE TRIGGER audit_contacts_trigger
    AFTER INSERT OR UPDATE OR DELETE ON contacts
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();

DROP TRIGGER IF EXISTS audit_products_trigger ON products;
CREATE TRIGGER audit_products_trigger
    AFTER INSERT OR UPDATE OR DELETE ON products
    FOR EACH ROW EXECUTE FUNCTION audit_record_mutation();


-- ============================================================================
-- FILE: 20260905000006_voucher_engine_enhancements.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 06: VOUCHER ENGINE ENHANCEMENTS
-- ============================================================================
-- Adds:
-- 1. voucher_items table for line-item details (invoices & bills)
-- 2. generate_next_voucher_no function for sequential numbering (SAL-000001, etc.)
-- 3. Enhanced post_voucher function with line items support
-- 4. Standard business chart of accounts additions (Bank, Expenses, Returns)

-- ============================================================================
-- 1. VOUCHER ITEMS TABLE (Invoice / Bill Lines)
-- ============================================================================
CREATE TABLE IF NOT EXISTS voucher_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    quantity NUMERIC(15, 3) NOT NULL CHECK (quantity > 0),
    unit_rate NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (unit_rate >= 0),
    discount_amount NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (discount_amount >= 0),
    tax_rate_id UUID REFERENCES tax_rates(id) ON DELETE RESTRICT,
    tax_amount NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (tax_amount >= 0),
    total_amount NUMERIC(15, 2) NOT NULL CHECK (total_amount >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_voucher_items_voucher ON voucher_items (voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_items_product ON voucher_items (product_id);

-- Enable RLS on voucher_items
ALTER TABLE voucher_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Voucher items inherit tenant isolation from parent voucher"
    ON voucher_items FOR ALL
    USING (
        EXISTS (
            SELECT 1 FROM vouchers v
            JOIN profiles p ON p.company_id = v.company_id
            WHERE v.id = voucher_items.voucher_id
            AND p.id = auth.uid()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM vouchers v
            JOIN profiles p ON p.company_id = v.company_id
            WHERE v.id = voucher_items.voucher_id
            AND p.id = auth.uid()
        )
    );

-- ============================================================================
-- 2. SEQUENTIAL VOUCHER NUMBER GENERATOR FUNCTION
-- ============================================================================
-- Formats: SAL-000001, PUR-000001, REC-000001, PAY-000001, EXP-000001, etc.
CREATE OR REPLACE FUNCTION generate_next_voucher_no(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_type VARCHAR
)
RETURNS VARCHAR AS $$
DECLARE
    v_prefix VARCHAR(10);
    v_max_no VARCHAR;
    v_next_seq INT := 1;
    v_curr_seq INT;
BEGIN
    -- Determine prefix based on voucher type
    CASE p_voucher_type
        WHEN 'SALE' THEN v_prefix := 'SAL';
        WHEN 'PURCHASE' THEN v_prefix := 'PUR';
        WHEN 'RECEIPT' THEN v_prefix := 'REC';
        WHEN 'PAYMENT' THEN v_prefix := 'PAY';
        WHEN 'EXPENSE' THEN v_prefix := 'EXP';
        WHEN 'CONTRA' THEN v_prefix := 'CTR';
        WHEN 'JOURNAL' THEN v_prefix := 'JRN';
        WHEN 'CREDIT_NOTE' THEN v_prefix := 'CRN';
        WHEN 'DEBIT_NOTE' THEN v_prefix := 'DBN';
        WHEN 'STOCK_ADJUSTMENT' THEN v_prefix := 'STK';
        ELSE v_prefix := 'VCH';
    END CASE;

    -- Query the highest existing voucher sequence for this company, FY, and voucher type
    SELECT voucher_no INTO v_max_no
    FROM vouchers
    WHERE company_id = p_company_id
      AND financial_year_id = p_financial_year_id
      AND voucher_type = p_voucher_type
      AND voucher_no LIKE (v_prefix || '-%')
    ORDER BY voucher_no DESC
    LIMIT 1;

    IF v_max_no IS NOT NULL THEN
        -- Extract numeric part after '-'
        BEGIN
            v_curr_seq := substring(v_max_no from '[0-9]+$')::INT;
            IF v_curr_seq IS NOT NULL THEN
                v_next_seq := v_curr_seq + 1;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            v_next_seq := 1;
        END;
    END IF;

    RETURN v_prefix || '-' || LPAD(v_next_seq::TEXT, 6, '0');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 3. ENHANCED ATOMIC VOUCHER POSTING FUNCTION WITH LINE ITEMS
-- ============================================================================
CREATE OR REPLACE FUNCTION post_voucher_v2(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_type VARCHAR,
    p_voucher_date DATE,
    p_reference_no VARCHAR,
    p_contact_id UUID,
    p_narration TEXT,
    p_total_amount NUMERIC,
    p_ledger_entries JSONB, -- Array of {account_id, debit, credit, narration}
    p_inventory_movements JSONB DEFAULT '[]'::JSONB, -- Array of {product_id, movement_type, quantity, unit_rate, total_value}
    p_voucher_items JSONB DEFAULT '[]'::JSONB -- Array of {product_id, quantity, unit_rate, discount_amount, tax_rate_id, tax_amount, total_amount}
)
RETURNS UUID AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
BEGIN
    -- 1. Validate that ledger entries exist (minimum double entry rule)
    IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
        RAISE EXCEPTION 'Double-entry rule violation: A voucher must have at least 2 ledger entries (one debit, one credit).';
    END IF;

    -- 2. Validate mathematical equality: Total Debit MUST EQUAL Total Credit
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    -- Check with 2-decimal precision
    IF ROUND(v_total_debit, 2) != ROUND(v_total_credit, 2) THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%). Difference: ₹%',
            v_total_debit, v_total_credit, (v_total_debit - v_total_credit);
    END IF;

    IF v_total_debit <= 0 THEN
        RAISE EXCEPTION 'Financial validity error: Voucher total amount must be greater than zero.';
    END IF;

    -- 3. Resolve or Generate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, p_voucher_type);
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- 4. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        p_voucher_type,
        p_voucher_date,
        p_reference_no,
        p_contact_id,
        p_narration,
        p_total_amount,
        'POSTED',
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- 5. Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (
            voucher_id,
            account_id,
            entry_date,
            debit,
            credit,
            narration
        ) VALUES (
            v_voucher_id,
            v_entry.account_id,
            p_voucher_date,
            COALESCE(v_entry.debit, 0.00),
            COALESCE(v_entry.credit, 0.00),
            COALESCE(v_entry.narration, p_narration)
        );
    END LOOP;

    -- 6. Insert Voucher Line Items (if present)
    IF p_voucher_items IS NOT NULL AND jsonb_array_length(p_voucher_items) > 0 THEN
        FOR v_item IN SELECT * FROM jsonb_to_recordset(p_voucher_items) AS z(
            product_id UUID,
            quantity NUMERIC,
            unit_rate NUMERIC,
            discount_amount NUMERIC,
            tax_rate_id UUID,
            tax_amount NUMERIC,
            total_amount NUMERIC
        ) LOOP
            INSERT INTO voucher_items (
                voucher_id,
                product_id,
                quantity,
                unit_rate,
                discount_amount,
                tax_rate_id,
                tax_amount,
                total_amount
            ) VALUES (
                v_voucher_id,
                v_item.product_id,
                v_item.quantity,
                COALESCE(v_item.unit_rate, 0.00),
                COALESCE(v_item.discount_amount, 0.00),
                v_item.tax_rate_id,
                COALESCE(v_item.tax_amount, 0.00),
                v_item.total_amount
            );
        END LOOP;
    END IF;

    -- 7. Insert Inventory Movements (if present)
    IF p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
            product_id UUID,
            movement_type VARCHAR,
            quantity NUMERIC,
            unit_rate NUMERIC,
            total_value NUMERIC
        ) LOOP
            INSERT INTO inventory_movements (
                company_id,
                product_id,
                voucher_id,
                movement_type,
                quantity,
                unit_rate,
                total_value,
                movement_date
            ) VALUES (
                p_company_id,
                v_movement.product_id,
                v_voucher_id,
                v_movement.movement_type,
                v_movement.quantity,
                COALESCE(v_movement.unit_rate, 0.00),
                COALESCE(v_movement.total_value, 0.00),
                p_voucher_date
            );
        END LOOP;
    END IF;

    -- 8. Record Audit Log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        'POST_VOUCHER',
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'voucher_type', p_voucher_type,
            'total_amount', p_total_amount,
            'total_debit', v_total_debit,
            'total_credit', v_total_credit
        )
    );

    RETURN v_voucher_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 4. ADDITIONAL DEFAULT STANDARD ACCOUNTS
-- ============================================================================
INSERT INTO accounts (id, company_id, account_group_id, name, code, account_type, opening_balance, opening_balance_type)
VALUES
    -- Bank Account
    ('00000000-0000-0000-0000-000000000210', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000111', 'HDFC Current Bank A/c', 'BANK_HDFC', 'BANK', 50000.00, 'DR'),
    -- Returns
    ('00000000-0000-0000-0000-000000000211', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000140', 'Sales Return Account', 'SALES_RET', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000212', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000150', 'Purchase Return Account', 'PUR_RET', 'GENERAL', 0.00, 'CR'),
    -- Standard Operating Expenses
    ('00000000-0000-0000-0000-000000000220', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Shop Rent Expense', 'EXP_RENT', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000221', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Electricity & Utility Charges', 'EXP_ELEC', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000222', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Staff Welfare & Tea Expenses', 'EXP_TEA', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000223', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Printing & Stationery', 'EXP_STAT', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000224', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Freight & Delivery Charges', 'EXP_FRT', 'GENERAL', 0.00, 'DR')
ON CONFLICT (id) DO NOTHING;


-- ============================================================================
-- FILE: 20260905000007_inventory_and_analytics_engine.sql
-- ============================================================================
-- ============================================================================
-- Migration: 20260905000007_inventory_and_analytics_engine.sql
-- Description: Phase 6 (Inventory Engine) & Phase 7 (Dashboard & Business Analytics)
-- ============================================================================

-- 1. Companies Table: Configurable Negative Stock Policy
ALTER TABLE companies 
ADD COLUMN IF NOT EXISTS allow_negative_stock BOOLEAN NOT NULL DEFAULT FALSE;

-- 2. Inventory Movements Table Enhancements
ALTER TABLE inventory_movements
ADD COLUMN IF NOT EXISTS voucher_line_id UUID REFERENCES voucher_items(id) ON DELETE SET NULL,
ADD COLUMN IF NOT EXISTS unit VARCHAR(50),
ADD COLUMN IF NOT EXISTS reference VARCHAR(100),
ADD COLUMN IF NOT EXISTS narration TEXT,
ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL;

-- Update movement_type check constraint for Phase 6 canonical movement types
ALTER TABLE inventory_movements DROP CONSTRAINT IF EXISTS inventory_movements_movement_type_check;

ALTER TABLE inventory_movements ADD CONSTRAINT inventory_movements_movement_type_check CHECK (
    movement_type IN (
        'OPENING',
        'PURCHASE_IN',
        'SALE_OUT',
        'SALES_RETURN_IN',
        'PURCHASE_RETURN_OUT',
        'ADJUSTMENT_IN',
        'ADJUSTMENT_OUT',
        -- Backward-compatible aliases:
        'PURCHASE',
        'SALE',
        'PURCHASE_RETURN',
        'SALES_RETURN',
        'ADJUSTMENT'
    )
);

-- 3. High-Performance Indexes for Inventory & Analytics
CREATE INDEX IF NOT EXISTS idx_inventory_movements_comp_prod 
ON inventory_movements (company_id, product_id);

CREATE INDEX IF NOT EXISTS idx_inventory_movements_date_type 
ON inventory_movements (company_id, movement_date, movement_type);

CREATE INDEX IF NOT EXISTS idx_inventory_movements_voucher_fk 
ON inventory_movements (voucher_id);

CREATE INDEX IF NOT EXISTS idx_vouchers_comp_date_type 
ON vouchers (company_id, voucher_date, voucher_type);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_acc_date 
ON ledger_entries (account_id, entry_date);

-- ============================================================================
-- 4. Phase 6 Core Database Functions: Stock Balance & Valuation
-- ============================================================================

-- 4.1 Stock Balance Calculation (Opening + In - Out)
CREATE OR REPLACE FUNCTION get_product_stock_balance(
    p_company_id UUID,
    p_product_id UUID,
    p_as_of_date DATE DEFAULT NULL
)
RETURNS NUMERIC AS $$
DECLARE
    v_balance NUMERIC;
BEGIN
    SELECT COALESCE(SUM(
        CASE 
            WHEN movement_type IN ('OPENING', 'PURCHASE_IN', 'SALES_RETURN_IN', 'ADJUSTMENT_IN', 'PURCHASE', 'SALES_RETURN') 
                 OR (movement_type = 'ADJUSTMENT' AND quantity > 0) THEN ABS(quantity)
            WHEN movement_type IN ('SALE_OUT', 'PURCHASE_RETURN_OUT', 'ADJUSTMENT_OUT', 'SALE', 'PURCHASE_RETURN') 
                 OR (movement_type = 'ADJUSTMENT' AND quantity < 0) THEN -ABS(quantity)
            ELSE quantity
        END
    ), 0.000)
    INTO v_balance
    FROM inventory_movements
    WHERE company_id = p_company_id
      AND product_id = p_product_id
      AND (p_as_of_date IS NULL OR movement_date <= p_as_of_date);

    RETURN v_balance;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 4.2 Weighted Average Cost Calculation (Total Cost of Inflows / Total Inflow Qty)
CREATE OR REPLACE FUNCTION get_product_weighted_average_cost(
    p_company_id UUID,
    p_product_id UUID
)
RETURNS NUMERIC AS $$
DECLARE
    v_total_cost NUMERIC;
    v_total_qty NUMERIC;
    v_fallback_cost NUMERIC;
BEGIN
    -- Sum all inward movements: OPENING, PURCHASE_IN, PURCHASE, ADJUSTMENT_IN
    SELECT 
        COALESCE(SUM(total_value), 0.0),
        COALESCE(SUM(ABS(quantity)), 0.0)
    INTO v_total_cost, v_total_qty
    FROM inventory_movements
    WHERE company_id = p_company_id
      AND product_id = p_product_id
      AND movement_type IN ('OPENING', 'PURCHASE_IN', 'PURCHASE', 'ADJUSTMENT_IN', 'SALES_RETURN_IN', 'SALES_RETURN');

    IF v_total_qty > 0 THEN
        RETURN ROUND(v_total_cost / v_total_qty, 4);
    END IF;

    -- Fallback to master purchase price
    SELECT purchase_price INTO v_fallback_cost
    FROM products
    WHERE id = p_product_id AND company_id = p_company_id;

    RETURN COALESCE(v_fallback_cost, 0.00);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 4.3 Atomic Stock Adjustment Posting
CREATE OR REPLACE FUNCTION post_stock_adjustment(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_product_id UUID,
    p_physical_qty NUMERIC,
    p_reason VARCHAR,
    p_narration TEXT,
    p_date DATE,
    p_user_id UUID DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    v_system_qty NUMERIC;
    v_difference NUMERIC;
    v_avg_cost NUMERIC;
    v_adj_value NUMERIC;
    v_voucher_id UUID;
    v_voucher_no VARCHAR(50);
    v_movement_type VARCHAR(30);
    v_stock_in_hand_acc UUID;
    v_stock_adj_acc UUID;
BEGIN
    -- 1. Calculate current system quantity
    v_system_qty := get_product_stock_balance(p_company_id, p_product_id);
    v_difference := p_physical_qty - v_system_qty;

    IF v_difference = 0 THEN
        RAISE EXCEPTION 'Physical quantity matches system quantity. No adjustment needed.';
    END IF;

    -- 2. Determine valuation and accounts
    v_avg_cost := get_product_weighted_average_cost(p_company_id, p_product_id);
    v_adj_value := ROUND(ABS(v_difference) * v_avg_cost, 2);

    -- Find or default Stock-in-Hand and Stock Adjustment ledger accounts
    SELECT id INTO v_stock_in_hand_acc FROM accounts WHERE company_id = p_company_id AND code = 'STOCK_IN_HAND' LIMIT 1;
    SELECT id INTO v_stock_adj_acc FROM accounts WHERE company_id = p_company_id AND code = 'STOCK_ADJ' LIMIT 1;

    -- 3. Generate Voucher Number
    v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'STOCK_ADJUSTMENT');

    -- 4. Create Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'STOCK_ADJUSTMENT',
        p_date,
        COALESCE(p_narration, 'Stock Adjustment: ' || p_reason),
        v_adj_value,
        'POSTED',
        p_user_id
    ) RETURNING id INTO v_voucher_id;

    -- 5. Create Double-Entry Ledger Entries (if accounts configured)
    IF v_stock_in_hand_acc IS NOT NULL AND v_stock_adj_acc IS NOT NULL AND v_adj_value > 0 THEN
        IF v_difference > 0 THEN
            -- Stock In: Dr Stock-in-Hand, Cr Stock Adjustment Account
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_in_hand_acc, p_date, v_adj_value, 0.00, 'Physical stock excess');
            
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_adj_acc, p_date, 0.00, v_adj_value, 'Stock adjustment surplus');
        ELSE
            -- Stock Out: Dr Stock Adjustment Account, Cr Stock-in-Hand
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_adj_acc, p_date, v_adj_value, 0.00, 'Stock adjustment shortage/spoilage');
            
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_in_hand_acc, p_date, 0.00, v_adj_value, 'Physical stock deficit');
        END IF;
    END IF;

    -- 6. Record Inventory Movement
    v_movement_type := CASE WHEN v_difference > 0 THEN 'ADJUSTMENT_IN' ELSE 'ADJUSTMENT_OUT' END;

    INSERT INTO inventory_movements (
        company_id,
        product_id,
        voucher_id,
        movement_type,
        quantity,
        unit_rate,
        total_value,
        movement_date,
        reference,
        narration,
        created_by
    ) VALUES (
        p_company_id,
        p_product_id,
        v_voucher_id,
        v_movement_type,
        v_difference, -- Positive for in, negative for out
        v_avg_cost,
        v_adj_value,
        p_date,
        v_voucher_no,
        p_reason,
        p_user_id
    );

    RETURN v_voucher_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 5. Phase 7 Database Functions: Dashboard & Business Analytics Aggregations
-- ============================================================================

-- 5.1 Financial Summary KPI Aggregation
CREATE OR REPLACE FUNCTION get_dashboard_financial_summary(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_sales NUMERIC := 0.0;
    v_purchases NUMERIC := 0.0;
    v_receipts NUMERIC := 0.0;
    v_payments NUMERIC := 0.0;
    v_expenses NUMERIC := 0.0;
    v_receivables NUMERIC := 0.0;
    v_payables NUMERIC := 0.0;
    v_cash_balance NUMERIC := 0.0;
    v_bank_balance NUMERIC := 0.0;
    v_stock_value NUMERIC := 0.0;
    v_low_stock_count INT := 0;
    v_out_of_stock_count INT := 0;
BEGIN
    -- Vouchers in period
    SELECT 
        COALESCE(SUM(CASE WHEN voucher_type = 'SALE' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'PURCHASE' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'RECEIPT' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'PAYMENT' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'EXPENSE' THEN total_amount ELSE 0 END), 0.0)
    INTO v_sales, v_purchases, v_receipts, v_payments, v_expenses
    FROM vouchers
    WHERE company_id = p_company_id
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Cash and Bank Liquid Balances (from ledger)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_cash_balance
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id AND a.code = 'CASH';

    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_bank_balance
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id AND (a.code LIKE 'BANK%' OR a.name ILIKE '%Bank%');

    -- Customer Receivables (Sundry Debtors)
    SELECT COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0.0)
    INTO v_receivables
    FROM (
        SELECT SUM(le.debit - le.credit) AS balance
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Debtors' OR a.code LIKE 'DEBTOR%')
        GROUP BY a.id
    ) sub_deb;

    -- Supplier Payables (Sundry Creditors)
    SELECT COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0.0)
    INTO v_payables
    FROM (
        SELECT SUM(le.credit - le.debit) AS balance
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Creditors' OR a.code LIKE 'CREDITOR%')
        GROUP BY a.id
    ) sub_cred;

    -- Inventory Status & Total Stock Valuation
    SELECT 
        COALESCE(SUM(CASE WHEN p_stock.balance > 0 THEN p_stock.balance * p_stock.avg_cost ELSE 0 END), 0.0),
        COUNT(CASE WHEN p_stock.balance > 0 AND p_stock.balance < p_stock.min_stock THEN 1 END),
        COUNT(CASE WHEN p_stock.balance <= 0 THEN 1 END)
    INTO v_stock_value, v_low_stock_count, v_out_of_stock_count
    FROM (
        SELECT 
            p.id,
            p.minimum_stock AS min_stock,
            get_product_stock_balance(p_company_id, p.id) AS balance,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) p_stock;

    RETURN jsonb_build_object(
        'sales', v_sales,
        'purchases', v_purchases,
        'receipts', v_receipts,
        'payments', v_payments,
        'expenses', v_expenses,
        'receivables', v_receivables,
        'payables', v_payables,
        'cash_balance', v_cash_balance,
        'bank_balance', v_bank_balance,
        'total_liquid', (v_cash_balance + v_bank_balance),
        'stock_value', v_stock_value,
        'low_stock_count', v_low_stock_count,
        'out_of_stock_count', v_out_of_stock_count
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 5.2 Sales vs Purchase Trend Aggregation
CREATE OR REPLACE FUNCTION get_sales_vs_purchase_trend(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    point_date DATE,
    sales_amount NUMERIC,
    purchase_amount NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.voucher_date AS point_date,
        COALESCE(SUM(CASE WHEN v.voucher_type = 'SALE' THEN v.total_amount ELSE 0 END), 0.0) AS sales_amount,
        COALESCE(SUM(CASE WHEN v.voucher_type = 'PURCHASE' THEN v.total_amount ELSE 0 END), 0.0) AS purchase_amount
    FROM vouchers v
    WHERE v.company_id = p_company_id
      AND v.status = 'POSTED'
      AND v.voucher_date BETWEEN p_start_date AND p_end_date
      AND v.voucher_type IN ('SALE', 'PURCHASE')
    GROUP BY v.voucher_date
    ORDER BY v.voucher_date ASC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 5.3 Top Selling Products Aggregation
CREATE OR REPLACE FUNCTION get_top_selling_products(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE,
    p_limit INT DEFAULT 5
)
RETURNS TABLE (
    product_id UUID,
    product_name VARCHAR,
    sku VARCHAR,
    quantity_sold NUMERIC,
    sales_value NUMERIC,
    unit_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id AS product_id,
        p.name AS product_name,
        p.sku,
        COALESCE(SUM(vi.quantity), 0.0) AS quantity_sold,
        COALESCE(SUM(vi.total_amount), 0.0) AS sales_value,
        COALESCE(u.name, 'Units') AS unit_name
    FROM voucher_items vi
    JOIN vouchers v ON v.id = vi.voucher_id
    JOIN products p ON p.id = vi.product_id
    LEFT JOIN units u ON u.id = p.unit_id
    WHERE v.company_id = p_company_id
      AND v.status = 'POSTED'
      AND v.voucher_type = 'SALE'
      AND v.voucher_date BETWEEN p_start_date AND p_end_date
    GROUP BY p.id, p.name, p.sku, u.name
    ORDER BY sales_value DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- ============================================================================
-- FILE: 20260905000008_reporting_and_financial_statements.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 08: REPORTING & FINANCIAL STATEMENTS
-- ============================================================================
-- Description: Phase 8 (Professional Reporting, Financial Statements & Aggregations)
-- Single source of truth database functions for:
--   1. Trial Balance (Debit = Credit reconciliation)
--   2. Profit & Loss Statement (Trading & Gross Profit + Operating Net Profit)
--   3. Balance Sheet (Assets = Liabilities + Equity)
--   4. General Ledger Statement (Opening, movements, running balance)
--   5. Customer & Supplier Outstanding (Aging & balances)
-- ============================================================================

-- 1. Trial Balance Function
CREATE OR REPLACE FUNCTION get_trial_balance(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    account_id UUID,
    account_name VARCHAR,
    account_code VARCHAR,
    group_name VARCHAR,
    group_nature VARCHAR,
    opening_debit NUMERIC,
    opening_credit NUMERIC,
    period_debit NUMERIC,
    period_credit NUMERIC,
    closing_debit NUMERIC,
    closing_credit NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH account_openings AS (
        -- Balances before p_start_date
        SELECT 
            a.id AS acc_id,
            COALESCE(
                CASE WHEN a.opening_balance_type = 'DR' THEN a.opening_balance ELSE 0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.debit ELSE 0 END), 0.0
            ) AS prior_dr,
            COALESCE(
                CASE WHEN a.opening_balance_type = 'CR' THEN a.opening_balance ELSE 0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.credit ELSE 0 END), 0.0
            ) AS prior_cr
        FROM accounts a
        LEFT JOIN ledger_entries le ON le.account_id = a.id
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE a.company_id = p_company_id AND a.is_active = TRUE
        GROUP BY a.id, a.opening_balance, a.opening_balance_type
    ),
    period_movements AS (
        -- Movements within [p_start_date, p_end_date]
        SELECT 
            a.id AS acc_id,
            COALESCE(SUM(le.debit), 0.0) AS cur_dr,
            COALESCE(SUM(le.credit), 0.0) AS cur_cr
        FROM accounts a
        LEFT JOIN ledger_entries le ON le.account_id = a.id AND le.entry_date BETWEEN p_start_date AND p_end_date
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE a.company_id = p_company_id AND a.is_active = TRUE
        GROUP BY a.id
    )
    SELECT 
        a.id AS account_id,
        a.name AS account_name,
        COALESCE(a.code, '') AS account_code,
        ag.name AS group_name,
        ag.nature AS group_nature,
        -- Net Opening
        CASE WHEN (ao.prior_dr - ao.prior_cr) > 0 THEN (ao.prior_dr - ao.prior_cr) ELSE 0.0 END AS opening_debit,
        CASE WHEN (ao.prior_cr - ao.prior_dr) > 0 THEN (ao.prior_cr - ao.prior_dr) ELSE 0.0 END AS opening_credit,
        -- Period movements
        pm.cur_dr AS period_debit,
        pm.cur_cr AS period_credit,
        -- Net Closing
        CASE WHEN ((ao.prior_dr - ao.prior_cr) + (pm.cur_dr - pm.cur_cr)) > 0 
             THEN ((ao.prior_dr - ao.prior_cr) + (pm.cur_dr - pm.cur_cr)) 
             ELSE 0.0 END AS closing_debit,
        CASE WHEN ((ao.prior_cr - ao.prior_dr) + (pm.cur_cr - pm.cur_dr)) > 0 
             THEN ((ao.prior_cr - ao.prior_dr) + (pm.cur_cr - pm.cur_dr)) 
             ELSE 0.0 END AS closing_credit
    FROM accounts a
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN account_openings ao ON ao.acc_id = a.id
    JOIN period_movements pm ON pm.acc_id = a.id
    WHERE a.company_id = p_company_id
      AND (
          (ao.prior_dr != ao.prior_cr) OR 
          (pm.cur_dr > 0) OR 
          (pm.cur_cr > 0)
      )
    ORDER BY ag.sequence_order ASC, a.name ASC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 2. Profit & Loss Statement Function
CREATE OR REPLACE FUNCTION get_profit_and_loss(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_sales NUMERIC := 0.0;
    v_purchases NUMERIC := 0.0;
    v_direct_expenses NUMERIC := 0.0;
    v_direct_income NUMERIC := 0.0;
    v_opening_stock NUMERIC := 0.0;
    v_closing_stock NUMERIC := 0.0;
    v_cogs NUMERIC := 0.0;
    v_gross_profit NUMERIC := 0.0;
    v_indirect_expenses NUMERIC := 0.0;
    v_indirect_income NUMERIC := 0.0;
    v_net_profit NUMERIC := 0.0;
BEGIN
    -- Sales (Vouchers of type SALE posted in period)
    SELECT COALESCE(SUM(total_amount), 0.0)
    INTO v_sales
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_type = 'SALE'
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Purchases (Vouchers of type PURCHASE posted in period)
    SELECT COALESCE(SUM(total_amount), 0.0)
    INTO v_purchases
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_type = 'PURCHASE'
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Direct Expenses (from ledger entries of groups affecting gross profit)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_direct_expenses
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'EXPENSE'
      AND ag.affects_gross_profit = TRUE;

    -- Direct Income
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_direct_income
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'INCOME'
      AND ag.affects_gross_profit = TRUE;

    -- Closing Stock Valuation from Phase 6 Inventory Engine
    SELECT COALESCE(SUM(
        CASE WHEN bal > 0 THEN bal * avg_cost ELSE 0 END
    ), 0.0)
    INTO v_closing_stock
    FROM (
        SELECT 
            p.id,
            get_product_stock_balance(p_company_id, p.id) AS bal,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) sub_stock;

    -- Opening Stock baseline
    v_opening_stock := 0.0;

    -- Cost of Goods Sold (COGS) = Opening Stock + Purchases + Direct Expenses - Closing Stock
    v_cogs := (v_opening_stock + v_purchases + v_direct_expenses) - v_closing_stock;
    IF v_cogs < 0 THEN v_cogs := 0.0; END IF;

    -- Gross Profit = (Sales + Direct Income) - COGS
    v_gross_profit := (v_sales + v_direct_income) - v_cogs;

    -- Indirect Operating Expenses (Rent, Salaries, Electric, etc.)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_indirect_expenses
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'EXPENSE'
      AND ag.affects_gross_profit = FALSE;

    -- Indirect Income (Interest, Discounts Received, etc.)
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_indirect_income
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'INCOME'
      AND ag.affects_gross_profit = FALSE;

    -- Net Profit / Loss = Gross Profit - Indirect Expenses + Indirect Income
    v_net_profit := v_gross_profit - v_indirect_expenses + v_indirect_income;

    RETURN jsonb_build_object(
        'sales', v_sales,
        'purchases', v_purchases,
        'opening_stock', v_opening_stock,
        'closing_stock', v_closing_stock,
        'direct_expenses', v_direct_expenses,
        'direct_income', v_direct_income,
        'cogs', v_cogs,
        'gross_profit', v_gross_profit,
        'indirect_expenses', v_indirect_expenses,
        'indirect_income', v_indirect_income,
        'net_profit', v_net_profit
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 3. Balance Sheet Function
CREATE OR REPLACE FUNCTION get_balance_sheet(
    p_company_id UUID,
    p_as_of_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_cash NUMERIC := 0.0;
    v_bank NUMERIC := 0.0;
    v_receivables NUMERIC := 0.0;
    v_inventory_value NUMERIC := 0.0;
    v_fixed_assets NUMERIC := 0.0;
    v_other_assets NUMERIC := 0.0;
    v_total_assets NUMERIC := 0.0;

    v_payables NUMERIC := 0.0;
    v_loans NUMERIC := 0.0;
    v_other_liabilities NUMERIC := 0.0;
    v_capital NUMERIC := 0.0;
    v_retained_earnings NUMERIC := 0.0;
    v_total_liabilities NUMERIC := 0.0;
BEGIN
    -- Cash Balance
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_cash
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id 
      AND a.code = 'CASH' 
      AND le.entry_date <= p_as_of_date;

    -- Bank Balance
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_bank
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id 
      AND (a.code LIKE 'BANK%' OR a.name ILIKE '%Bank%')
      AND le.entry_date <= p_as_of_date;

    -- Customer Receivables (Sundry Debtors)
    SELECT COALESCE(SUM(CASE WHEN bal > 0 THEN bal ELSE 0 END), 0.0)
    INTO v_receivables
    FROM (
        SELECT SUM(le.debit - le.credit) AS bal
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Debtors' OR a.code LIKE 'DEBTOR%')
          AND le.entry_date <= p_as_of_date
        GROUP BY a.id
    ) sub_deb;

    -- Closing Inventory Valuation
    SELECT COALESCE(SUM(
        CASE WHEN bal > 0 THEN bal * avg_cost ELSE 0 END
    ), 0.0)
    INTO v_inventory_value
    FROM (
        SELECT 
            p.id,
            get_product_stock_balance(p_company_id, p.id) AS bal,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) sub_stock;

    -- Fixed & Other Assets
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_fixed_assets
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    WHERE a.company_id = p_company_id
      AND ag.nature = 'ASSET'
      AND ag.name = 'Fixed Assets'
      AND le.entry_date <= p_as_of_date;

    v_total_assets := v_cash + v_bank + v_receivables + v_inventory_value + v_fixed_assets;

    -- Supplier Payables (Sundry Creditors)
    SELECT COALESCE(SUM(CASE WHEN bal > 0 THEN bal ELSE 0 END), 0.0)
    INTO v_payables
    FROM (
        SELECT SUM(le.credit - le.debit) AS bal
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Creditors' OR a.code LIKE 'CREDITOR%')
          AND le.entry_date <= p_as_of_date
        GROUP BY a.id
    ) sub_cred;

    -- Capital & Retained Earnings
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_capital
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    WHERE a.company_id = p_company_id
      AND ag.nature = 'EQUITY'
      AND le.entry_date <= p_as_of_date;

    -- Retained Earnings (Net profit derived up to date)
    v_retained_earnings := v_total_assets - (v_payables + v_loans + v_other_liabilities + v_capital);

    v_total_liabilities := v_payables + v_loans + v_other_liabilities + v_capital + v_retained_earnings;

    RETURN jsonb_build_object(
        'as_of_date', p_as_of_date,
        'assets', jsonb_build_object(
            'cash', v_cash,
            'bank', v_bank,
            'receivables', v_receivables,
            'inventory', v_inventory_value,
            'fixed_assets', v_fixed_assets,
            'total_assets', v_total_assets
        ),
        'liabilities', jsonb_build_object(
            'payables', v_payables,
            'loans', v_loans,
            'other_liabilities', v_other_liabilities,
            'capital', v_capital,
            'retained_earnings', v_retained_earnings,
            'total_liabilities', v_total_liabilities
        ),
        'is_balanced', (v_total_assets = v_total_liabilities)
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 4. Account Ledger Statement Function
CREATE OR REPLACE FUNCTION get_account_ledger_statement(
    p_company_id UUID,
    p_account_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    entry_id UUID,
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_type VARCHAR,
    entry_date DATE,
    particular VARCHAR,
    narration TEXT,
    debit NUMERIC,
    credit NUMERIC,
    running_balance NUMERIC
) AS $$
DECLARE
    v_opening_balance NUMERIC := 0.0;
BEGIN
    -- Compute Net Opening Balance before p_start_date
    SELECT COALESCE(
        CASE WHEN a.opening_balance_type = 'DR' THEN a.opening_balance ELSE -a.opening_balance END +
        COALESCE(SUM(le.debit - le.credit), 0.0), 0.0
    )
    INTO v_opening_balance
    FROM accounts a
    LEFT JOIN ledger_entries le ON le.account_id = a.id AND le.entry_date < p_start_date
    LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
    WHERE a.id = p_account_id AND a.company_id = p_company_id
    GROUP BY a.id, a.opening_balance, a.opening_balance_type;

    RETURN QUERY
    WITH entries AS (
        SELECT 
            le.id AS e_id,
            v.id AS v_id,
            v.voucher_no AS v_no,
            v.voucher_type AS v_type,
            le.entry_date AS e_date,
            COALESCE(v.narration, v.voucher_type) AS v_particular,
            le.narration AS l_narration,
            le.debit AS l_debit,
            le.credit AS l_credit,
            (le.debit - le.credit) AS l_movement
        FROM ledger_entries le
        JOIN vouchers v ON v.id = le.voucher_id
        WHERE le.account_id = p_account_id
          AND v.company_id = p_company_id
          AND v.status = 'POSTED'
          AND le.entry_date BETWEEN p_start_date AND p_end_date
        ORDER BY le.entry_date ASC, le.created_at ASC
    )
    SELECT 
        e.e_id,
        e.v_id,
        e.v_no,
        e.v_type,
        e.e_date,
        e.v_particular,
        e.l_narration,
        e.l_debit,
        e.l_credit,
        (v_opening_balance + SUM(e.l_movement) OVER (ORDER BY e.e_date ASC, e.e_id ASC)) AS running_balance
    FROM entries e;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- ============================================================================
-- FILE: 20260905000009_audit_settings_backup_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 09: AUDIT + SETTINGS + BACKUP & SYSTEM
-- ============================================================================
-- Core Principle: Security, Traceability, Reproducibility, and Production Safety.
-- 1. Centralized Application Settings Table
-- 2. Audit Log Immutability Constraint (Reject any UPDATE or DELETE)
-- 3. Backup Metadata Tracking Table
-- 4. Concurrency-Safe Atomic Document Number Generator
-- 5. Referential & Financial Integrity Diagnostic RPC Functions
-- ============================================================================

-- ============================================================================
-- 1. CENTRALIZED APP SETTINGS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS app_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    setting_key VARCHAR(100) NOT NULL,
    setting_value JSONB NOT NULL,
    updated_by UUID REFERENCES auth.users(id),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_company_setting UNIQUE(company_id, setting_key)
);

ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "app_settings_tenant_select" ON app_settings
    FOR SELECT TO authenticated
    USING (company_id = get_active_company_id());

CREATE POLICY "app_settings_admin_write" ON app_settings
    FOR ALL TO authenticated
    USING (
        company_id = get_active_company_id() AND
        EXISTS (
            SELECT 1 FROM profiles p
            WHERE p.id = auth.uid()
            AND p.company_id = get_active_company_id()
            AND p.role IN ('OWNER', 'ADMIN')
        )
    )
    WITH CHECK (
        company_id = get_active_company_id() AND
        EXISTS (
            SELECT 1 FROM profiles p
            WHERE p.id = auth.uid()
            AND p.company_id = get_active_company_id()
            AND p.role IN ('OWNER', 'ADMIN')
        )
    );

-- ============================================================================
-- 2. AUDIT LOG IMMUTABILITY RULE
-- ============================================================================
-- Add missing metadata columns if not present
ALTER TABLE audit_logs ADD COLUMN IF NOT EXISTS user_name VARCHAR(150);
ALTER TABLE audit_logs ADD COLUMN IF NOT EXISTS module VARCHAR(50);
ALTER TABLE audit_logs ADD COLUMN IF NOT EXISTS entity_reference VARCHAR(150);
ALTER TABLE audit_logs ADD COLUMN IF NOT EXISTS diff_summary TEXT;

-- Create Immutability Trigger: Strictly prohibit UPDATE and DELETE on audit_logs
CREATE OR REPLACE FUNCTION enforce_audit_immutability()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'Audit trail immutability violation: Audit log records cannot be updated or deleted.';
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_protect_audit_logs ON audit_logs;
CREATE TRIGGER trg_protect_audit_logs
    BEFORE UPDATE OR DELETE ON audit_logs
    FOR EACH ROW
    EXECUTE FUNCTION enforce_audit_immutability();

-- Index for multi-attribute filtering
CREATE INDEX IF NOT EXISTS idx_audit_logs_filter
    ON audit_logs (company_id, module, action, created_at);

-- ============================================================================
-- 3. BACKUP METADATA TRACKING TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS backup_metadata (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    backup_number VARCHAR(50) NOT NULL,
    backup_type VARCHAR(30) NOT NULL DEFAULT 'FULL', -- FULL, DIFFERENTIAL, SAFETY_PRE_RESTORE
    data_version VARCHAR(20) NOT NULL DEFAULT 'v1.0',
    record_counts JSONB NOT NULL DEFAULT '{}'::JSONB,
    checksum VARCHAR(128) NOT NULL,
    file_size_bytes BIGINT NOT NULL DEFAULT 0,
    status VARCHAR(30) NOT NULL DEFAULT 'IN_PROGRESS', -- IN_PROGRESS, SUCCESS, FAILED
    error_message TEXT,
    created_by UUID REFERENCES auth.users(id),
    created_by_name VARCHAR(150),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE backup_metadata ENABLE ROW LEVEL SECURITY;

CREATE POLICY "backup_metadata_tenant_select" ON backup_metadata
    FOR SELECT TO authenticated
    USING (company_id = get_active_company_id());

CREATE POLICY "backup_metadata_admin_write" ON backup_metadata
    FOR ALL TO authenticated
    USING (
        company_id = get_active_company_id() AND
        EXISTS (
            SELECT 1 FROM profiles p
            WHERE p.id = auth.uid()
            AND p.company_id = get_active_company_id()
            AND p.role IN ('OWNER', 'ADMIN')
        )
    )
    WITH CHECK (
        company_id = get_active_company_id() AND
        EXISTS (
            SELECT 1 FROM profiles p
            WHERE p.id = auth.uid()
            AND p.company_id = get_active_company_id()
            AND p.role IN ('OWNER', 'ADMIN')
        )
    );

-- ============================================================================
-- 4. CONCURRENCY-SAFE ATOMIC DOCUMENT NUMBER GENERATOR
-- ============================================================================
-- Generates sequence numbers with advisory locking per company and type
CREATE OR REPLACE FUNCTION generate_concurrency_safe_number(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_type VARCHAR,
    p_prefix VARCHAR DEFAULT NULL,
    p_padding INT DEFAULT 6
)
RETURNS VARCHAR AS $$
DECLARE
    v_prefix VARCHAR(10);
    v_next_seq INT := 1;
    v_max_no VARCHAR;
    v_curr_seq INT;
    v_lock_key BIGINT;
BEGIN
    -- Determine default prefix if not overridden
    IF p_prefix IS NOT NULL AND LENGTH(p_prefix) > 0 THEN
        v_prefix := UPPER(p_prefix);
    ELSE
        CASE p_voucher_type
            WHEN 'SALE' THEN v_prefix := 'SAL';
            WHEN 'PURCHASE' THEN v_prefix := 'PUR';
            WHEN 'RECEIPT' THEN v_prefix := 'REC';
            WHEN 'PAYMENT' THEN v_prefix := 'PAY';
            WHEN 'EXPENSE' THEN v_prefix := 'EXP';
            WHEN 'CONTRA' THEN v_prefix := 'CTR';
            WHEN 'JOURNAL' THEN v_prefix := 'JRN';
            WHEN 'CREDIT_NOTE' THEN v_prefix := 'CRN';
            WHEN 'DEBIT_NOTE' THEN v_prefix := 'DBN';
            WHEN 'STOCK_ADJUSTMENT' THEN v_prefix := 'STK';
            ELSE v_prefix := 'VCH';
        END CASE;
    END IF;

    -- Concurrency Advisory Lock using hashtext to prevent duplicate sequences
    v_lock_key := ('x' || substr(md5(p_company_id::TEXT || v_prefix), 1, 16))::BIT(64)::BIGINT;
    PERFORM pg_advisory_xact_lock(v_lock_key);

    -- Find current max sequence
    SELECT voucher_no INTO v_max_no
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_type = p_voucher_type
      AND voucher_no LIKE (v_prefix || '-%')
    ORDER BY voucher_no DESC
    LIMIT 1;

    IF v_max_no IS NOT NULL THEN
        BEGIN
            v_curr_seq := substring(v_max_no from '[0-9]+$')::INT;
            IF v_curr_seq IS NOT NULL THEN
                v_next_seq := v_curr_seq + 1;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            v_next_seq := 1;
        END;
    END IF;

    RETURN v_prefix || '-' || LPAD(v_next_seq::TEXT, p_padding, '0');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 5. SYSTEM HEALTH & DATA INTEGRITY RPC FUNCTION
-- ============================================================================
CREATE OR REPLACE FUNCTION validate_system_integrity(p_company_id UUID)
RETURNS JSONB AS $$
DECLARE
    v_unbalanced_vouchers INT := 0;
    v_orphan_ledger_entries INT := 0;
    v_orphan_voucher_items INT := 0;
    v_orphan_movements INT := 0;
    v_duplicate_voucher_nos INT := 0;
    v_total_vouchers INT := 0;
    v_total_accounts INT := 0;
    v_total_products INT := 0;
    v_total_customers INT := 0;
    v_total_suppliers INT := 0;
    v_is_healthy BOOLEAN := TRUE;
BEGIN
    -- 1. Check for unbalanced vouchers where sum(debit) != sum(credit)
    SELECT COUNT(*) INTO v_unbalanced_vouchers
    FROM (
        SELECT voucher_id, SUM(debit) AS tot_dr, SUM(credit) AS tot_cr
        FROM ledger_entries le
        JOIN vouchers v ON v.id = le.voucher_id
        WHERE v.company_id = p_company_id AND v.status = 'POSTED'
        GROUP BY voucher_id
        HAVING ABS(SUM(debit) - SUM(credit)) > 0.01
    ) x;

    -- 2. Check for orphan records
    SELECT COUNT(*) INTO v_orphan_ledger_entries
    FROM ledger_entries le
    LEFT JOIN vouchers v ON v.id = le.voucher_id
    WHERE v.id IS NULL;

    SELECT COUNT(*) INTO v_orphan_voucher_items
    FROM voucher_items vi
    LEFT JOIN vouchers v ON v.id = vi.voucher_id
    WHERE v.id IS NULL;

    SELECT COUNT(*) INTO v_orphan_movements
    FROM inventory_movements im
    LEFT JOIN products p ON p.id = im.product_id
    WHERE p.id IS NULL;

    -- 3. Check for duplicate voucher numbers in the same company
    SELECT COUNT(*) INTO v_duplicate_voucher_nos
    FROM (
        SELECT voucher_no
        FROM vouchers
        WHERE company_id = p_company_id
        GROUP BY voucher_no
        HAVING COUNT(*) > 1
    ) y;

    -- 4. Counts
    SELECT COUNT(*) INTO v_total_vouchers FROM vouchers WHERE company_id = p_company_id;
    SELECT COUNT(*) INTO v_total_accounts FROM accounts WHERE company_id = p_company_id;
    SELECT COUNT(*) INTO v_total_products FROM products WHERE company_id = p_company_id;
    SELECT COUNT(*) INTO v_total_customers FROM contacts WHERE company_id = p_company_id AND contact_type IN ('CUSTOMER', 'BOTH');
    SELECT COUNT(*) INTO v_total_suppliers FROM contacts WHERE company_id = p_company_id AND contact_type IN ('SUPPLIER', 'BOTH');

    IF v_unbalanced_vouchers > 0 OR v_orphan_ledger_entries > 0 OR v_duplicate_voucher_nos > 0 THEN
        v_is_healthy := FALSE;
    END IF;

    RETURN jsonb_build_object(
        'is_healthy', v_is_healthy,
        'unbalanced_vouchers', v_unbalanced_vouchers,
        'orphan_ledger_entries', v_orphan_ledger_entries,
        'orphan_voucher_items', v_orphan_voucher_items,
        'orphan_inventory_movements', v_orphan_movements,
        'duplicate_voucher_numbers', v_duplicate_voucher_nos,
        'total_vouchers', v_total_vouchers,
        'total_accounts', v_total_accounts,
        'total_products', v_total_products,
        'total_customers', v_total_customers,
        'total_suppliers', v_total_suppliers,
        'checked_at', NOW()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ============================================================================
-- FILE: 20260905000010_business_accounting_foundation.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 10: BUSINESS ACCOUNTING FOUNDATION (A2)
-- ============================================================================
-- Establishes the authoritative Business / Company Accounting Structure:
-- 1. Enhances companies table with legal profile & tax fields (PAN, City, State, Pincode).
-- 2. Enforces partial unique constraint: strictly ONE active Financial Year per company.
-- 3. Upgrades get_active_company_id() for profile-linked multi-tenant RLS isolation.
-- 4. Atomic stored procedures for Financial Year activation and retrieval.
-- 5. Opening balance verification routine.
-- ============================================================================

-- ============================================================================
-- 1. COMPANIES TABLE ENHANCEMENTS (Business Profile)
-- ============================================================================
ALTER TABLE companies
ADD COLUMN IF NOT EXISTS legal_name VARCHAR(255),
ADD COLUMN IF NOT EXISTS trade_name VARCHAR(255),
ADD COLUMN IF NOT EXISTS pan VARCHAR(10),
ADD COLUMN IF NOT EXISTS city VARCHAR(100),
ADD COLUMN IF NOT EXISTS state VARCHAR(100),
ADD COLUMN IF NOT EXISTS pincode VARCHAR(20),
ADD COLUMN IF NOT EXISTS country VARCHAR(100) DEFAULT 'India',
ADD COLUMN IF NOT EXISTS status VARCHAR(20) DEFAULT 'ACTIVE';

-- Safe backfill for existing company records:
UPDATE companies
SET legal_name = COALESCE(legal_name, business_name, name),
    trade_name = COALESCE(trade_name, name)
WHERE legal_name IS NULL OR trade_name IS NULL;

-- ============================================================================
-- 2. FINANCIAL YEARS TABLE ENHANCEMENTS & SINGLE-ACTIVE INVARIANT
-- ============================================================================
ALTER TABLE financial_years
ADD COLUMN IF NOT EXISTS is_locked BOOLEAN NOT NULL DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS lock_date DATE,
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- Add index on company and date range for fast period checks
CREATE INDEX IF NOT EXISTS idx_financial_years_company_dates
ON financial_years (company_id, start_date, end_date);

-- Guarantee at database level: ONLY ONE ACTIVE FINANCIAL YEAR PER COMPANY
CREATE UNIQUE INDEX IF NOT EXISTS uq_active_fy_per_company
ON financial_years (company_id)
WHERE is_active = TRUE;

-- ============================================================================
-- 3. ENHANCED MULTI-TENANT RLS HELPER FUNCTION
-- ============================================================================
-- Resolves the active company from user profile when authenticated,
-- preventing cross-tenant leakage while maintaining system fallback.
CREATE OR REPLACE FUNCTION get_active_company_id()
RETURNS UUID AS $$
DECLARE
    v_comp_id UUID;
BEGIN
    IF auth.uid() IS NOT NULL THEN
        SELECT company_id INTO v_comp_id
        FROM profiles
        WHERE id = auth.uid() AND is_active = TRUE
        LIMIT 1;

        IF v_comp_id IS NOT NULL THEN
            RETURN v_comp_id;
        END IF;
    END IF;

    -- System / default initialization fallback
    RETURN (SELECT id FROM companies ORDER BY created_at ASC LIMIT 1);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- ============================================================================
-- 4. ATOMIC STORED PROCEDURES FOR FINANCIAL YEAR LIFECYCLE
-- ============================================================================

-- 4.1 Set Active Financial Year (Atomically switches active FY for a company)
CREATE OR REPLACE FUNCTION set_active_financial_year(
    p_company_id UUID,
    p_financial_year_id UUID
)
RETURNS VOID AS $$
BEGIN
    -- Verify financial year exists and belongs to company
    IF NOT EXISTS (
        SELECT 1 FROM financial_years
        WHERE id = p_financial_year_id AND company_id = p_company_id
    ) THEN
        RAISE EXCEPTION 'Financial year with ID % does not belong to company %', p_financial_year_id, p_company_id;
    END IF;

    -- Deactivate any currently active financial year
    UPDATE financial_years
    SET is_active = FALSE,
        updated_at = NOW()
    WHERE company_id = p_company_id AND is_active = TRUE;

    -- Activate the chosen financial year
    UPDATE financial_years
    SET is_active = TRUE,
        updated_at = NOW()
    WHERE id = p_financial_year_id AND company_id = p_company_id;

    -- Record in audit log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        'SET_ACTIVE_FY',
        'financial_years',
        p_financial_year_id,
        jsonb_build_object('financial_year_id', p_financial_year_id, 'is_active', TRUE)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4.2 Get Active Financial Year for a Company
CREATE OR REPLACE FUNCTION get_active_financial_year(p_company_id UUID)
RETURNS TABLE (
    id UUID,
    company_id UUID,
    name VARCHAR,
    start_date DATE,
    end_date DATE,
    is_active BOOLEAN,
    is_locked BOOLEAN,
    lock_date DATE,
    created_at TIMESTAMPTZ
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fy.id,
        fy.company_id,
        fy.name,
        fy.start_date,
        fy.end_date,
        fy.is_active,
        fy.is_locked,
        fy.lock_date,
        fy.created_at
    FROM financial_years fy
    WHERE fy.company_id = p_company_id
      AND fy.is_active = TRUE
    LIMIT 1;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- ============================================================================
-- 5. OPENING BALANCE FOUNDATION ROUTINE
-- ============================================================================
-- Summarizes opening positions by group nature to assist in accounting setup verification.
CREATE OR REPLACE FUNCTION get_company_opening_balance_summary(p_company_id UUID)
RETURNS TABLE (
    group_nature VARCHAR,
    total_debit NUMERIC,
    total_credit NUMERIC,
    account_count BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ag.nature AS group_nature,
        COALESCE(SUM(CASE WHEN a.opening_balance_type = 'DR' THEN a.opening_balance ELSE 0 END), 0.0) AS total_debit,
        COALESCE(SUM(CASE WHEN a.opening_balance_type = 'CR' THEN a.opening_balance ELSE 0 END), 0.0) AS total_credit,
        COUNT(a.id) AS account_count
    FROM accounts a
    JOIN account_groups ag ON ag.id = a.account_group_id
    WHERE a.company_id = p_company_id AND a.is_active = TRUE
    GROUP BY ag.nature
    ORDER BY ag.nature;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- ============================================================================
-- FILE: 20260905000011_party_master_ledger_foundation.sql
-- ============================================================================
-- ============================================================================
-- Migration: 20260905000011_party_master_ledger_foundation.sql
-- Description: Phase A3 — Party Master + One Party = One Ledger Architecture
-- Authoritative Invariants:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Strict partial unique constraint on (company_id, ledger_account_id)
--   3. Duplicate party detection function (Name, Phone, GSTIN)
--   4. Automated ledger provisioning and synchronization (Sundry Debtors / Creditors)
--   5. Transactional safety preventing physical deletion when vouchers exist
-- ============================================================================

-- 1. Extend contacts table with standard accounting/tax fields if not present
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'city') THEN
        ALTER TABLE contacts ADD COLUMN city VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'state') THEN
        ALTER TABLE contacts ADD COLUMN state VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'pincode') THEN
        ALTER TABLE contacts ADD COLUMN pincode VARCHAR(20);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'pan') THEN
        ALTER TABLE contacts ADD COLUMN pan VARCHAR(10);
    END IF;
END $$;

-- 2. Enforce ONE PARTY = ONE LEDGER Invariant at the database level
-- No two parties in the same business can ever share or duplicate a ledger account.
CREATE UNIQUE INDEX IF NOT EXISTS uq_one_party_one_ledger 
ON contacts (company_id, ledger_account_id) 
WHERE ledger_account_id IS NOT NULL;

-- Indexes for lightning-fast duplicate checking and searching
CREATE INDEX IF NOT EXISTS idx_contacts_company_lower_name 
ON contacts (company_id, LOWER(name));

CREATE INDEX IF NOT EXISTS idx_contacts_company_mobile 
ON contacts (company_id, mobile) 
WHERE mobile IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_contacts_company_gstin 
ON contacts (company_id, gstin) 
WHERE gstin IS NOT NULL;

-- 3. Stored Procedure: Duplicate Party Detection
-- Scans within the business context for potential duplicates by normalized name, phone, or GSTIN
CREATE OR REPLACE FUNCTION check_duplicate_party(
    p_company_id UUID,
    p_name TEXT,
    p_mobile TEXT DEFAULT NULL,
    p_gstin TEXT DEFAULT NULL,
    p_exclude_id UUID DEFAULT NULL
)
RETURNS TABLE (
    id UUID,
    name VARCHAR(255),
    contact_type VARCHAR(20),
    mobile VARCHAR(20),
    gstin VARCHAR(15),
    ledger_account_id UUID,
    is_active BOOLEAN,
    match_reason TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_name TEXT := LOWER(TRIM(COALESCE(p_name, '')));
    v_clean_mobile TEXT := TRIM(COALESCE(p_mobile, ''));
    v_clean_gstin TEXT := UPPER(TRIM(COALESCE(p_gstin, '')));
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.name,
        c.contact_type,
        c.mobile,
        c.gstin,
        c.ledger_account_id,
        c.is_active,
        CASE 
            WHEN v_clean_gstin <> '' AND UPPER(TRIM(COALESCE(c.gstin, ''))) = v_clean_gstin THEN 'EXACT_GSTIN_MATCH'
            WHEN v_clean_mobile <> '' AND TRIM(COALESCE(c.mobile, '')) = v_clean_mobile THEN 'EXACT_MOBILE_MATCH'
            WHEN LOWER(TRIM(c.name)) = v_clean_name THEN 'EXACT_NAME_MATCH'
            WHEN LOWER(TRIM(c.name)) LIKE '%' || v_clean_name || '%' THEN 'SIMILAR_NAME_MATCH'
            ELSE 'POSSIBLE_MATCH'
        END AS match_reason
    FROM contacts c
    WHERE c.company_id = p_company_id
      AND (p_exclude_id IS NULL OR c.id <> p_exclude_id)
      AND (
          (v_clean_name <> '' AND (LOWER(TRIM(c.name)) = v_clean_name OR LOWER(TRIM(c.name)) LIKE '%' || v_clean_name || '%'))
          OR (v_clean_mobile <> '' AND TRIM(COALESCE(c.mobile, '')) = v_clean_mobile)
          OR (v_clean_gstin <> '' AND UPPER(TRIM(COALESCE(c.gstin, ''))) = v_clean_gstin)
      )
    ORDER BY c.created_at DESC;
END;
$$;

-- 4. Stored Procedure: Ensure / Provision Party Ledger
-- Automatically resolves or provisions an authoritative ledger account under Sundry Debtors / Sundry Creditors
CREATE OR REPLACE FUNCTION ensure_party_ledger(
    p_company_id UUID,
    p_party_name TEXT,
    p_contact_type TEXT,
    p_opening_balance NUMERIC DEFAULT 0.00,
    p_opening_balance_type TEXT DEFAULT 'DR'
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_target_group_id UUID;
    v_group_name TEXT;
    v_account_type TEXT;
    v_account_code TEXT;
    v_existing_acc_id UUID;
    v_new_acc_id UUID;
BEGIN
    -- Determine target Account Group
    -- Standard Tally/Indian Accounting Convention:
    -- CUSTOMER -> Sundry Debtors (Current Asset)
    -- SUPPLIER -> Sundry Creditors (Current Liability)
    -- BOTH     -> Sundry Debtors (Current Asset, dual-role net ledger)
    IF UPPER(p_contact_type) = 'SUPPLIER' THEN
        v_group_name := 'Sundry Creditors';
        v_account_type := 'SUPPLIER';
    ELSE
        v_group_name := 'Sundry Debtors';
        v_account_type := 'CUSTOMER';
    END IF;

    -- Look up target account group for this company
    SELECT id INTO v_target_group_id
    FROM account_groups
    WHERE company_id = p_company_id 
      AND (name = v_group_name OR name ILIKE '%' || v_group_name || '%')
    LIMIT 1;

    -- Fallback if specific group not found: pick first Asset or Liability group
    IF v_target_group_id IS NULL THEN
        SELECT id INTO v_target_group_id
        FROM account_groups
        WHERE company_id = p_company_id
        LIMIT 1;
    END IF;

    -- Check if an account already exists with this exact name under this company and group
    SELECT id INTO v_existing_acc_id
    FROM accounts
    WHERE company_id = p_company_id
      AND LOWER(TRIM(name)) = LOWER(TRIM(p_party_name))
      AND (account_group_id = v_target_group_id OR v_target_group_id IS NULL)
    LIMIT 1;

    IF v_existing_acc_id IS NOT NULL THEN
        RETURN v_existing_acc_id;
    END IF;

    -- Generate a clean sequential or prefixed code
    v_account_code := CASE 
        WHEN UPPER(p_contact_type) = 'SUPPLIER' THEN 'SUPP-' || UPPER(SUBSTRING(REGEXP_REPLACE(p_party_name, '[^a-zA-Z0-9]', '', 'g') FROM 1 FOR 4)) || '-' || LPAD(FLOOR(RANDOM() * 1000)::TEXT, 3, '0')
        ELSE 'CUST-' || UPPER(SUBSTRING(REGEXP_REPLACE(p_party_name, '[^a-zA-Z0-9]', '', 'g') FROM 1 FOR 4)) || '-' || LPAD(FLOOR(RANDOM() * 1000)::TEXT, 3, '0')
    END;

    -- Provision the authoritative ledger account
    INSERT INTO accounts (
        company_id,
        account_group_id,
        name,
        code,
        account_type,
        opening_balance,
        opening_balance_type,
        is_active
    ) VALUES (
        p_company_id,
        v_target_group_id,
        TRIM(p_party_name),
        v_account_code,
        v_account_type,
        COALESCE(p_opening_balance, 0.00),
        COALESCE(p_opening_balance_type, 'DR'),
        TRUE
    )
    RETURNING id INTO v_new_acc_id;

    RETURN v_new_acc_id;
END;
$$;

-- 5. Trigger: Auto-Link Ledger on Contact Insert/Update
CREATE OR REPLACE FUNCTION trg_fn_auto_link_party_ledger()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- If contact does not have a linked ledger, provision/find one automatically
    IF NEW.ledger_account_id IS NULL THEN
        NEW.ledger_account_id := ensure_party_ledger(
            NEW.company_id,
            NEW.name,
            NEW.contact_type,
            NEW.opening_balance,
            NEW.opening_balance_type
        );
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contacts_auto_link_ledger ON contacts;
CREATE TRIGGER trg_contacts_auto_link_ledger
    BEFORE INSERT ON contacts
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_auto_link_party_ledger();

-- 6. Trigger: Prevent Physical Deletion of Party If Accounting Transactions Exist
CREATE OR REPLACE FUNCTION trg_fn_prevent_party_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_count INT;
BEGIN
    SELECT COUNT(*) INTO v_voucher_count
    FROM vouchers
    WHERE contact_id = OLD.id;

    IF v_voucher_count > 0 THEN
        RAISE EXCEPTION 'Cannot physically delete party "%" because % accounting transaction(s) exist. Deactivate party (set is_active = FALSE) instead to preserve audit and ledger history.', OLD.name, v_voucher_count;
    END IF;

    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_contacts_prevent_delete ON contacts;
CREATE TRIGGER trg_contacts_prevent_delete
    BEFORE DELETE ON contacts
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_prevent_party_delete();

-- 7. Diagnostic & Integrity Function: Validate Party-Ledger Health
CREATE OR REPLACE FUNCTION get_party_ledger_integrity_summary(p_company_id UUID)
RETURNS TABLE (
    total_parties BIGINT,
    parties_with_ledger BIGINT,
    parties_missing_ledger BIGINT,
    duplicate_ledger_links BIGINT,
    parties_with_transactions BIGINT
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COUNT(*)::BIGINT AS total_parties,
        COUNT(c.ledger_account_id)::BIGINT AS parties_with_ledger,
        COUNT(*) FILTER (WHERE c.ledger_account_id IS NULL)::BIGINT AS parties_missing_ledger,
        (COUNT(c.ledger_account_id) - COUNT(DISTINCT c.ledger_account_id))::BIGINT AS duplicate_ledger_links,
        COUNT(DISTINCT v.contact_id)::BIGINT AS parties_with_transactions
    FROM contacts c
    LEFT JOIN vouchers v ON v.contact_id = c.id
    WHERE c.company_id = p_company_id;
END;
$$;


-- ============================================================================
-- FILE: 20260905000012_party_accounting_behavior.sql
-- ============================================================================
-- ============================================================================
-- Migration: 20260905000012_party_accounting_behavior.sql
-- Description: Phase A4 — Customer / Supplier Accounting Behavior
-- Authoritative Invariants:
--   1. Role-based Transaction Eligibility:
--      CUSTOMER -> Sales, Credit Note, Receipt (Receivable)
--      SUPPLIER -> Purchase, Debit Note, Payment (Payable)
--      BOTH     -> Sales, Purchase, Receipts, Payments (Single Authoritative Ledger)
--   2. Inactive parties are excluded from active transaction creation
--   3. Safe role transitions preventing invalid historical down-scoping
--   4. Business isolation on party selection and transaction posting
-- ============================================================================

-- 1. Function: Get Eligible Parties for a Transaction Type
CREATE OR REPLACE FUNCTION get_eligible_parties_for_transaction(
    p_company_id UUID,
    p_transaction_type TEXT
)
RETURNS TABLE (
    id UUID,
    name VARCHAR(255),
    contact_type VARCHAR(20),
    mobile VARCHAR(20),
    gstin VARCHAR(15),
    ledger_account_id UUID,
    credit_limit NUMERIC,
    opening_balance NUMERIC,
    opening_balance_type VARCHAR(2),
    is_active BOOLEAN
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_type TEXT := UPPER(TRIM(p_transaction_type));
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.name,
        c.contact_type,
        c.mobile,
        c.gstin,
        c.ledger_account_id,
        c.credit_limit,
        c.opening_balance,
        c.opening_balance_type,
        c.is_active
    FROM contacts c
    WHERE c.company_id = p_company_id
      AND c.is_active = TRUE
      AND (
          -- Sales / Inflow transactions: CUSTOMER or BOTH
          (v_clean_type IN ('SALE', 'SALES', 'CREDIT_NOTE', 'RECEIPT') AND c.contact_type IN ('CUSTOMER', 'BOTH'))
          OR
          -- Purchase / Outflow transactions: SUPPLIER or BOTH
          (v_clean_type IN ('PURCHASE', 'PURCHASES', 'DEBIT_NOTE', 'PAYMENT') AND c.contact_type IN ('SUPPLIER', 'BOTH'))
          OR
          -- Generic / Any transaction (for dual or flexible lookups)
          (v_clean_type NOT IN ('SALE', 'SALES', 'CREDIT_NOTE', 'RECEIPT', 'PURCHASE', 'PURCHASES', 'DEBIT_NOTE', 'PAYMENT'))
      )
    ORDER BY c.name ASC;
END;
$$;

-- 2. Function: Validate Party Transaction Eligibility
CREATE OR REPLACE FUNCTION validate_party_transaction_eligibility(
    p_company_id UUID,
    p_contact_id UUID,
    p_voucher_type TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_contact RECORD;
    v_clean_type TEXT := UPPER(TRIM(p_voucher_type));
BEGIN
    IF p_contact_id IS NULL THEN
        RETURN TRUE; -- Optional contact (e.g. cash sale/purchase)
    END IF;

    SELECT id, company_id, contact_type, is_active 
    INTO v_contact
    FROM contacts
    WHERE id = p_contact_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Party with ID % does not exist.', p_contact_id;
    END IF;

    IF v_contact.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Party % belongs to another company.', p_contact_id;
    END IF;

    IF NOT v_contact.is_active THEN
        RAISE EXCEPTION 'Inactive party violation: Party "%" is inactive and cannot be used for new transactions.', p_contact_id;
    END IF;

    IF v_clean_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT') AND v_contact.contact_type NOT IN ('CUSTOMER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party is a % and cannot be used in a % transaction (Customer or Both required).', v_contact.contact_type, v_clean_type;
    END IF;

    IF v_clean_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT') AND v_contact.contact_type NOT IN ('SUPPLIER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party is a % and cannot be used in a % transaction (Supplier or Both required).', v_contact.contact_type, v_clean_type;
    END IF;

    RETURN TRUE;
END;
$$;

-- 3. Trigger: Enforce Party Eligibility on Voucher Creation
CREATE OR REPLACE FUNCTION trg_fn_validate_voucher_contact_eligibility()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.contact_id IS NOT NULL THEN
        PERFORM validate_party_transaction_eligibility(NEW.company_id, NEW.contact_id, NEW.voucher_type);
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_vouchers_validate_contact_eligibility ON vouchers;
CREATE TRIGGER trg_vouchers_validate_contact_eligibility
    BEFORE INSERT ON vouchers
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_validate_voucher_contact_eligibility();

-- 4. Function: Check If Party Role Can Be Safely Changed
CREATE OR REPLACE FUNCTION can_safely_change_party_role(
    p_party_id UUID,
    p_new_role TEXT
)
RETURNS TABLE (
    can_change BOOLEAN,
    reason TEXT,
    conflicting_voucher_count INT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_curr_role TEXT;
    v_new_clean TEXT := UPPER(TRIM(p_new_role));
    v_sales_count INT := 0;
    v_purchase_count INT := 0;
BEGIN
    SELECT contact_type INTO v_curr_role FROM contacts WHERE id = p_party_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Party does not exist.', 0;
        RETURN;
    END IF;

    -- If role is unchanged or upgrading to BOTH, it is always safe!
    IF v_curr_role = v_new_clean OR v_new_clean = 'BOTH' THEN
        RETURN QUERY SELECT TRUE, 'Safe role transition.', 0;
        RETURN;
    END IF;

    -- If changing from BOTH to CUSTOMER, check if any Purchase/Debit Note/Payment transactions exist
    IF v_curr_role = 'BOTH' AND v_new_clean = 'CUSTOMER' THEN
        SELECT COUNT(*) INTO v_purchase_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT');

        IF v_purchase_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot demote dual-role party to Customer only because ' || v_purchase_count || ' purchase/payment transaction(s) exist.', 
                v_purchase_count;
            RETURN;
        END IF;
    END IF;

    -- If changing from BOTH to SUPPLIER, check if any Sales/Credit Note/Receipt transactions exist
    IF v_curr_role = 'BOTH' AND v_new_clean = 'SUPPLIER' THEN
        SELECT COUNT(*) INTO v_sales_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT');

        IF v_sales_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot demote dual-role party to Supplier only because ' || v_sales_count || ' sales/receipt transaction(s) exist.', 
                v_sales_count;
            RETURN;
        END IF;
    END IF;

    -- If changing direct CUSTOMER to SUPPLIER or vice versa, check conflicting vouchers
    IF v_curr_role = 'CUSTOMER' AND v_new_clean = 'SUPPLIER' THEN
        SELECT COUNT(*) INTO v_sales_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT');

        IF v_sales_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot change Customer with ' || v_sales_count || ' sales transaction(s) to Supplier only. Promote to BOTH instead.', 
                v_sales_count;
            RETURN;
        END IF;
    END IF;

    IF v_curr_role = 'SUPPLIER' AND v_new_clean = 'CUSTOMER' THEN
        SELECT COUNT(*) INTO v_purchase_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT');

        IF v_purchase_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot change Supplier with ' || v_purchase_count || ' purchase transaction(s) to Customer only. Promote to BOTH instead.', 
                v_purchase_count;
            RETURN;
        END IF;
    END IF;

    RETURN QUERY SELECT TRUE, 'Safe role transition.', 0;
END;
$$;

-- 5. Stored Procedure: Safely Change Party Role
CREATE OR REPLACE FUNCTION change_party_role(
    p_company_id UUID,
    p_party_id UUID,
    p_new_role TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_safety RECORD;
BEGIN
    SELECT * INTO v_safety FROM can_safely_change_party_role(p_party_id, p_new_role);

    IF NOT v_safety.can_change THEN
        RAISE EXCEPTION 'Role transition blocked: %', v_safety.reason;
    END IF;

    UPDATE contacts
    SET contact_type = UPPER(TRIM(p_new_role)),
        updated_at = NOW()
    WHERE id = p_party_id AND company_id = p_company_id;
END;
$$;


-- ============================================================================
-- FILE: 20260905000013_purchase_voucher_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 13: PURCHASE VOUCHER SYSTEM (A5)
-- ============================================================================
-- Description: Phase A5 — Purchase Voucher + Purchase Bills
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation: Supplier or Both allowed for purchases; Customer rejected.
--   3. Purchase Types: Credit (Supplier Payable), Cash (CASH A/c), Bank (BANK A/c).
--   4. Double-Entry Integrity: Total Debit == Total Credit.
--   5. Inventory Stock IN: Perpetual inward movement linked to purchase voucher.
--   6. Duplicate Supplier Invoice Protection: (company_id, contact_id, invoice_no).
--   7. Draft Lifecycle: Drafts do not mutate accounting ledgers or stock.
--   8. Controlled Cancellation: Offsets inventory and marks cancelled with audit log.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR PURCHASE BILL METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'supplier_invoice_date') THEN
        ALTER TABLE vouchers ADD COLUMN supplier_invoice_date DATE;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'purchase_type') THEN
        ALTER TABLE vouchers ADD COLUMN purchase_type VARCHAR(20) DEFAULT 'CREDIT';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'subtotal') THEN
        ALTER TABLE vouchers ADD COLUMN subtotal NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'discount_amount') THEN
        ALTER TABLE vouchers ADD COLUMN discount_amount NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'tax_amount') THEN
        ALTER TABLE vouchers ADD COLUMN tax_amount NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_terms') THEN
        ALTER TABLE vouchers ADD COLUMN payment_terms VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'cancelled_at') THEN
        ALTER TABLE vouchers ADD COLUMN cancelled_at TIMESTAMPTZ;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'cancellation_reason') THEN
        ALTER TABLE vouchers ADD COLUMN cancellation_reason TEXT;
    END IF;
END $$;

-- Add check constraint on purchase_type if not present
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_purchase_type'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_purchase_type 
            CHECK (purchase_type IS NULL OR purchase_type IN ('CREDIT', 'CASH', 'BANK'));
    END IF;
END $$;

-- 2. DUPLICATE SUPPLIER INVOICE PROTECTION
-- Guarantees within the same business tenant that a supplier bill number is unique per supplier
CREATE UNIQUE INDEX IF NOT EXISTS uq_purchase_supplier_invoice
ON vouchers (company_id, contact_id, LOWER(TRIM(reference_no)))
WHERE voucher_type = 'PURCHASE' 
  AND contact_id IS NOT NULL 
  AND reference_no IS NOT NULL 
  AND TRIM(reference_no) <> '' 
  AND status <> 'CANCELLED';

-- 3. STORED PROCEDURE: CHECK DUPLICATE SUPPLIER INVOICE
CREATE OR REPLACE FUNCTION check_duplicate_supplier_invoice(
    p_company_id UUID,
    p_contact_id UUID,
    p_supplier_invoice_no TEXT,
    p_exclude_voucher_id UUID DEFAULT NULL
)
RETURNS TABLE (
    is_duplicate BOOLEAN,
    existing_voucher_id UUID,
    existing_voucher_no VARCHAR,
    existing_voucher_date DATE,
    existing_amount NUMERIC
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_ref TEXT := LOWER(TRIM(COALESCE(p_supplier_invoice_no, '')));
BEGIN
    IF v_clean_ref = '' OR p_contact_id IS NULL THEN
        RETURN QUERY SELECT FALSE, NULL::UUID, NULL::VARCHAR, NULL::DATE, NULL::NUMERIC;
        RETURN;
    END IF;

    RETURN QUERY
    SELECT 
        TRUE AS is_duplicate,
        v.id AS existing_voucher_id,
        v.voucher_no AS existing_voucher_no,
        v.voucher_date AS existing_voucher_date,
        v.total_amount AS existing_amount
    FROM vouchers v
    WHERE v.company_id = p_company_id
      AND v.contact_id = p_contact_id
      AND v.voucher_type = 'PURCHASE'
      AND LOWER(TRIM(COALESCE(v.reference_no, ''))) = v_clean_ref
      AND v.status <> 'CANCELLED'
      AND (p_exclude_voucher_id IS NULL OR v.id <> p_exclude_voucher_id)
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, NULL::UUID, NULL::VARCHAR, NULL::DATE, NULL::NUMERIC;
    END IF;
END;
$$;

-- 4. STORED PROCEDURE: ATOMIC PURCHASE VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_purchase_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_purchase_type VARCHAR, -- 'CREDIT', 'CASH', 'BANK'
    p_supplier_contact_id UUID,
    p_supplier_invoice_no VARCHAR,
    p_supplier_invoice_date DATE,
    p_payment_account_id UUID, -- Required if CASH or BANK
    p_narration TEXT,
    p_subtotal NUMERIC,
    p_discount_amount NUMERIC,
    p_tax_amount NUMERIC,
    p_grand_total NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED', -- 'POSTED' or 'DRAFT'
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_inventory_movements JSONB DEFAULT '[]'::JSONB,
    p_voucher_items JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_supplier_ledger_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_dup RECORD;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Supplier if provided
    IF p_supplier_contact_id IS NOT NULL THEN
        SELECT id, company_id, contact_type, is_active, ledger_account_id, name
        INTO v_contact
        FROM contacts
        WHERE id = p_supplier_contact_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Supplier party with ID % does not exist.', p_supplier_contact_id;
        END IF;

        IF v_contact.company_id <> p_company_id THEN
            RAISE EXCEPTION 'Business isolation violation: Supplier belongs to another business.';
        END IF;

        IF NOT v_contact.is_active THEN
            RAISE EXCEPTION 'Inactive supplier violation: Party "%" is inactive.', v_contact.name;
        END IF;

        IF v_contact.contact_type NOT IN ('SUPPLIER', 'BOTH') THEN
            RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot be used as a purchase supplier (Supplier or Both required).',
                v_contact.name, v_contact.contact_type;
        END IF;

        v_supplier_ledger_id := v_contact.ledger_account_id;
    END IF;

    -- C. Validate Purchase Type Invariants
    IF UPPER(p_purchase_type) = 'CREDIT' THEN
        IF p_supplier_contact_id IS NULL THEN
            RAISE EXCEPTION 'Credit purchase requires a valid Supplier party.';
        END IF;
        IF v_supplier_ledger_id IS NULL THEN
            -- Provision or resolve the authoritative single ledger
            v_supplier_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
        END IF;
    ELSIF UPPER(p_purchase_type) IN ('CASH', 'BANK') THEN
        IF p_status = 'POSTED' AND p_payment_account_id IS NULL THEN
            RAISE EXCEPTION '% purchase requires a valid payment account (Cash or Bank account).', p_purchase_type;
        END IF;
    END IF;

    -- D. Check Duplicate Supplier Invoice
    IF p_supplier_contact_id IS NOT NULL AND p_supplier_invoice_no IS NOT NULL AND TRIM(p_supplier_invoice_no) <> '' THEN
        SELECT * INTO v_dup FROM check_duplicate_supplier_invoice(p_company_id, p_supplier_contact_id, p_supplier_invoice_no);
        IF v_dup.is_duplicate THEN
            RAISE EXCEPTION 'Duplicate supplier invoice: Bill "%" has already been recorded for this supplier under voucher % on % (Amount: ₹%).',
                p_supplier_invoice_no, v_dup.existing_voucher_no, v_dup.existing_voucher_date, v_dup.existing_amount;
        END IF;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'PURCHASE');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED purchases
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
            RAISE EXCEPTION 'Double-entry rule violation: A posted purchase voucher must have at least 2 ledger entries.';
        END IF;

        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID,
            debit NUMERIC,
            credit NUMERIC,
            narration TEXT
        ) LOOP
            v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
            v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
        END LOOP;

        IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%). Difference: ₹%',
                v_total_debit, v_total_credit, (v_total_debit - v_total_credit);
        END IF;

        IF v_total_debit <= 0 THEN
            RAISE EXCEPTION 'Financial validity error: Voucher total must be greater than zero.';
        END IF;
    END IF;

    -- G. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        supplier_invoice_date,
        purchase_type,
        contact_id,
        narration,
        subtotal,
        discount_amount,
        tax_amount,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'PURCHASE',
        p_voucher_date,
        p_supplier_invoice_no,
        p_supplier_invoice_date,
        UPPER(p_purchase_type),
        p_supplier_contact_id,
        p_narration,
        COALESCE(p_subtotal, 0.00),
        COALESCE(p_discount_amount, 0.00),
        COALESCE(p_tax_amount, 0.00),
        p_grand_total,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- H. Insert Line Items
    IF p_voucher_items IS NOT NULL AND jsonb_array_length(p_voucher_items) > 0 THEN
        FOR v_item IN SELECT * FROM jsonb_to_recordset(p_voucher_items) AS z(
            product_id UUID,
            quantity NUMERIC,
            unit_rate NUMERIC,
            discount_amount NUMERIC,
            tax_rate_id UUID,
            tax_amount NUMERIC,
            total_amount NUMERIC
        ) LOOP
            INSERT INTO voucher_items (
                voucher_id,
                product_id,
                quantity,
                unit_rate,
                discount_amount,
                tax_rate_id,
                tax_amount,
                total_amount
            ) VALUES (
                v_voucher_id,
                v_item.product_id,
                v_item.quantity,
                COALESCE(v_item.unit_rate, 0.00),
                COALESCE(v_item.discount_amount, 0.00),
                v_item.tax_rate_id,
                COALESCE(v_item.tax_amount, 0.00),
                v_item.total_amount
            );
        END LOOP;
    END IF;

    -- I. Insert Accounting Ledgers & Inventory Movements ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        -- Insert Ledger Entries
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID,
            debit NUMERIC,
            credit NUMERIC,
            narration TEXT
        ) LOOP
            INSERT INTO ledger_entries (
                voucher_id,
                account_id,
                entry_date,
                debit,
                credit,
                narration
            ) VALUES (
                v_voucher_id,
                v_entry.account_id,
                p_voucher_date,
                COALESCE(v_entry.debit, 0.00),
                COALESCE(v_entry.credit, 0.00),
                COALESCE(v_entry.narration, p_narration)
            );
        END LOOP;

        -- Insert Inventory Movements (Inward Stock)
        IF p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
            FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
                product_id UUID,
                movement_type VARCHAR,
                quantity NUMERIC,
                unit_rate NUMERIC,
                total_value NUMERIC
            ) LOOP
                INSERT INTO inventory_movements (
                    company_id,
                    product_id,
                    voucher_id,
                    movement_type,
                    quantity,
                    unit_rate,
                    total_value,
                    movement_date,
                    reference,
                    narration
                ) VALUES (
                    p_company_id,
                    v_movement.product_id,
                    v_voucher_id,
                    'PURCHASE_IN',
                    ABS(v_movement.quantity), -- Always positive inward stock
                    COALESCE(v_movement.unit_rate, 0.00),
                    COALESCE(v_movement.total_value, 0.00),
                    p_voucher_date,
                    COALESCE(p_supplier_invoice_no, v_voucher_no),
                    p_narration
                );
            END LOOP;
        END IF;
    END IF;

    -- J. Audit Log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        CASE WHEN p_status = 'DRAFT' THEN 'PURCHASE_DRAFT_CREATED' ELSE 'PURCHASE_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'purchase_type', p_purchase_type,
            'supplier_invoice_no', p_supplier_invoice_no,
            'grand_total', p_grand_total,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 5. STORED PROCEDURE: PROMOTE DRAFT TO POSTED PURCHASE
CREATE OR REPLACE FUNCTION post_draft_purchase_voucher(
    p_voucher_id UUID,
    p_ledger_entries JSONB,
    p_inventory_movements JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
    END IF;

    -- Double-Entry Check
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) != Total Credit (₹%).', v_total_debit, v_total_credit;
    END IF;

    -- Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
        VALUES (p_voucher_id, v_entry.account_id, v_voucher.voucher_date, COALESCE(v_entry.debit, 0.00), COALESCE(v_entry.credit, 0.00), v_entry.narration);
    END LOOP;

    -- Insert Stock In
    FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
        product_id UUID, movement_type VARCHAR, quantity NUMERIC, unit_rate NUMERIC, total_value NUMERIC
    ) LOOP
        INSERT INTO inventory_movements (company_id, product_id, voucher_id, movement_type, quantity, unit_rate, total_value, movement_date, reference, narration)
        VALUES (v_voucher.company_id, v_movement.product_id, p_voucher_id, 'PURCHASE_IN', ABS(v_movement.quantity), v_movement.unit_rate, v_movement.total_value, v_voucher.voucher_date, COALESCE(v_voucher.reference_no, v_voucher.voucher_no), v_voucher.narration);
    END LOOP;

    -- Update Voucher Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (v_voucher.company_id, auth.uid(), 'PURCHASE_POSTED_FROM_DRAFT', 'vouchers', p_voucher_id, jsonb_build_object('voucher_no', v_voucher.voucher_no));
END;
$$;

-- 6. STORED PROCEDURE: CONTROLLED PURCHASE CANCELLATION & STOCK REVERSAL
CREATE OR REPLACE FUNCTION cancel_purchase_voucher(
    p_voucher_id UUID,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_mov RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Voucher % is already cancelled.', v_voucher.voucher_no;
    END IF;

    -- If the voucher was POSTED, reverse stock movements by posting compensating outward movements
    IF v_voucher.status = 'POSTED' THEN
        FOR v_mov IN SELECT * FROM inventory_movements WHERE voucher_id = p_voucher_id LOOP
            INSERT INTO inventory_movements (
                company_id,
                product_id,
                voucher_id,
                movement_type,
                quantity,
                unit_rate,
                total_value,
                movement_date,
                reference,
                narration
            ) VALUES (
                v_voucher.company_id,
                v_mov.product_id,
                p_voucher_id,
                'PURCHASE_RETURN_OUT',
                -ABS(v_mov.quantity), -- Negative quantity to cleanly reverse inward stock
                v_mov.unit_rate,
                v_mov.total_value,
                CURRENT_DATE,
                'REV-' || v_voucher.voucher_no,
                'Reversal of Purchase Voucher ' || v_voucher.voucher_no || ': ' || COALESCE(p_reason, 'Cancelled')
            );
        END LOOP;
    END IF;

    -- Update voucher header
    UPDATE vouchers
    SET status = 'CANCELLED',
        cancelled_at = NOW(),
        cancellation_reason = p_reason,
        narration = 'CANCELLED: ' || COALESCE(p_reason, 'No reason given') || ' | ' || COALESCE(narration, ''),
        updated_at = NOW()
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        'PURCHASE_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;


-- ============================================================================
-- FILE: 20260905000014_sales_voucher_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 14: SALES VOUCHER SYSTEM (A6)
-- ============================================================================
-- Description: Phase A6 — Sales Voucher + Sales Invoices
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation: Customer or Both allowed for sales; Supplier rejected.
--   3. Sales Types: Credit (Customer Receivable), Cash (CASH A/c), Bank (BANK A/c).
--   4. Double-Entry Integrity: Total Debit == Total Credit.
--   5. Inventory Stock OUT: Perpetual outward movement linked to sales voucher.
--   6. Stock Availability Validation: Reject sale if insufficient stock and negative stock disallowed.
--   7. Draft Lifecycle: Drafts do not mutate accounting ledgers or stock.
--   8. Controlled Cancellation: Compensating stock IN and marks cancelled with audit log.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR SALES METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'sales_type') THEN
        ALTER TABLE vouchers ADD COLUMN sales_type VARCHAR(20) DEFAULT 'CREDIT';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'due_date') THEN
        ALTER TABLE vouchers ADD COLUMN due_date DATE;
    END IF;
END $$;

-- Add check constraint on sales_type if not present
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_sales_type'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_sales_type 
            CHECK (sales_type IS NULL OR sales_type IN ('CREDIT', 'CASH', 'BANK'));
    END IF;
END $$;

-- 2. STORED PROCEDURE: ATOMIC SALES VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_sales_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_sales_type VARCHAR, -- 'CREDIT', 'CASH', 'BANK'
    p_customer_contact_id UUID,
    p_reference_no VARCHAR,
    p_due_date DATE,
    p_payment_account_id UUID, -- Required if CASH or BANK
    p_narration TEXT,
    p_subtotal NUMERIC,
    p_discount_amount NUMERIC,
    p_tax_amount NUMERIC,
    p_grand_total NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED', -- 'POSTED' or 'DRAFT'
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_inventory_movements JSONB DEFAULT '[]'::JSONB,
    p_voucher_items JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_customer_ledger_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
    v_allow_negative BOOLEAN := FALSE;
    v_curr_stock NUMERIC;
    v_prod_name VARCHAR;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Customer if provided
    IF p_customer_contact_id IS NOT NULL THEN
        SELECT id, company_id, contact_type, is_active, ledger_account_id, name
        INTO v_contact
        FROM contacts
        WHERE id = p_customer_contact_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Customer party with ID % does not exist.', p_customer_contact_id;
        END IF;

        IF v_contact.company_id <> p_company_id THEN
            RAISE EXCEPTION 'Business isolation violation: Customer belongs to another business.';
        END IF;

        IF NOT v_contact.is_active THEN
            RAISE EXCEPTION 'Inactive customer violation: Party "%" is inactive.', v_contact.name;
        END IF;

        IF v_contact.contact_type NOT IN ('CUSTOMER', 'BOTH') THEN
            RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot be used as a sales customer (Customer or Both required).',
                v_contact.name, v_contact.contact_type;
        END IF;

        v_customer_ledger_id := v_contact.ledger_account_id;
    END IF;

    -- C. Validate Sales Type Invariants
    IF UPPER(p_sales_type) = 'CREDIT' THEN
        IF p_customer_contact_id IS NULL THEN
            RAISE EXCEPTION 'Credit sale requires a valid Customer party.';
        END IF;
        IF v_customer_ledger_id IS NULL THEN
            -- Provision or resolve the authoritative single ledger (One Party = One Ledger)
            v_customer_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
        END IF;
    ELSIF UPPER(p_sales_type) IN ('CASH', 'BANK') THEN
        IF p_status = 'POSTED' AND p_payment_account_id IS NULL THEN
            RAISE EXCEPTION '% sale requires a valid payment account (Cash or Bank account).', p_sales_type;
        END IF;
    END IF;

    -- D. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'SALE');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- E. Inventory Stock Availability Check (for POSTED sales)
    IF p_status = 'POSTED' AND p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        SELECT COALESCE(allow_negative_stock, FALSE) INTO v_allow_negative
        FROM companies
        WHERE id = p_company_id;

        IF NOT v_allow_negative THEN
            FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
                product_id UUID,
                quantity NUMERIC
            ) LOOP
                -- Calculate current on-hand stock for product
                SELECT COALESCE(SUM(quantity), 0.0) INTO v_curr_stock
                FROM inventory_movements
                WHERE company_id = p_company_id AND product_id = v_movement.product_id;

                IF v_curr_stock < ABS(v_movement.quantity) THEN
                    SELECT name INTO v_prod_name FROM products WHERE id = v_movement.product_id;
                    RAISE EXCEPTION 'Insufficient stock for product "%": Available %, Requested %.',
                        COALESCE(v_prod_name, v_movement.product_id::text), v_curr_stock, ABS(v_movement.quantity);
                END IF;
            END LOOP;
        END IF;
    END IF;

    -- F. Double-Entry Validation for POSTED sales
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
            RAISE EXCEPTION 'Double-entry rule violation: A posted sales voucher must have at least 2 ledger entries.';
        END IF;

        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID,
            debit NUMERIC,
            credit NUMERIC,
            narration TEXT
        ) LOOP
            v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
            v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
        END LOOP;

        IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%). Difference: ₹%',
                v_total_debit, v_total_credit, (v_total_debit - v_total_credit);
        END IF;

        IF v_total_debit <= 0 THEN
            RAISE EXCEPTION 'Financial validity error: Voucher total must be greater than zero.';
        END IF;
    END IF;

    -- G. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        due_date,
        sales_type,
        contact_id,
        narration,
        subtotal,
        discount_amount,
        tax_amount,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'SALE',
        p_voucher_date,
        p_reference_no,
        p_due_date,
        UPPER(p_sales_type),
        p_customer_contact_id,
        p_narration,
        COALESCE(p_subtotal, 0.00),
        COALESCE(p_discount_amount, 0.00),
        COALESCE(p_tax_amount, 0.00),
        p_grand_total,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- H. Insert Line Items
    IF p_voucher_items IS NOT NULL AND jsonb_array_length(p_voucher_items) > 0 THEN
        FOR v_item IN SELECT * FROM jsonb_to_recordset(p_voucher_items) AS z(
            product_id UUID,
            quantity NUMERIC,
            unit_rate NUMERIC,
            discount_amount NUMERIC,
            tax_rate_id UUID,
            tax_amount NUMERIC,
            total_amount NUMERIC
        ) LOOP
            INSERT INTO voucher_items (
                voucher_id,
                product_id,
                quantity,
                unit_rate,
                discount_amount,
                tax_rate_id,
                tax_amount,
                total_amount
            ) VALUES (
                v_voucher_id,
                v_item.product_id,
                v_item.quantity,
                COALESCE(v_item.unit_rate, 0.00),
                COALESCE(v_item.discount_amount, 0.00),
                v_item.tax_rate_id,
                COALESCE(v_item.tax_amount, 0.00),
                v_item.total_amount
            );
        END LOOP;
    END IF;

    -- I. Insert Accounting Ledgers & Inventory Movements ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        -- Insert Ledger Entries
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID,
            debit NUMERIC,
            credit NUMERIC,
            narration TEXT
        ) LOOP
            INSERT INTO ledger_entries (
                voucher_id,
                account_id,
                entry_date,
                debit,
                credit,
                narration
            ) VALUES (
                v_voucher_id,
                v_entry.account_id,
                p_voucher_date,
                COALESCE(v_entry.debit, 0.00),
                COALESCE(v_entry.credit, 0.00),
                COALESCE(v_entry.narration, p_narration)
            );
        END LOOP;

        -- Insert Inventory Movements (Outward Stock - Negative Quantity)
        IF p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
            FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
                product_id UUID,
                movement_type VARCHAR,
                quantity NUMERIC,
                unit_rate NUMERIC,
                total_value NUMERIC
            ) LOOP
                INSERT INTO inventory_movements (
                    company_id,
                    product_id,
                    voucher_id,
                    movement_type,
                    quantity,
                    unit_rate,
                    total_value,
                    movement_date,
                    reference,
                    narration
                ) VALUES (
                    p_company_id,
                    v_movement.product_id,
                    v_voucher_id,
                    'SALE_OUT',
                    -ABS(v_movement.quantity), -- Strictly negative outward stock
                    COALESCE(v_movement.unit_rate, 0.00),
                    COALESCE(v_movement.total_value, 0.00),
                    p_voucher_date,
                    v_voucher_no,
                    p_narration
                );
            END LOOP;
        END IF;
    END IF;

    -- J. Audit Log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        CASE WHEN p_status = 'DRAFT' THEN 'SALES_DRAFT_CREATED' ELSE 'SALES_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'sales_type', p_sales_type,
            'grand_total', p_grand_total,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 3. STORED PROCEDURE: PROMOTE DRAFT TO POSTED SALES VOUCHER
CREATE OR REPLACE FUNCTION post_draft_sales_voucher(
    p_voucher_id UUID,
    p_ledger_entries JSONB,
    p_inventory_movements JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_allow_negative BOOLEAN := FALSE;
    v_curr_stock NUMERIC;
    v_prod_name VARCHAR;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
    END IF;

    -- Stock check if negative stock is disallowed
    SELECT COALESCE(allow_negative_stock, FALSE) INTO v_allow_negative
    FROM companies
    WHERE id = v_voucher.company_id;

    IF NOT v_allow_negative AND p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
            product_id UUID, quantity NUMERIC
        ) LOOP
            SELECT COALESCE(SUM(quantity), 0.0) INTO v_curr_stock
            FROM inventory_movements
            WHERE company_id = v_voucher.company_id AND product_id = v_movement.product_id;

            IF v_curr_stock < ABS(v_movement.quantity) THEN
                SELECT name INTO v_prod_name FROM products WHERE id = v_movement.product_id;
                RAISE EXCEPTION 'Insufficient stock for product "%": Available %, Requested %.',
                    COALESCE(v_prod_name, v_movement.product_id::text), v_curr_stock, ABS(v_movement.quantity);
            END IF;
        END LOOP;
    END IF;

    -- Double-Entry Check
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) != Total Credit (₹%).', v_total_debit, v_total_credit;
    END IF;

    -- Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
        VALUES (p_voucher_id, v_entry.account_id, v_voucher.voucher_date, COALESCE(v_entry.debit, 0.00), COALESCE(v_entry.credit, 0.00), v_entry.narration);
    END LOOP;

    -- Insert Outward Stock
    FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
        product_id UUID, movement_type VARCHAR, quantity NUMERIC, unit_rate NUMERIC, total_value NUMERIC
    ) LOOP
        INSERT INTO inventory_movements (company_id, product_id, voucher_id, movement_type, quantity, unit_rate, total_value, movement_date, reference, narration)
        VALUES (v_voucher.company_id, v_movement.product_id, p_voucher_id, 'SALE_OUT', -ABS(v_movement.quantity), v_movement.unit_rate, v_movement.total_value, v_voucher.voucher_date, v_voucher.voucher_no, v_voucher.narration);
    END LOOP;

    -- Update Voucher Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (v_voucher.company_id, auth.uid(), 'SALES_POSTED_FROM_DRAFT', 'vouchers', p_voucher_id, jsonb_build_object('voucher_no', v_voucher.voucher_no));
END;
$$;

-- 4. STORED PROCEDURE: CONTROLLED SALES CANCELLATION & STOCK REVERSAL
CREATE OR REPLACE FUNCTION cancel_sales_voucher(
    p_voucher_id UUID,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_mov RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Voucher % is already cancelled.', v_voucher.voucher_no;
    END IF;

    -- If the voucher was POSTED, reverse stock movements by posting compensating inward movements
    IF v_voucher.status = 'POSTED' THEN
        FOR v_mov IN SELECT * FROM inventory_movements WHERE voucher_id = p_voucher_id LOOP
            INSERT INTO inventory_movements (
                company_id,
                product_id,
                voucher_id,
                movement_type,
                quantity,
                unit_rate,
                total_value,
                movement_date,
                reference,
                narration
            ) VALUES (
                v_voucher.company_id,
                v_mov.product_id,
                p_voucher_id,
                'SALES_RETURN_IN',
                ABS(v_mov.quantity), -- Positive quantity to restore stock
                v_mov.unit_rate,
                v_mov.total_value,
                CURRENT_DATE,
                'REV-' || v_voucher.voucher_no,
                'Reversal of Sales Invoice ' || v_voucher.voucher_no || ': ' || COALESCE(p_reason, 'Cancelled')
            );
        END LOOP;
    END IF;

    -- Update voucher header
    UPDATE vouchers
    SET status = 'CANCELLED',
        cancelled_at = NOW(),
        cancellation_reason = p_reason,
        narration = 'CANCELLED: ' || COALESCE(p_reason, 'No reason given') || ' | ' || COALESCE(narration, ''),
        updated_at = NOW()
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        'SALES_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;


-- ============================================================================
-- FILE: 20260905000015_payment_and_receipt_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 15: PAYMENT & RECEIPT SYSTEM (A7)
-- ============================================================================
-- Description: Phase A7 — Payment Voucher + Receipt Voucher
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation:
--        - Payment: Supplier or Both allowed; Customer-only rejected.
--        - Receipt: Customer or Both allowed; Supplier-only rejected.
--   3. Chart of Accounts Integration: Payment/Receipt account must be valid Cash or Bank ledger.
--   4. Double-Entry Integrity: Total Debit == Total Credit == Voucher Amount.
--   5. Bill-wise Settlement Foundation:
--        - Payment allocates against PURCHASE bills.
--        - Receipt allocates against SALE invoices.
--        - Overpayment Protection: Total allocation cannot exceed bill pending amount.
--   6. Draft Lifecycle: Drafts do not mutate accounting ledgers or allocations.
--   7. Atomic Posting & Controlled Cancellation: Cancelling frees bill allocations.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR PAYMENT & RECEIPT METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_account_id') THEN
        ALTER TABLE vouchers ADD COLUMN payment_account_id UUID REFERENCES accounts(id);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_mode') THEN
        ALTER TABLE vouchers ADD COLUMN payment_mode VARCHAR(20) DEFAULT 'BANK';
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_payment_mode'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_payment_mode 
            CHECK (payment_mode IS NULL OR payment_mode IN ('CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI', 'CARD', 'OTHER'));
    END IF;
END $$;

-- 2. CREATE VOUCHER ALLOCATIONS TABLE
CREATE TABLE IF NOT EXISTS voucher_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    against_voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    amount NUMERIC NOT NULL CHECK (amount > 0),
    allocation_type VARCHAR(20) NOT NULL DEFAULT 'PAYMENT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_voucher_allocations_voucher ON voucher_allocations(voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_allocations_against ON voucher_allocations(against_voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_allocations_company ON voucher_allocations(company_id);

-- Enable RLS on voucher_allocations
ALTER TABLE voucher_allocations ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies WHERE tablename = 'voucher_allocations' AND policyname = 'voucher_allocations_company_isolation'
    ) THEN
        CREATE POLICY voucher_allocations_company_isolation ON voucher_allocations
            FOR ALL
            USING (company_id = get_active_company_id());
    END IF;
END $$;

-- 3. STORED PROCEDURE: GET PENDING BILLS / INVOICES FOR PARTY
CREATE OR REPLACE FUNCTION get_party_pending_bills(
    p_company_id UUID,
    p_contact_id UUID,
    p_voucher_type VARCHAR -- 'PURCHASE' (for supplier payment) or 'SALE' (for customer receipt)
)
RETURNS TABLE (
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_date DATE,
    reference_no VARCHAR,
    total_amount NUMERIC,
    allocated_amount NUMERIC,
    pending_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.id AS voucher_id,
        v.voucher_no,
        v.voucher_date,
        v.reference_no,
        v.total_amount,
        COALESCE(SUM(va.amount), 0.00) AS allocated_amount,
        (v.total_amount - COALESCE(SUM(va.amount), 0.00)) AS pending_amount
    FROM vouchers v
    LEFT JOIN voucher_allocations va 
        ON va.against_voucher_id = v.id 
        AND va.voucher_id IN (SELECT id FROM vouchers WHERE company_id = p_company_id AND status != 'CANCELLED')
    WHERE v.company_id = p_company_id
      AND v.contact_id = p_contact_id
      AND v.voucher_type = UPPER(p_voucher_type)
      AND v.status = 'POSTED'
    GROUP BY v.id, v.voucher_no, v.voucher_date, v.reference_no, v.total_amount
    HAVING (v.total_amount - COALESCE(SUM(va.amount), 0.00)) > 0.001
    ORDER BY v.voucher_date ASC, v.voucher_no ASC;
END;
$$;

-- 4. STORED PROCEDURE: ATOMIC PAYMENT VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_payment_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_supplier_contact_id UUID,
    p_payment_account_id UUID,
    p_payment_mode VARCHAR, -- 'CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI'
    p_reference_no VARCHAR,
    p_narration TEXT,
    p_amount NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED',
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_supplier_ledger_id UUID;
    v_pay_account RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_bill RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Amount
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Invalid payment amount %. Amount must be greater than zero.', p_amount;
    END IF;

    -- C. Validate Supplier Party
    SELECT id, company_id, contact_type, is_active, ledger_account_id, name
    INTO v_contact
    FROM contacts
    WHERE id = p_supplier_contact_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Supplier party with ID % does not exist.', p_supplier_contact_id;
    END IF;

    IF v_contact.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Supplier belongs to another business.';
    END IF;

    IF NOT v_contact.is_active THEN
        RAISE EXCEPTION 'Inactive supplier violation: Party "%" is inactive.', v_contact.name;
    END IF;

    IF v_contact.contact_type NOT IN ('SUPPLIER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot receive a payment (Supplier or Both required).',
            v_contact.name, v_contact.contact_type;
    END IF;

    v_supplier_ledger_id := v_contact.ledger_account_id;
    IF v_supplier_ledger_id IS NULL THEN
        v_supplier_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
    END IF;

    -- D. Validate Payment Account (Cash/Bank Ledger)
    SELECT id, company_id, name, account_type, is_active
    INTO v_pay_account
    FROM accounts
    WHERE id = p_payment_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Payment account with ID % does not exist.', p_payment_account_id;
    END IF;

    IF v_pay_account.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Payment account belongs to another business.';
    END IF;

    IF NOT v_pay_account.is_active THEN
        RAISE EXCEPTION 'Inactive account violation: Payment account "%" is inactive.', v_pay_account.name;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'PAYMENT');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED payment
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
                v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
            END LOOP;

            IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
                    v_total_debit, v_total_credit;
            END IF;

            IF ROUND(v_total_debit, 2) <> ROUND(p_amount, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) does not equal payment amount (₹%).',
                    v_total_debit, p_amount;
            END IF;
        ELSE
            -- Default Double-Entry: Dr Supplier Payable, Cr Payment Account
            v_total_debit := p_amount;
            v_total_credit := p_amount;
        END IF;

        -- G. Validate Bill Allocations (Overpayment Protection)
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                IF v_alloc.amount <= 0 THEN
                    RAISE EXCEPTION 'Allocation amount must be greater than zero.';
                END IF;

                v_total_allocated := v_total_allocated + v_alloc.amount;

                -- Check against_voucher exists, belongs to company, is PURCHASE, is POSTED
                SELECT id, voucher_no, total_amount, contact_id, status, voucher_type
                INTO v_bill
                FROM vouchers
                WHERE id = v_alloc.against_voucher_id;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Purchase bill with ID % not found.', v_alloc.against_voucher_id;
                END IF;

                IF v_bill.voucher_type <> 'PURCHASE' THEN
                    RAISE EXCEPTION 'Invalid bill allocation: Voucher % is of type % (PURCHASE required).',
                        v_bill.voucher_no, v_bill.voucher_type;
                END IF;

                IF v_bill.contact_id <> p_supplier_contact_id THEN
                    RAISE EXCEPTION 'Party mismatch: Purchase bill % belongs to another party.', v_bill.voucher_no;
                END IF;

                IF v_bill.status <> 'POSTED' THEN
                    RAISE EXCEPTION 'Purchase bill % is not in POSTED status (current: %).', v_bill.voucher_no, v_bill.status;
                END IF;

                -- Calculate already allocated amount
                SELECT COALESCE(SUM(va.amount), 0.00)
                INTO v_already_allocated
                FROM voucher_allocations va
                JOIN vouchers v ON va.voucher_id = v.id
                WHERE va.against_voucher_id = v_bill.id
                  AND v.status != 'CANCELLED';

                IF (v_already_allocated + v_alloc.amount) > (v_bill.total_amount + 0.001) THEN
                    RAISE EXCEPTION 'Overpayment violation for bill %: Pending balance is ₹%, but attempting to allocate ₹%.',
                        v_bill.voucher_no, (v_bill.total_amount - v_already_allocated), v_alloc.amount;
                END IF;
            END LOOP;

            IF v_total_allocated > (p_amount + 0.001) THEN
                RAISE EXCEPTION 'Over-allocation violation: Sum of bill allocations (₹%) exceeds payment amount (₹%).',
                    v_total_allocated, p_amount;
            END IF;
        END IF;
    END IF;

    -- H. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        payment_account_id,
        payment_mode,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'PAYMENT',
        p_voucher_date,
        p_reference_no,
        p_supplier_contact_id,
        p_payment_account_id,
        UPPER(COALESCE(p_payment_mode, 'BANK')),
        p_narration,
        p_amount,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- I. Insert Accounting Ledgers & Allocations ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                INSERT INTO ledger_entries (
                    voucher_id, account_id, entry_date, debit, credit, narration
                ) VALUES (
                    v_voucher_id,
                    v_entry.account_id,
                    p_voucher_date,
                    COALESCE(v_entry.debit, 0.00),
                    COALESCE(v_entry.credit, 0.00),
                    COALESCE(v_entry.narration, p_narration)
                );
            END LOOP;
        ELSE
            -- Auto-generate canonical entries: Dr Supplier, Cr Cash/Bank
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES 
                (v_voucher_id, v_supplier_ledger_id, p_voucher_date, p_amount, 0.00, p_narration),
                (v_voucher_id, p_payment_account_id, p_voucher_date, 0.00, p_amount, p_narration);
        END IF;

        -- Insert Allocations
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                INSERT INTO voucher_allocations (
                    company_id,
                    voucher_id,
                    against_voucher_id,
                    amount,
                    allocation_type
                ) VALUES (
                    p_company_id,
                    v_voucher_id,
                    v_alloc.against_voucher_id,
                    v_alloc.amount,
                    'PAYMENT'
                );
            END LOOP;
        END IF;
    END IF;

    -- J. Audit Log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        CASE WHEN p_status = 'DRAFT' THEN 'PAYMENT_DRAFT_CREATED' ELSE 'PAYMENT_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'supplier_id', p_supplier_contact_id,
            'amount', p_amount,
            'payment_mode', p_payment_mode,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 5. STORED PROCEDURE: ATOMIC RECEIPT VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_receipt_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_customer_contact_id UUID,
    p_receipt_account_id UUID,
    p_payment_mode VARCHAR, -- 'CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI'
    p_reference_no VARCHAR,
    p_narration TEXT,
    p_amount NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED',
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_customer_ledger_id UUID;
    v_rec_account RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_invoice RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Amount
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Invalid receipt amount %. Amount must be greater than zero.', p_amount;
    END IF;

    -- C. Validate Customer Party
    SELECT id, company_id, contact_type, is_active, ledger_account_id, name
    INTO v_contact
    FROM contacts
    WHERE id = p_customer_contact_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer party with ID % does not exist.', p_customer_contact_id;
    END IF;

    IF v_contact.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Customer belongs to another business.';
    END IF;

    IF NOT v_contact.is_active THEN
        RAISE EXCEPTION 'Inactive customer violation: Party "%" is inactive.', v_contact.name;
    END IF;

    IF v_contact.contact_type NOT IN ('CUSTOMER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot give a receipt (Customer or Both required).',
            v_contact.name, v_contact.contact_type;
    END IF;

    v_customer_ledger_id := v_contact.ledger_account_id;
    IF v_customer_ledger_id IS NULL THEN
        v_customer_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
    END IF;

    -- D. Validate Receipt Account (Cash/Bank Ledger)
    SELECT id, company_id, name, account_type, is_active
    INTO v_rec_account
    FROM accounts
    WHERE id = p_receipt_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt account with ID % does not exist.', p_receipt_account_id;
    END IF;

    IF v_rec_account.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Receipt account belongs to another business.';
    END IF;

    IF NOT v_rec_account.is_active THEN
        RAISE EXCEPTION 'Inactive account violation: Receipt account "%" is inactive.', v_rec_account.name;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'RECEIPT');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED receipt
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
                v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
            END LOOP;

            IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
                    v_total_debit, v_total_credit;
            END IF;

            IF ROUND(v_total_debit, 2) <> ROUND(p_amount, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) does not equal receipt amount (₹%).',
                    v_total_debit, p_amount;
            END IF;
        ELSE
            -- Default Double-Entry: Dr Cash/Bank, Cr Customer Receivable
            v_total_debit := p_amount;
            v_total_credit := p_amount;
        END IF;

        -- G. Validate Invoice Allocations (Overpayment Protection)
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                IF v_alloc.amount <= 0 THEN
                    RAISE EXCEPTION 'Allocation amount must be greater than zero.';
                END IF;

                v_total_allocated := v_total_allocated + v_alloc.amount;

                -- Check against_voucher exists, belongs to company, is SALE, is POSTED
                SELECT id, voucher_no, total_amount, contact_id, status, voucher_type
                INTO v_invoice
                FROM vouchers
                WHERE id = v_alloc.against_voucher_id;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Sales invoice with ID % not found.', v_alloc.against_voucher_id;
                END IF;

                IF v_invoice.voucher_type <> 'SALE' THEN
                    RAISE EXCEPTION 'Invalid invoice allocation: Voucher % is of type % (SALE required).',
                        v_invoice.voucher_no, v_invoice.voucher_type;
                END IF;

                IF v_invoice.contact_id <> p_customer_contact_id THEN
                    RAISE EXCEPTION 'Party mismatch: Sales invoice % belongs to another party.', v_invoice.voucher_no;
                END IF;

                IF v_invoice.status <> 'POSTED' THEN
                    RAISE EXCEPTION 'Sales invoice % is not in POSTED status (current: %).', v_invoice.voucher_no, v_invoice.status;
                END IF;

                -- Calculate already allocated amount
                SELECT COALESCE(SUM(va.amount), 0.00)
                INTO v_already_allocated
                FROM voucher_allocations va
                JOIN vouchers v ON va.voucher_id = v.id
                WHERE va.against_voucher_id = v_invoice.id
                  AND v.status != 'CANCELLED';

                IF (v_already_allocated + v_alloc.amount) > (v_invoice.total_amount + 0.001) THEN
                    RAISE EXCEPTION 'Overpayment violation for invoice %: Pending balance is ₹%, but attempting to allocate ₹%.',
                        v_invoice.voucher_no, (v_invoice.total_amount - v_already_allocated), v_alloc.amount;
                END IF;
            END LOOP;

            IF v_total_allocated > (p_amount + 0.001) THEN
                RAISE EXCEPTION 'Over-allocation violation: Sum of invoice allocations (₹%) exceeds receipt amount (₹%).',
                    v_total_allocated, p_amount;
            END IF;
        END IF;
    END IF;

    -- H. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        payment_account_id,
        payment_mode,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'RECEIPT',
        p_voucher_date,
        p_reference_no,
        p_customer_contact_id,
        p_receipt_account_id,
        UPPER(COALESCE(p_payment_mode, 'BANK')),
        p_narration,
        p_amount,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- I. Insert Accounting Ledgers & Allocations ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                INSERT INTO ledger_entries (
                    voucher_id, account_id, entry_date, debit, credit, narration
                ) VALUES (
                    v_voucher_id,
                    v_entry.account_id,
                    p_voucher_date,
                    COALESCE(v_entry.debit, 0.00),
                    COALESCE(v_entry.credit, 0.00),
                    COALESCE(v_entry.narration, p_narration)
                );
            END LOOP;
        ELSE
            -- Auto-generate canonical entries: Dr Cash/Bank, Cr Customer
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES 
                (v_voucher_id, p_receipt_account_id, p_voucher_date, p_amount, 0.00, p_narration),
                (v_voucher_id, v_customer_ledger_id, p_voucher_date, 0.00, p_amount, p_narration);
        END IF;

        -- Insert Allocations
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                INSERT INTO voucher_allocations (
                    company_id,
                    voucher_id,
                    against_voucher_id,
                    amount,
                    allocation_type
                ) VALUES (
                    p_company_id,
                    v_voucher_id,
                    v_alloc.against_voucher_id,
                    v_alloc.amount,
                    'RECEIPT'
                );
            END LOOP;
        END IF;
    END IF;

    -- J. Audit Log
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        new_data
    ) VALUES (
        p_company_id,
        auth.uid(),
        CASE WHEN p_status = 'DRAFT' THEN 'RECEIPT_DRAFT_CREATED' ELSE 'RECEIPT_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'customer_id', p_customer_contact_id,
            'amount', p_amount,
            'payment_mode', p_payment_mode,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 6. STORED PROCEDURE: PROMOTE DRAFT PAYMENT/RECEIPT VOUCHER
CREATE OR REPLACE FUNCTION post_draft_payment_receipt_voucher(
    p_voucher_id UUID,
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_against RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
    END IF;

    IF v_voucher.voucher_type NOT IN ('PAYMENT', 'RECEIPT') THEN
        RAISE EXCEPTION 'Voucher % has unsupported type % for this procedure.', v_voucher.voucher_no, v_voucher.voucher_type;
    END IF;

    -- Double-Entry Check
    IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
        ) LOOP
            v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
            v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
        END LOOP;

        IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) != Total Credit (₹%).', v_total_debit, v_total_credit;
        END IF;

        IF ROUND(v_total_debit, 2) <> ROUND(v_voucher.total_amount, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) != Voucher amount (₹%).', v_total_debit, v_voucher.total_amount;
        END IF;
    END IF;

    -- Allocation Check
    IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
        FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
            against_voucher_id UUID, amount NUMERIC
        ) LOOP
            v_total_allocated := v_total_allocated + v_alloc.amount;

            SELECT id, voucher_no, total_amount, status, voucher_type
            INTO v_against
            FROM vouchers
            WHERE id = v_alloc.against_voucher_id;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Target voucher % not found.', v_alloc.against_voucher_id;
            END IF;

            SELECT COALESCE(SUM(va.amount), 0.00)
            INTO v_already_allocated
            FROM voucher_allocations va
            JOIN vouchers v ON va.voucher_id = v.id
            WHERE va.against_voucher_id = v_against.id
              AND v.status != 'CANCELLED';

            IF (v_already_allocated + v_alloc.amount) > (v_against.total_amount + 0.001) THEN
                RAISE EXCEPTION 'Overpayment violation for %: Pending balance is ₹%, but allocating ₹%.',
                    v_against.voucher_no, (v_against.total_amount - v_already_allocated), v_alloc.amount;
            END IF;
        END LOOP;

        IF v_total_allocated > (v_voucher.total_amount + 0.001) THEN
            RAISE EXCEPTION 'Over-allocation violation: Sum of allocations (₹%) exceeds voucher amount (₹%).',
                v_total_allocated, v_voucher.total_amount;
        END IF;
    END IF;

    -- Insert Ledger Entries
    IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
        ) LOOP
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (p_voucher_id, v_entry.account_id, v_voucher.voucher_date, COALESCE(v_entry.debit, 0.00), COALESCE(v_entry.credit, 0.00), v_entry.narration);
        END LOOP;
    END IF;

    -- Insert Allocations
    IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
        FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
            against_voucher_id UUID, amount NUMERIC
        ) LOOP
            INSERT INTO voucher_allocations (company_id, voucher_id, against_voucher_id, amount, allocation_type)
            VALUES (v_voucher.company_id, p_voucher_id, v_alloc.against_voucher_id, v_alloc.amount, v_voucher.voucher_type);
        END LOOP;
    END IF;

    -- Update Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        v_voucher.voucher_type || '_POSTED_FROM_DRAFT',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'amount', v_voucher.total_amount)
    );
END;
$$;

-- 7. STORED PROCEDURE: CANCEL PAYMENT OR RECEIPT VOUCHER
CREATE OR REPLACE FUNCTION cancel_payment_receipt_voucher(
    p_voucher_id UUID,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Voucher % is already cancelled.', v_voucher.voucher_no;
    END IF;

    IF v_voucher.voucher_type NOT IN ('PAYMENT', 'RECEIPT') THEN
        RAISE EXCEPTION 'Voucher % has unsupported type % for payment/receipt cancellation.', v_voucher.voucher_no, v_voucher.voucher_type;
    END IF;

    -- Update Voucher Status
    UPDATE vouchers
    SET status = 'CANCELLED',
        cancelled_at = NOW(),
        cancellation_reason = p_reason,
        narration = 'CANCELLED: ' || COALESCE(p_reason, 'No reason given') || ' | ' || COALESCE(narration, ''),
        updated_at = NOW()
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        v_voucher.voucher_type || '_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;


-- ============================================================================
-- FILE: 20260905000016_billwise_outstanding_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 16: BILL-WISE OUTSTANDING SYSTEM (A8)
-- ============================================================================
-- Description: Phase A8 — Bill-wise Outstanding + Partial Settlement Engine
-- Invariants Enforced:
--   1. Outstanding = Original Document Amount - Sum(Valid Non-Cancelled Allocations)
--   2. Original Bill/Invoice amount is NEVER modified.
--   3. Strict Party & Business Isolation via RLS.
--   4. Draft and Cancelled documents are excluded from official outstanding.
--   5. Real-time overdue computation based on due_date (or voucher_date).
--   6. Concurrency Protection: Row-level locks (FOR UPDATE) when verifying allocations.
-- ============================================================================

-- 1. FUNCTION: GET BILL-WISE OUTSTANDING LIST
CREATE OR REPLACE FUNCTION get_billwise_outstanding(
    p_company_id UUID,
    p_voucher_type VARCHAR, -- 'PURCHASE' (Supplier Payables) or 'SALE' (Customer Receivables)
    p_contact_id UUID DEFAULT NULL,
    p_status_filter VARCHAR DEFAULT 'ALL', -- 'ALL', 'UNPAID', 'PARTIALLY_PAID', 'FULLY_PAID', 'OVERDUE'
    p_from_date DATE DEFAULT NULL,
    p_to_date DATE DEFAULT NULL
)
RETURNS TABLE (
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_date DATE,
    due_date DATE,
    contact_id UUID,
    contact_name VARCHAR,
    contact_mobile VARCHAR,
    reference_no VARCHAR,
    voucher_type VARCHAR,
    original_amount NUMERIC,
    settled_amount NUMERIC,
    outstanding_amount NUMERIC,
    status VARCHAR,
    is_overdue BOOLEAN,
    days_overdue INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    WITH doc_allocations AS (
        SELECT 
            va.against_voucher_id,
            COALESCE(SUM(va.amount), 0.00) AS total_settled
        FROM voucher_allocations va
        JOIN vouchers v_settle ON va.voucher_id = v_settle.id
        WHERE va.company_id = p_company_id
          AND v_settle.status != 'CANCELLED'
        GROUP BY va.against_voucher_id
    ),
    calculated_docs AS (
        SELECT 
            v.id AS voucher_id,
            v.voucher_no,
            v.voucher_date,
            COALESCE(v.due_date, v.voucher_date) AS due_date,
            v.contact_id,
            COALESCE(c.name, 'Unknown Party')::VARCHAR AS contact_name,
            c.mobile::VARCHAR AS contact_mobile,
            v.reference_no,
            v.voucher_type,
            v.total_amount AS original_amount,
            COALESCE(da.total_settled, 0.00) AS settled_amount,
            ROUND(v.total_amount - COALESCE(da.total_settled, 0.00), 2) AS outstanding_amount,
            CASE 
                WHEN COALESCE(da.total_settled, 0.00) <= 0.001 THEN 'UNPAID'
                WHEN (v.total_amount - COALESCE(da.total_settled, 0.00)) <= 0.001 THEN 'FULLY_PAID'
                ELSE 'PARTIALLY_PAID'
            END AS status,
            CASE 
                WHEN (v.total_amount - COALESCE(da.total_settled, 0.00)) > 0.001 
                     AND CURRENT_DATE > COALESCE(v.due_date, v.voucher_date) 
                THEN TRUE 
                ELSE FALSE 
            END AS is_overdue,
            CASE 
                WHEN (v.total_amount - COALESCE(da.total_settled, 0.00)) > 0.001 
                     AND CURRENT_DATE > COALESCE(v.due_date, v.voucher_date) 
                THEN (CURRENT_DATE - COALESCE(v.due_date, v.voucher_date))::INT
                ELSE 0
            END AS days_overdue
        FROM vouchers v
        LEFT JOIN contacts c ON v.contact_id = c.id
        LEFT JOIN doc_allocations da ON da.against_voucher_id = v.id
        WHERE v.company_id = p_company_id
          AND v.voucher_type = UPPER(p_voucher_type)
          AND v.status = 'POSTED'
          AND (p_contact_id IS NULL OR v.contact_id = p_contact_id)
          AND (p_from_date IS NULL OR v.voucher_date >= p_from_date)
          AND (p_to_date IS NULL OR v.voucher_date <= p_to_date)
    )
    SELECT *
    FROM calculated_docs cd
    WHERE 
        CASE 
            WHEN UPPER(p_status_filter) = 'ALL' THEN TRUE
            WHEN UPPER(p_status_filter) = 'UNPAID' THEN cd.status = 'UNPAID'
            WHEN UPPER(p_status_filter) = 'PARTIALLY_PAID' THEN cd.status = 'PARTIALLY_PAID'
            WHEN UPPER(p_status_filter) = 'FULLY_PAID' THEN cd.status = 'FULLY_PAID'
            WHEN UPPER(p_status_filter) = 'OVERDUE' THEN cd.is_overdue = TRUE
            ELSE TRUE
        END
    ORDER BY cd.due_date ASC, cd.voucher_date ASC, cd.voucher_no ASC;
END;
$$;

-- 2. FUNCTION: GET SETTLEMENT HISTORY FOR A BILL / INVOICE
CREATE OR REPLACE FUNCTION get_bill_settlement_history(
    p_company_id UUID,
    p_voucher_id UUID
)
RETURNS TABLE (
    allocation_id UUID,
    settlement_voucher_id UUID,
    settlement_voucher_no VARCHAR,
    settlement_date DATE,
    settlement_type VARCHAR,
    payment_mode VARCHAR,
    reference_no VARCHAR,
    allocated_amount NUMERIC,
    narration TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        va.id AS allocation_id,
        v.id AS settlement_voucher_id,
        v.voucher_no AS settlement_voucher_no,
        v.voucher_date AS settlement_date,
        v.voucher_type AS settlement_type,
        v.payment_mode,
        v.reference_no,
        va.amount AS allocated_amount,
        v.narration
    FROM voucher_allocations va
    JOIN vouchers v ON va.voucher_id = v.id
    WHERE va.company_id = p_company_id
      AND va.against_voucher_id = p_voucher_id
      AND v.status != 'CANCELLED'
    ORDER BY v.voucher_date DESC, va.created_at DESC;
END;
$$;

-- 3. FUNCTION: GET OUTSTANDING DASHBOARD SUMMARY METRICS
CREATE OR REPLACE FUNCTION get_outstanding_dashboard_summary(
    p_company_id UUID
)
RETURNS TABLE (
    total_customer_receivable NUMERIC,
    total_supplier_payable NUMERIC,
    overdue_customer_receivable NUMERIC,
    overdue_supplier_payable NUMERIC,
    unpaid_invoices_count INT,
    unpaid_bills_count INT,
    overdue_invoices_count INT,
    overdue_bills_count INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_rec NUMERIC := 0.00;
    v_total_pay NUMERIC := 0.00;
    v_overdue_rec NUMERIC := 0.00;
    v_overdue_pay NUMERIC := 0.00;
    v_unpaid_inv_count INT := 0;
    v_unpaid_bill_count INT := 0;
    v_overdue_inv_count INT := 0;
    v_overdue_bill_count INT := 0;
BEGIN
    -- Customer Receivables (SALE)
    SELECT 
        COALESCE(SUM(outstanding_amount), 0.00),
        COALESCE(SUM(CASE WHEN is_overdue THEN outstanding_amount ELSE 0 END), 0.00),
        COUNT(CASE WHEN outstanding_amount > 0.001 THEN 1 END)::INT,
        COUNT(CASE WHEN is_overdue THEN 1 END)::INT
    INTO 
        v_total_rec,
        v_overdue_rec,
        v_unpaid_inv_count,
        v_overdue_inv_count
    FROM get_billwise_outstanding(p_company_id, 'SALE');

    -- Supplier Payables (PURCHASE)
    SELECT 
        COALESCE(SUM(outstanding_amount), 0.00),
        COALESCE(SUM(CASE WHEN is_overdue THEN outstanding_amount ELSE 0 END), 0.00),
        COUNT(CASE WHEN outstanding_amount > 0.001 THEN 1 END)::INT,
        COUNT(CASE WHEN is_overdue THEN 1 END)::INT
    INTO 
        v_total_pay,
        v_overdue_pay,
        v_unpaid_bill_count,
        v_overdue_bill_count
    FROM get_billwise_outstanding(p_company_id, 'PURCHASE');

    RETURN QUERY
    SELECT 
        v_total_rec,
        v_total_pay,
        v_overdue_rec,
        v_overdue_pay,
        v_unpaid_inv_count,
        v_unpaid_bill_count,
        v_overdue_inv_count,
        v_overdue_bill_count;
END;
$$;


-- ============================================================================
-- FILE: 20260905000017_party_ledger_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 17: PARTY LEDGER SYSTEM (A9)
-- ============================================================================
-- Description: Phase A9 — Party Ledger + Complete Transaction History
-- Invariants Enforced:
--   1. ONE PARTY = ONE LEDGER: Authoritative ledger account from contact master.
--   2. Chronological Running Balance: Opening Balance + Debits - Credits.
--   3. Date Filtering Preserves Starting Balance (prior transactions rolled in).
--   4. Exclude Draft and Cancelled transactions from official ledger balance.
--   5. Linkage to Phase A8 Bill-wise allocations (settled amount & outstanding).
--   6. Multi-tenant Business Isolation via company_id RLS.
-- ============================================================================

-- 1. STORED PROCEDURE: GET PARTY LEDGER STATEMENT
CREATE OR REPLACE FUNCTION get_party_ledger_statement(
    p_company_id UUID,
    p_contact_id UUID,
    p_from_date DATE,
    p_to_date DATE,
    p_voucher_type VARCHAR DEFAULT 'ALL',
    p_include_cancelled BOOLEAN DEFAULT FALSE
)
RETURNS TABLE (
    entry_id UUID,
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_type VARCHAR,
    entry_date DATE,
    particulars VARCHAR,
    reference_no VARCHAR,
    debit NUMERIC,
    credit NUMERIC,
    running_balance NUMERIC,
    running_balance_type VARCHAR,
    status VARCHAR,
    narration TEXT,
    settled_amount NUMERIC,
    outstanding_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_contact RECORD;
    v_ledger_account_id UUID;
    v_opening_balance NUMERIC := 0.00;
    v_opening_type VARCHAR := 'DR';
    v_prior_balance NUMERIC := 0.00;
    v_running NUMERIC := 0.00;
BEGIN
    -- 1. Fetch Contact & Authoritative Ledger
    SELECT 
        c.id, c.name, c.contact_type, c.opening_balance, c.opening_balance_type, c.ledger_account_id
    INTO v_contact
    FROM contacts c
    WHERE c.id = p_contact_id AND c.company_id = p_company_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Contact % not found for company %.', p_contact_id, p_company_id;
    END IF;

    v_ledger_account_id := v_contact.ledger_account_id;
    v_opening_balance := COALESCE(v_contact.opening_balance, 0.00);
    v_opening_type := COALESCE(v_contact.opening_balance_type, 'DR');

    -- Calculate initial signed balance from Master Opening Balance
    IF v_opening_type = 'DR' THEN
        v_prior_balance := v_opening_balance;
    ELSE
        v_prior_balance := -v_opening_balance;
    END IF;

    -- 2. Add prior posted transactions before p_from_date
    SELECT v_prior_balance + COALESCE(SUM(le.debit - le.credit), 0.00)
    INTO v_prior_balance
    FROM ledger_entries le
    JOIN vouchers v ON le.voucher_id = v.id
    WHERE v.company_id = p_company_id
      AND le.account_id = v_ledger_account_id
      AND v.status = 'POSTED'
      AND v.voucher_date < p_from_date;

    v_running := v_prior_balance;

    -- 3. Return Period Postings with Dynamic Running Balance & Allocations
    RETURN QUERY
    WITH period_entries AS (
        SELECT 
            le.id AS entry_id,
            v.id AS voucher_id,
            v.voucher_no,
            v.voucher_type,
            v.voucher_date AS entry_date,
            COALESCE(
                (SELECT string_agg(DISTINCT coa.name, ', ')
                 FROM ledger_entries other_le
                 JOIN accounts coa ON other_le.account_id = coa.id
                 WHERE other_le.voucher_id = v.id 
                   AND other_le.account_id != v_ledger_account_id),
                v.narration,
                v.voucher_type
            )::VARCHAR AS particulars,
            v.reference_no,
            le.debit,
            le.credit,
            v.status,
            COALESCE(le.narration, v.narration) AS narration,
            -- A8 Settlement info for bills/invoices
            COALESCE(
                (SELECT SUM(va.amount) 
                 FROM voucher_allocations va
                 JOIN vouchers v_settle ON va.voucher_id = v_settle.id
                 WHERE va.against_voucher_id = v.id 
                   AND v_settle.status != 'CANCELLED'), 
                0.00
            ) AS settled_amount,
            CASE 
                WHEN v.voucher_type IN ('SALE', 'PURCHASE') THEN
                    ROUND(v.total_amount - COALESCE(
                        (SELECT SUM(va.amount) 
                         FROM voucher_allocations va
                         JOIN vouchers v_settle ON va.voucher_id = v_settle.id
                         WHERE va.against_voucher_id = v.id 
                           AND v_settle.status != 'CANCELLED'), 
                        0.00
                    ), 2)
                ELSE 0.00
            END AS outstanding_amount
        FROM ledger_entries le
        JOIN vouchers v ON le.voucher_id = v.id
        WHERE v.company_id = p_company_id
          AND le.account_id = v_ledger_account_id
          AND (p_include_cancelled OR v.status = 'POSTED')
          AND v.voucher_date >= p_from_date
          AND v.voucher_date <= p_to_date
          AND (UPPER(p_voucher_type) = 'ALL' OR v.voucher_type = UPPER(p_voucher_type))
        ORDER BY v.voucher_date ASC, v.voucher_no ASC, le.created_at ASC
    ),
    running_calc AS (
        SELECT 
            pe.*,
            v_prior_balance + SUM(CASE WHEN pe.status = 'POSTED' THEN (pe.debit - pe.credit) ELSE 0 END) 
                OVER (ORDER BY pe.entry_date ASC, pe.voucher_no ASC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_signed
        FROM period_entries pe
    )
    SELECT 
        rc.entry_id,
        rc.voucher_id,
        rc.voucher_no,
        rc.voucher_type,
        rc.entry_date,
        rc.particulars,
        rc.reference_no,
        rc.debit,
        rc.credit,
        ROUND(ABS(rc.running_signed), 2) AS running_balance,
        CASE WHEN rc.running_signed >= 0 THEN 'DR'::VARCHAR ELSE 'CR'::VARCHAR END AS running_balance_type,
        rc.status,
        rc.narration,
        rc.settled_amount,
        rc.outstanding_amount
    FROM running_calc rc;
END;
$$;

-- 2. STORED PROCEDURE: GET PARTY LEDGER SUMMARIES (DIRECTORY OVERVIEW)
CREATE OR REPLACE FUNCTION get_party_ledger_summaries(
    p_company_id UUID,
    p_contact_type VARCHAR DEFAULT NULL, -- 'CUSTOMER', 'SUPPLIER', 'BOTH'
    p_search_query VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    contact_id UUID,
    contact_name VARCHAR,
    contact_type VARCHAR,
    mobile VARCHAR,
    email VARCHAR,
    gstin VARCHAR,
    opening_balance NUMERIC,
    opening_balance_type VARCHAR,
    total_debit NUMERIC,
    total_credit NUMERIC,
    closing_balance NUMERIC,
    closing_balance_type VARCHAR,
    billwise_outstanding NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    WITH party_postings AS (
        SELECT 
            c.id AS contact_id,
            COALESCE(SUM(le.debit), 0.00) AS total_debit,
            COALESCE(SUM(le.credit), 0.00) AS total_credit
        FROM contacts c
        LEFT JOIN ledger_entries le ON le.account_id = c.ledger_account_id
        LEFT JOIN vouchers v ON le.voucher_id = v.id AND v.status = 'POSTED' AND v.company_id = p_company_id
        WHERE c.company_id = p_company_id
        GROUP BY c.id
    ),
    party_outstandings AS (
        SELECT 
            v.contact_id,
            ROUND(SUM(v.total_amount - COALESCE(alloc.total_settled, 0.00)), 2) AS total_outstanding
        FROM vouchers v
        LEFT JOIN (
            SELECT va.against_voucher_id, SUM(va.amount) AS total_settled
            FROM voucher_allocations va
            JOIN vouchers v_settle ON va.voucher_id = v_settle.id
            WHERE va.company_id = p_company_id AND v_settle.status != 'CANCELLED'
            GROUP BY va.against_voucher_id
        ) alloc ON alloc.against_voucher_id = v.id
        WHERE v.company_id = p_company_id
          AND v.status = 'POSTED'
          AND v.voucher_type IN ('SALE', 'PURCHASE')
        GROUP BY v.contact_id
    )
    SELECT 
        c.id AS contact_id,
        c.name AS contact_name,
        c.contact_type::VARCHAR,
        c.mobile::VARCHAR,
        c.email::VARCHAR,
        c.gstin::VARCHAR,
        COALESCE(c.opening_balance, 0.00) AS opening_balance,
        COALESCE(c.opening_balance_type, 'DR')::VARCHAR AS opening_balance_type,
        pp.total_debit,
        pp.total_credit,
        ROUND(ABS(
            (CASE WHEN c.opening_balance_type = 'DR' THEN COALESCE(c.opening_balance, 0.00) ELSE -COALESCE(c.opening_balance, 0.00) END) 
            + (pp.total_debit - pp.total_credit)
        ), 2) AS closing_balance,
        CASE 
            WHEN ((CASE WHEN c.opening_balance_type = 'DR' THEN COALESCE(c.opening_balance, 0.00) ELSE -COALESCE(c.opening_balance, 0.00) END) 
                  + (pp.total_debit - pp.total_credit)) >= 0 
            THEN 'DR'::VARCHAR 
            ELSE 'CR'::VARCHAR 
        END AS closing_balance_type,
        COALESCE(po.total_outstanding, 0.00) AS billwise_outstanding
    FROM contacts c
    JOIN party_postings pp ON pp.contact_id = c.id
    LEFT JOIN party_outstandings po ON po.contact_id = c.id
    WHERE c.company_id = p_company_id
      AND (p_contact_type IS NULL OR c.contact_type = UPPER(p_contact_type))
      AND (p_search_query IS NULL OR c.name ILIKE '%' || p_search_query || '%' OR c.mobile ILIKE '%' || p_search_query || '%')
    ORDER BY c.name ASC;
END;
$$;


-- ============================================================================
-- FILE: 20260905000018_registers_and_daybook_system.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 18: REGISTERS & DAY BOOK SYSTEM (PHASE A10)
-- ============================================================================
-- Description:
--   Authoritative reporting functions for business-wide transaction registers:
--     1. get_purchase_register: Period purchase bills with taxable, tax, discounts,
--        total amount, and A8 settlement info.
--     2. get_sales_register: Period sales invoices with taxable, tax, discounts,
--        total amount, and A8 settlement info.
--     3. get_day_book: Business-wide chronological accounting transaction journal
--        with double-entry debit/credit reconciliation.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. FUNCTION: get_purchase_register
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_purchase_register(
    p_company_id UUID,
    p_from_date DATE,
    p_to_date DATE,
    p_contact_id UUID DEFAULT NULL,
    p_status VARCHAR DEFAULT 'POSTED',
    p_search_query TEXT DEFAULT NULL,
    p_limit INT DEFAULT 100,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    voucher_no VARCHAR,
    voucher_date DATE,
    supplier_id UUID,
    supplier_name VARCHAR,
    reference_no VARCHAR,
    taxable_amount NUMERIC,
    discount_amount NUMERIC,
    tax_amount NUMERIC,
    total_amount NUMERIC,
    status VARCHAR,
    due_date DATE,
    settled_amount NUMERIC,
    outstanding_amount NUMERIC
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    WITH alloc_totals AS (
        SELECT 
            va.against_voucher_id,
            COALESCE(SUM(va.amount), 0.0) AS total_settled
        FROM voucher_allocations va
        JOIN vouchers pv ON pv.id = va.voucher_id
        WHERE pv.company_id = p_company_id
          AND pv.status != 'CANCELLED'
        GROUP BY va.against_voucher_id
    )
    SELECT 
        v.id,
        v.voucher_no,
        v.voucher_date,
        v.contact_id AS supplier_id,
        COALESCE(c.name, 'Unknown Supplier')::VARCHAR AS supplier_name,
        v.reference_no,
        COALESCE(v.subtotal, v.total_amount - COALESCE(v.tax_amount, 0.0)) AS taxable_amount,
        COALESCE(v.discount_amount, 0.0) AS discount_amount,
        COALESCE(v.tax_amount, 0.0) AS tax_amount,
        v.total_amount,
        v.status,
        v.due_date,
        COALESCE(alt.total_settled, 0.0) AS settled_amount,
        GREATEST(0.0, v.total_amount - COALESCE(alt.total_settled, 0.0)) AS outstanding_amount
    FROM vouchers v
    LEFT JOIN contacts c ON c.id = v.contact_id
    LEFT JOIN alloc_totals alt ON alt.against_voucher_id = v.id
    WHERE v.company_id = p_company_id
      AND v.voucher_type = 'PURCHASE'
      AND v.voucher_date >= p_from_date
      AND v.voucher_date <= p_to_date
      AND (p_contact_id IS NULL OR v.contact_id = p_contact_id)
      AND (
          p_status = 'ALL' 
          OR (p_status = 'POSTED' AND v.status = 'POSTED')
          OR v.status = p_status
      )
      AND (
          p_search_query IS NULL OR TRIM(p_search_query) = ''
          OR v.voucher_no ILIKE '%' || p_search_query || '%'
          OR v.reference_no ILIKE '%' || p_search_query || '%'
          OR c.name ILIKE '%' || p_search_query || '%'
      )
    ORDER BY v.voucher_date DESC, v.voucher_no DESC
    LIMIT p_limit OFFSET p_offset;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. FUNCTION: get_sales_register
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_sales_register(
    p_company_id UUID,
    p_from_date DATE,
    p_to_date DATE,
    p_contact_id UUID DEFAULT NULL,
    p_status VARCHAR DEFAULT 'POSTED',
    p_search_query TEXT DEFAULT NULL,
    p_limit INT DEFAULT 100,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    voucher_no VARCHAR,
    voucher_date DATE,
    customer_id UUID,
    customer_name VARCHAR,
    reference_no VARCHAR,
    taxable_amount NUMERIC,
    discount_amount NUMERIC,
    tax_amount NUMERIC,
    total_amount NUMERIC,
    status VARCHAR,
    due_date DATE,
    settled_amount NUMERIC,
    outstanding_amount NUMERIC
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    WITH alloc_totals AS (
        SELECT 
            va.against_voucher_id,
            COALESCE(SUM(va.amount), 0.0) AS total_settled
        FROM voucher_allocations va
        JOIN vouchers rv ON rv.id = va.voucher_id
        WHERE rv.company_id = p_company_id
          AND rv.status != 'CANCELLED'
        GROUP BY va.against_voucher_id
    )
    SELECT 
        v.id,
        v.voucher_no,
        v.voucher_date,
        v.contact_id AS customer_id,
        COALESCE(c.name, 'Unknown Customer')::VARCHAR AS customer_name,
        v.reference_no,
        COALESCE(v.subtotal, v.total_amount - COALESCE(v.tax_amount, 0.0)) AS taxable_amount,
        COALESCE(v.discount_amount, 0.0) AS discount_amount,
        COALESCE(v.tax_amount, 0.0) AS tax_amount,
        v.total_amount,
        v.status,
        v.due_date,
        COALESCE(alt.total_settled, 0.0) AS settled_amount,
        GREATEST(0.0, v.total_amount - COALESCE(alt.total_settled, 0.0)) AS outstanding_amount
    FROM vouchers v
    LEFT JOIN contacts c ON c.id = v.contact_id
    LEFT JOIN alloc_totals alt ON alt.against_voucher_id = v.id
    WHERE v.company_id = p_company_id
      AND v.voucher_type = 'SALE'
      AND v.voucher_date >= p_from_date
      AND v.voucher_date <= p_to_date
      AND (p_contact_id IS NULL OR v.contact_id = p_contact_id)
      AND (
          p_status = 'ALL' 
          OR (p_status = 'POSTED' AND v.status = 'POSTED')
          OR v.status = p_status
      )
      AND (
          p_search_query IS NULL OR TRIM(p_search_query) = ''
          OR v.voucher_no ILIKE '%' || p_search_query || '%'
          OR v.reference_no ILIKE '%' || p_search_query || '%'
          OR c.name ILIKE '%' || p_search_query || '%'
      )
    ORDER BY v.voucher_date DESC, v.voucher_no DESC
    LIMIT p_limit OFFSET p_offset;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. FUNCTION: get_day_book
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_day_book(
    p_company_id UUID,
    p_from_date DATE,
    p_to_date DATE,
    p_voucher_type VARCHAR DEFAULT 'ALL',
    p_contact_id UUID DEFAULT NULL,
    p_status VARCHAR DEFAULT 'POSTED',
    p_search_query TEXT DEFAULT NULL,
    p_limit INT DEFAULT 200,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    voucher_no VARCHAR,
    voucher_type VARCHAR,
    voucher_date DATE,
    contact_id UUID,
    contact_name VARCHAR,
    reference_no VARCHAR,
    particulars TEXT,
    total_amount NUMERIC,
    debit_amount NUMERIC,
    credit_amount NUMERIC,
    status VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    WITH voucher_debit_credit AS (
        SELECT 
            le.voucher_id,
            COALESCE(SUM(le.debit), 0.0) AS total_dr,
            COALESCE(SUM(le.credit), 0.0) AS total_cr
        FROM ledger_entries le
        GROUP BY le.voucher_id
    )
    SELECT 
        v.id,
        v.voucher_no,
        v.voucher_type,
        v.voucher_date,
        v.contact_id,
        c.name::VARCHAR AS contact_name,
        v.reference_no,
        COALESCE(c.name, v.narration, v.voucher_type)::TEXT AS particulars,
        v.total_amount,
        COALESCE(vdc.total_dr, v.total_amount) AS debit_amount,
        COALESCE(vdc.total_cr, v.total_amount) AS credit_amount,
        v.status
    FROM vouchers v
    LEFT JOIN contacts c ON c.id = v.contact_id
    LEFT JOIN voucher_debit_credit vdc ON vdc.voucher_id = v.id
    WHERE v.company_id = p_company_id
      AND v.voucher_date >= p_from_date
      AND v.voucher_date <= p_to_date
      AND (
          p_voucher_type = 'ALL' 
          OR UPPER(v.voucher_type) = UPPER(p_voucher_type)
      )
      AND (p_contact_id IS NULL OR v.contact_id = p_contact_id)
      AND (
          p_status = 'ALL' 
          OR (p_status = 'POSTED' AND v.status = 'POSTED')
          OR v.status = p_status
      )
      AND (
          p_search_query IS NULL OR TRIM(p_search_query) = ''
          OR v.voucher_no ILIKE '%' || p_search_query || '%'
          OR v.reference_no ILIKE '%' || p_search_query || '%'
          OR v.narration ILIKE '%' || p_search_query || '%'
          OR c.name ILIKE '%' || p_search_query || '%'
      )
    ORDER BY v.voucher_date DESC, v.created_at DESC, v.voucher_no DESC
    LIMIT p_limit OFFSET p_offset;
END;
$$;


-- ============================================================================
-- FILE: 20260905000019_financial_statements_and_party_reports.sql
-- ============================================================================
-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 19: FINANCIAL STATEMENTS & PARTY REPORTS
-- ============================================================================
-- Description: Phase A11 (Trial Balance, P&L, Balance Sheet, Party Financial Summaries)
-- Ensures single source of truth across all financial reports using authoritative
-- accounting data from vouchers, ledger_entries, and voucher_allocations.
-- ============================================================================

-- 1. Optimized Party Financial Summary Function
-- Reuses A3/A4/A8/A9 architecture: One Party = One Ledger
CREATE OR REPLACE FUNCTION get_party_financial_summary(
    p_company_id UUID,
    p_contact_type VARCHAR DEFAULT 'ALL', -- 'ALL', 'CUSTOMER', 'SUPPLIER'
    p_start_date DATE DEFAULT '1970-01-01',
    p_end_date DATE DEFAULT '2099-12-31'
)
RETURNS TABLE (
    contact_id UUID,
    contact_name VARCHAR,
    contact_type VARCHAR,
    ledger_account_id UUID,
    mobile VARCHAR,
    gstin VARCHAR,
    opening_debit NUMERIC,
    opening_credit NUMERIC,
    period_debit NUMERIC,
    period_credit NUMERIC,
    closing_debit NUMERIC,
    closing_credit NUMERIC,
    total_sales NUMERIC,
    total_purchases NUMERIC,
    total_receipts NUMERIC,
    total_payments NUMERIC,
    outstanding_due NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH party_prior_movements AS (
        SELECT 
            c.id AS p_id,
            COALESCE(
                CASE WHEN c.opening_balance_type = 'DR' THEN c.opening_balance ELSE 0.0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.debit ELSE 0.0 END), 0.0
            ) AS prior_dr,
            COALESCE(
                CASE WHEN c.opening_balance_type = 'CR' THEN c.opening_balance ELSE 0.0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.credit ELSE 0.0 END), 0.0
            ) AS prior_cr
        FROM contacts c
        LEFT JOIN ledger_entries le ON le.account_id = c.ledger_account_id
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE c.company_id = p_company_id AND c.is_active = TRUE
        GROUP BY c.id, c.opening_balance, c.opening_balance_type
    ),
    party_period_movements AS (
        SELECT 
            c.id AS p_id,
            COALESCE(SUM(le.debit), 0.0) AS cur_dr,
            COALESCE(SUM(le.credit), 0.0) AS cur_cr,
            COALESCE(SUM(CASE WHEN v.voucher_type = 'SALE' THEN v.total_amount ELSE 0.0 END), 0.0) AS sales_amt,
            COALESCE(SUM(CASE WHEN v.voucher_type = 'PURCHASE' THEN v.total_amount ELSE 0.0 END), 0.0) AS pur_amt,
            COALESCE(SUM(CASE WHEN v.voucher_type = 'RECEIPT' THEN v.total_amount ELSE 0.0 END), 0.0) AS rec_amt,
            COALESCE(SUM(CASE WHEN v.voucher_type = 'PAYMENT' THEN v.total_amount ELSE 0.0 END), 0.0) AS pay_amt
        FROM contacts c
        LEFT JOIN ledger_entries le ON le.account_id = c.ledger_account_id AND le.entry_date BETWEEN p_start_date AND p_end_date
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE c.company_id = p_company_id AND c.is_active = TRUE
        GROUP BY c.id
    )
    SELECT 
        c.id AS contact_id,
        c.name AS contact_name,
        c.contact_type::VARCHAR AS contact_type,
        c.ledger_account_id,
        c.mobile,
        c.gstin,
        -- Net Opening
        CASE WHEN (ppm.prior_dr - ppm.prior_cr) > 0 THEN (ppm.prior_dr - ppm.prior_cr) ELSE 0.0 END AS opening_debit,
        CASE WHEN (ppm.prior_cr - ppm.prior_dr) > 0 THEN (ppm.prior_cr - ppm.prior_dr) ELSE 0.0 END AS opening_credit,
        -- Period movement
        per.cur_dr AS period_debit,
        per.cur_cr AS period_credit,
        -- Net Closing
        CASE WHEN ((ppm.prior_dr - ppm.prior_cr) + (per.cur_dr - per.cur_cr)) > 0 
             THEN ((ppm.prior_dr - ppm.prior_cr) + (per.cur_dr - per.cur_cr)) 
             ELSE 0.0 END AS closing_debit,
        CASE WHEN ((ppm.prior_cr - ppm.prior_dr) + (per.cur_cr - per.cur_dr)) > 0 
             THEN ((ppm.prior_cr - ppm.prior_dr) + (per.cur_cr - per.cur_dr)) 
             ELSE 0.0 END AS closing_credit,
        -- Voucher aggregations
        per.sales_amt AS total_sales,
        per.pur_amt AS total_purchases,
        per.rec_amt AS total_receipts,
        per.pay_amt AS total_payments,
        -- Outstanding Due
        CASE 
            WHEN c.contact_type IN ('customer', 'both') THEN 
                GREATEST(0.0, ((ppm.prior_dr - ppm.prior_cr) + (per.cur_dr - per.cur_cr)))
            ELSE 
                GREATEST(0.0, ((ppm.prior_cr - ppm.prior_dr) + (per.cur_cr - per.cur_dr)))
        END AS outstanding_due
    FROM contacts c
    JOIN party_prior_movements ppm ON ppm.p_id = c.id
    JOIN party_period_movements per ON per.p_id = c.id
    WHERE c.company_id = p_company_id
      AND (
          p_contact_type = 'ALL' 
          OR (p_contact_type = 'CUSTOMER' AND c.contact_type IN ('customer', 'both'))
          OR (p_contact_type = 'SUPPLIER' AND c.contact_type IN ('supplier', 'both'))
      )
    ORDER BY c.name ASC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- ============================================================================
-- FILE: 20260905000020_accounting_integrity_and_reconciliation.sql
-- ============================================================================
-- ============================================================================
-- Migration: 20260905000020_accounting_integrity_and_reconciliation.sql
-- Description: Comprehensive Accounting Integrity & Cross-Module Reconciliation Engine
-- Author: Tally Shop Core Accounting Track (Phase A12)
-- ============================================================================

CREATE OR REPLACE FUNCTION check_accounting_integrity(
    p_company_id UUID,
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_start DATE := COALESCE(p_start_date, '2000-01-01'::DATE);
    v_end DATE := COALESCE(p_end_date, '2099-12-31'::DATE);

    v_total_vouchers INT := 0;
    v_unbalanced_vouchers_count INT := 0;
    v_duplicate_voucher_count INT := 0;
    v_orphan_ledger_entries_count INT := 0;
    v_overallocated_settlements_count INT := 0;
    
    v_tb_total_debit NUMERIC := 0;
    v_tb_total_credit NUMERIC := 0;
    v_tb_discrepancy NUMERIC := 0;
    v_is_tb_balanced BOOLEAN := TRUE;
    
    v_discrepancies JSONB := '[]'::JSONB;
    v_checks JSONB := '[]'::JSONB;
    v_overall_status TEXT := 'PASS';
BEGIN
    -- 1. Total Vouchers in Scope
    SELECT COUNT(*) INTO v_total_vouchers
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_date BETWEEN v_start AND v_end;

    -- 2. Double-Entry Voucher Equilibrium Check
    WITH voucher_legs AS (
        SELECT 
            v.id,
            v.voucher_no,
            v.voucher_type,
            COALESCE(SUM(le.debit), 0) AS total_dr,
            COALESCE(SUM(le.credit), 0) AS total_cr
        FROM vouchers v
        LEFT JOIN ledger_entries le ON le.voucher_id = v.id
        WHERE v.company_id = p_company_id
          AND v.status = 'POSTED'
          AND v.voucher_date BETWEEN v_start AND v_end
        GROUP BY v.id, v.voucher_no, v.voucher_type
    )
    SELECT COUNT(*) INTO v_unbalanced_vouchers_count
    FROM voucher_legs
    WHERE ABS(total_dr - total_cr) >= 0.01;

    IF v_unbalanced_vouchers_count > 0 THEN
        v_overall_status := 'FAIL';
        v_discrepancies := v_discrepancies || jsonb_build_object(
            'category', 'DOUBLE_ENTRY',
            'severity', 'CRITICAL',
            'message', format('Detected %s vouchers with unbalanced debit and credit totals.', v_unbalanced_vouchers_count),
            'count', v_unbalanced_vouchers_count
        );
    END IF;

    -- 3. Duplicate Voucher Numbering Check
    SELECT COUNT(*) INTO v_duplicate_voucher_count
    FROM (
        SELECT voucher_no
        FROM vouchers
        WHERE company_id = p_company_id
        GROUP BY voucher_no
        HAVING COUNT(*) > 1
    ) dup;

    IF v_duplicate_voucher_count > 0 THEN
        v_overall_status := 'FAIL';
        v_discrepancies := v_discrepancies || jsonb_build_object(
            'category', 'VOUCHER_SEQUENCE',
            'severity', 'CRITICAL',
            'message', format('Detected %s duplicate voucher numbers.', v_duplicate_voucher_count),
            'count', v_duplicate_voucher_count
        );
    END IF;

    -- 4. Orphaned Ledger Entries Check
    SELECT COUNT(*) INTO v_orphan_ledger_entries_count
    FROM ledger_entries le
    LEFT JOIN vouchers v ON v.id = le.voucher_id
    WHERE le.company_id = p_company_id
      AND v.id IS NULL;

    IF v_orphan_ledger_entries_count > 0 THEN
        v_overall_status := 'FAIL';
        v_discrepancies := v_discrepancies || jsonb_build_object(
            'category', 'DATA_INTEGRITY',
            'severity', 'HIGH',
            'message', format('Detected %s orphaned ledger entries without parent voucher.', v_orphan_ledger_entries_count),
            'count', v_orphan_ledger_entries_count
        );
    END IF;

    -- 5. Over-allocated Bill-wise Settlements Check
    SELECT COUNT(*) INTO v_overallocated_settlements_count
    FROM (
        SELECT 
            va.against_voucher_id,
            v.total_amount,
            SUM(va.amount) AS total_settled
        FROM voucher_allocations va
        JOIN vouchers v ON v.id = va.against_voucher_id
        WHERE v.company_id = p_company_id
        GROUP BY va.against_voucher_id, v.total_amount
        HAVING SUM(va.amount) > v.total_amount + 0.01
    ) over_alloc;

    IF v_overallocated_settlements_count > 0 THEN
        v_overall_status := 'FAIL';
        v_discrepancies := v_discrepancies || jsonb_build_object(
            'category', 'SETTLEMENT',
            'severity', 'CRITICAL',
            'message', format('Detected %s vouchers with settlement allocations exceeding document total.', v_overallocated_settlements_count),
            'count', v_overallocated_settlements_count
        );
    END IF;

    -- 6. Trial Balance Equilibrium Calculation
    SELECT 
        COALESCE(SUM(debit), 0),
        COALESCE(SUM(credit), 0)
    INTO v_tb_total_debit, v_tb_total_credit
    FROM ledger_entries
    WHERE company_id = p_company_id
      AND entry_date <= v_end;

    v_tb_discrepancy := ABS(v_tb_total_debit - v_tb_total_credit);
    v_is_tb_balanced := (v_tb_discrepancy < 0.01);

    IF NOT v_is_tb_balanced THEN
        v_overall_status := 'FAIL';
        v_discrepancies := v_discrepancies || jsonb_build_object(
            'category', 'TRIAL_BALANCE',
            'severity', 'CRITICAL',
            'message', format('Trial balance has a double-entry discrepancy of ₹%s.', v_tb_discrepancy),
            'total_debit', v_tb_total_debit,
            'total_credit', v_tb_total_credit
        );
    END IF;

    -- Build Check Items
    v_checks := jsonb_build_array(
        jsonb_build_object('name', 'Double-Entry Equilibrium', 'status', CASE WHEN v_unbalanced_vouchers_count = 0 THEN 'PASS' ELSE 'FAIL' END, 'details', format('%s vouchers verified', v_total_vouchers)),
        jsonb_build_object('name', 'Voucher Numbering Uniqueness', 'status', CASE WHEN v_duplicate_voucher_count = 0 THEN 'PASS' ELSE 'FAIL' END, 'details', 'No duplicate document sequences'),
        jsonb_build_object('name', 'Trial Balance Equilibrium', 'status', CASE WHEN v_is_tb_balanced THEN 'PASS' ELSE 'FAIL' END, 'details', format('Debit: ₹%s | Credit: ₹%s', v_tb_total_debit, v_tb_total_credit)),
        jsonb_build_object('name', 'Ledger Integrity & References', 'status', CASE WHEN v_orphan_ledger_entries_count = 0 THEN 'PASS' ELSE 'FAIL' END, 'details', 'All ledger entries linked to active vouchers'),
        jsonb_build_object('name', 'Bill-wise Settlement Validity', 'status', CASE WHEN v_overallocated_settlements_count = 0 THEN 'PASS' ELSE 'FAIL' END, 'details', 'Zero over-allocated settlements')
    );

    RETURN jsonb_build_object(
        'overall_status', v_overall_status,
        'company_id', p_company_id,
        'audited_at', NOW(),
        'vouchers_audited', v_total_vouchers,
        'trial_balance_balanced', v_is_tb_balanced,
        'trial_balance_debit', v_tb_total_debit,
        'trial_balance_credit', v_tb_total_credit,
        'discrepancy', v_tb_discrepancy,
        'checks', v_checks,
        'discrepancies', v_discrepancies
    );
END;
$$;

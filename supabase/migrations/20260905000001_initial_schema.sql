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

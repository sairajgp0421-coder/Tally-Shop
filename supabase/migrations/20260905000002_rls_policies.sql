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

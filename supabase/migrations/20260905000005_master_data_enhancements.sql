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

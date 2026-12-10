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

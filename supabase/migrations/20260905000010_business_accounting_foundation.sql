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

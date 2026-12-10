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

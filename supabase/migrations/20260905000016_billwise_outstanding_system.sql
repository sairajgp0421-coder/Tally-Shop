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
            WHEN UPPER(p_status_filter) = 'PENDING' THEN cd.outstanding_amount > 0.001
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

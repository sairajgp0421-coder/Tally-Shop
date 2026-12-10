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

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

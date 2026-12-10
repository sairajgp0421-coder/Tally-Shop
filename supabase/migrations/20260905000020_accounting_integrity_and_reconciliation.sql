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

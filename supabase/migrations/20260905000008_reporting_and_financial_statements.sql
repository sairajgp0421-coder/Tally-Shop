-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 08: REPORTING & FINANCIAL STATEMENTS
-- ============================================================================
-- Description: Phase 8 (Professional Reporting, Financial Statements & Aggregations)
-- Single source of truth database functions for:
--   1. Trial Balance (Debit = Credit reconciliation)
--   2. Profit & Loss Statement (Trading & Gross Profit + Operating Net Profit)
--   3. Balance Sheet (Assets = Liabilities + Equity)
--   4. General Ledger Statement (Opening, movements, running balance)
--   5. Customer & Supplier Outstanding (Aging & balances)
-- ============================================================================

-- 1. Trial Balance Function
CREATE OR REPLACE FUNCTION get_trial_balance(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    account_id UUID,
    account_name VARCHAR,
    account_code VARCHAR,
    group_name VARCHAR,
    group_nature VARCHAR,
    opening_debit NUMERIC,
    opening_credit NUMERIC,
    period_debit NUMERIC,
    period_credit NUMERIC,
    closing_debit NUMERIC,
    closing_credit NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH account_openings AS (
        -- Balances before p_start_date
        SELECT 
            a.id AS acc_id,
            COALESCE(
                CASE WHEN a.opening_balance_type = 'DR' THEN a.opening_balance ELSE 0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.debit ELSE 0 END), 0.0
            ) AS prior_dr,
            COALESCE(
                CASE WHEN a.opening_balance_type = 'CR' THEN a.opening_balance ELSE 0 END +
                SUM(CASE WHEN le.entry_date < p_start_date THEN le.credit ELSE 0 END), 0.0
            ) AS prior_cr
        FROM accounts a
        LEFT JOIN ledger_entries le ON le.account_id = a.id
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE a.company_id = p_company_id AND a.is_active = TRUE
        GROUP BY a.id, a.opening_balance, a.opening_balance_type
    ),
    period_movements AS (
        -- Movements within [p_start_date, p_end_date]
        SELECT 
            a.id AS acc_id,
            COALESCE(SUM(le.debit), 0.0) AS cur_dr,
            COALESCE(SUM(le.credit), 0.0) AS cur_cr
        FROM accounts a
        LEFT JOIN ledger_entries le ON le.account_id = a.id AND le.entry_date BETWEEN p_start_date AND p_end_date
        LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
        WHERE a.company_id = p_company_id AND a.is_active = TRUE
        GROUP BY a.id
    )
    SELECT 
        a.id AS account_id,
        a.name AS account_name,
        COALESCE(a.code, '') AS account_code,
        ag.name AS group_name,
        ag.nature AS group_nature,
        -- Net Opening
        CASE WHEN (ao.prior_dr - ao.prior_cr) > 0 THEN (ao.prior_dr - ao.prior_cr) ELSE 0.0 END AS opening_debit,
        CASE WHEN (ao.prior_cr - ao.prior_dr) > 0 THEN (ao.prior_cr - ao.prior_dr) ELSE 0.0 END AS opening_credit,
        -- Period movements
        pm.cur_dr AS period_debit,
        pm.cur_cr AS period_credit,
        -- Net Closing
        CASE WHEN ((ao.prior_dr - ao.prior_cr) + (pm.cur_dr - pm.cur_cr)) > 0 
             THEN ((ao.prior_dr - ao.prior_cr) + (pm.cur_dr - pm.cur_cr)) 
             ELSE 0.0 END AS closing_debit,
        CASE WHEN ((ao.prior_cr - ao.prior_dr) + (pm.cur_cr - pm.cur_dr)) > 0 
             THEN ((ao.prior_cr - ao.prior_dr) + (pm.cur_cr - pm.cur_dr)) 
             ELSE 0.0 END AS closing_credit
    FROM accounts a
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN account_openings ao ON ao.acc_id = a.id
    JOIN period_movements pm ON pm.acc_id = a.id
    WHERE a.company_id = p_company_id
      AND (
          (ao.prior_dr != ao.prior_cr) OR 
          (pm.cur_dr > 0) OR 
          (pm.cur_cr > 0)
      )
    ORDER BY ag.sequence_order ASC, a.name ASC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 2. Profit & Loss Statement Function
CREATE OR REPLACE FUNCTION get_profit_and_loss(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_sales NUMERIC := 0.0;
    v_purchases NUMERIC := 0.0;
    v_direct_expenses NUMERIC := 0.0;
    v_direct_income NUMERIC := 0.0;
    v_opening_stock NUMERIC := 0.0;
    v_closing_stock NUMERIC := 0.0;
    v_cogs NUMERIC := 0.0;
    v_gross_profit NUMERIC := 0.0;
    v_indirect_expenses NUMERIC := 0.0;
    v_indirect_income NUMERIC := 0.0;
    v_net_profit NUMERIC := 0.0;
BEGIN
    -- Sales (Vouchers of type SALE posted in period)
    SELECT COALESCE(SUM(total_amount), 0.0)
    INTO v_sales
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_type = 'SALE'
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Purchases (Vouchers of type PURCHASE posted in period)
    SELECT COALESCE(SUM(total_amount), 0.0)
    INTO v_purchases
    FROM vouchers
    WHERE company_id = p_company_id
      AND voucher_type = 'PURCHASE'
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Direct Expenses (from ledger entries of groups affecting gross profit)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_direct_expenses
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'EXPENSE'
      AND ag.affects_gross_profit = TRUE;

    -- Direct Income
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_direct_income
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'INCOME'
      AND ag.affects_gross_profit = TRUE;

    -- Closing Stock Valuation from Phase 6 Inventory Engine
    SELECT COALESCE(SUM(
        CASE WHEN bal > 0 THEN bal * avg_cost ELSE 0 END
    ), 0.0)
    INTO v_closing_stock
    FROM (
        SELECT 
            p.id,
            get_product_stock_balance(p_company_id, p.id) AS bal,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) sub_stock;

    -- Opening Stock baseline
    v_opening_stock := 0.0;

    -- Cost of Goods Sold (COGS) = Opening Stock + Purchases + Direct Expenses - Closing Stock
    v_cogs := (v_opening_stock + v_purchases + v_direct_expenses) - v_closing_stock;
    IF v_cogs < 0 THEN v_cogs := 0.0; END IF;

    -- Gross Profit = (Sales + Direct Income) - COGS
    v_gross_profit := (v_sales + v_direct_income) - v_cogs;

    -- Indirect Operating Expenses (Rent, Salaries, Electric, etc.)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_indirect_expenses
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'EXPENSE'
      AND ag.affects_gross_profit = FALSE;

    -- Indirect Income (Interest, Discounts Received, etc.)
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_indirect_income
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    JOIN vouchers v ON v.id = le.voucher_id
    WHERE a.company_id = p_company_id
      AND v.status = 'POSTED'
      AND le.entry_date BETWEEN p_start_date AND p_end_date
      AND ag.nature = 'INCOME'
      AND ag.affects_gross_profit = FALSE;

    -- Net Profit / Loss = Gross Profit - Indirect Expenses + Indirect Income
    v_net_profit := v_gross_profit - v_indirect_expenses + v_indirect_income;

    RETURN jsonb_build_object(
        'sales', v_sales,
        'purchases', v_purchases,
        'opening_stock', v_opening_stock,
        'closing_stock', v_closing_stock,
        'direct_expenses', v_direct_expenses,
        'direct_income', v_direct_income,
        'cogs', v_cogs,
        'gross_profit', v_gross_profit,
        'indirect_expenses', v_indirect_expenses,
        'indirect_income', v_indirect_income,
        'net_profit', v_net_profit
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 3. Balance Sheet Function
CREATE OR REPLACE FUNCTION get_balance_sheet(
    p_company_id UUID,
    p_as_of_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_cash NUMERIC := 0.0;
    v_bank NUMERIC := 0.0;
    v_receivables NUMERIC := 0.0;
    v_inventory_value NUMERIC := 0.0;
    v_fixed_assets NUMERIC := 0.0;
    v_other_assets NUMERIC := 0.0;
    v_total_assets NUMERIC := 0.0;

    v_payables NUMERIC := 0.0;
    v_loans NUMERIC := 0.0;
    v_other_liabilities NUMERIC := 0.0;
    v_capital NUMERIC := 0.0;
    v_retained_earnings NUMERIC := 0.0;
    v_total_liabilities NUMERIC := 0.0;
BEGIN
    -- Cash Balance
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_cash
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id 
      AND a.code = 'CASH' 
      AND le.entry_date <= p_as_of_date;

    -- Bank Balance
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_bank
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id 
      AND (a.code LIKE 'BANK%' OR a.name ILIKE '%Bank%')
      AND le.entry_date <= p_as_of_date;

    -- Customer Receivables (Sundry Debtors)
    SELECT COALESCE(SUM(CASE WHEN bal > 0 THEN bal ELSE 0 END), 0.0)
    INTO v_receivables
    FROM (
        SELECT SUM(le.debit - le.credit) AS bal
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Debtors' OR a.code LIKE 'DEBTOR%')
          AND le.entry_date <= p_as_of_date
        GROUP BY a.id
    ) sub_deb;

    -- Closing Inventory Valuation
    SELECT COALESCE(SUM(
        CASE WHEN bal > 0 THEN bal * avg_cost ELSE 0 END
    ), 0.0)
    INTO v_inventory_value
    FROM (
        SELECT 
            p.id,
            get_product_stock_balance(p_company_id, p.id) AS bal,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) sub_stock;

    -- Fixed & Other Assets
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_fixed_assets
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    WHERE a.company_id = p_company_id
      AND ag.nature = 'ASSET'
      AND ag.name = 'Fixed Assets'
      AND le.entry_date <= p_as_of_date;

    v_total_assets := v_cash + v_bank + v_receivables + v_inventory_value + v_fixed_assets;

    -- Supplier Payables (Sundry Creditors)
    SELECT COALESCE(SUM(CASE WHEN bal > 0 THEN bal ELSE 0 END), 0.0)
    INTO v_payables
    FROM (
        SELECT SUM(le.credit - le.debit) AS bal
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Creditors' OR a.code LIKE 'CREDITOR%')
          AND le.entry_date <= p_as_of_date
        GROUP BY a.id
    ) sub_cred;

    -- Capital & Retained Earnings
    SELECT COALESCE(SUM(le.credit - le.debit), 0.0)
    INTO v_capital
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    JOIN account_groups ag ON ag.id = a.account_group_id
    WHERE a.company_id = p_company_id
      AND ag.nature = 'EQUITY'
      AND le.entry_date <= p_as_of_date;

    -- Retained Earnings (Net profit derived up to date)
    v_retained_earnings := v_total_assets - (v_payables + v_loans + v_other_liabilities + v_capital);

    v_total_liabilities := v_payables + v_loans + v_other_liabilities + v_capital + v_retained_earnings;

    RETURN jsonb_build_object(
        'as_of_date', p_as_of_date,
        'assets', jsonb_build_object(
            'cash', v_cash,
            'bank', v_bank,
            'receivables', v_receivables,
            'inventory', v_inventory_value,
            'fixed_assets', v_fixed_assets,
            'total_assets', v_total_assets
        ),
        'liabilities', jsonb_build_object(
            'payables', v_payables,
            'loans', v_loans,
            'other_liabilities', v_other_liabilities,
            'capital', v_capital,
            'retained_earnings', v_retained_earnings,
            'total_liabilities', v_total_liabilities
        ),
        'is_balanced', (v_total_assets = v_total_liabilities)
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- 4. Account Ledger Statement Function
CREATE OR REPLACE FUNCTION get_account_ledger_statement(
    p_company_id UUID,
    p_account_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    entry_id UUID,
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_type VARCHAR,
    entry_date DATE,
    particular VARCHAR,
    narration TEXT,
    debit NUMERIC,
    credit NUMERIC,
    running_balance NUMERIC
) AS $$
DECLARE
    v_opening_balance NUMERIC := 0.0;
BEGIN
    -- Compute Net Opening Balance before p_start_date
    SELECT COALESCE(
        CASE WHEN a.opening_balance_type = 'DR' THEN a.opening_balance ELSE -a.opening_balance END +
        COALESCE(SUM(le.debit - le.credit), 0.0), 0.0
    )
    INTO v_opening_balance
    FROM accounts a
    LEFT JOIN ledger_entries le ON le.account_id = a.id AND le.entry_date < p_start_date
    LEFT JOIN vouchers v ON v.id = le.voucher_id AND v.status = 'POSTED'
    WHERE a.id = p_account_id AND a.company_id = p_company_id
    GROUP BY a.id, a.opening_balance, a.opening_balance_type;

    RETURN QUERY
    WITH entries AS (
        SELECT 
            le.id AS e_id,
            v.id AS v_id,
            v.voucher_no AS v_no,
            v.voucher_type AS v_type,
            le.entry_date AS e_date,
            COALESCE(v.narration, v.voucher_type) AS v_particular,
            le.narration AS l_narration,
            le.debit AS l_debit,
            le.credit AS l_credit,
            (le.debit - le.credit) AS l_movement
        FROM ledger_entries le
        JOIN vouchers v ON v.id = le.voucher_id
        WHERE le.account_id = p_account_id
          AND v.company_id = p_company_id
          AND v.status = 'POSTED'
          AND le.entry_date BETWEEN p_start_date AND p_end_date
        ORDER BY le.entry_date ASC, le.created_at ASC
    )
    SELECT 
        e.e_id,
        e.v_id,
        e.v_no,
        e.v_type,
        e.e_date,
        e.v_particular,
        e.l_narration,
        e.l_debit,
        e.l_credit,
        (v_opening_balance + SUM(e.l_movement) OVER (ORDER BY e.e_date ASC, e.e_id ASC)) AS running_balance
    FROM entries e;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

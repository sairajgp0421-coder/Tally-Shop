-- ============================================================================
-- Migration: 20260905000007_inventory_and_analytics_engine.sql
-- Description: Phase 6 (Inventory Engine) & Phase 7 (Dashboard & Business Analytics)
-- ============================================================================

-- 1. Companies Table: Configurable Negative Stock Policy
ALTER TABLE companies 
ADD COLUMN IF NOT EXISTS allow_negative_stock BOOLEAN NOT NULL DEFAULT FALSE;

-- 2. Inventory Movements Table Enhancements
ALTER TABLE inventory_movements
ADD COLUMN IF NOT EXISTS voucher_line_id UUID REFERENCES voucher_items(id) ON DELETE SET NULL,
ADD COLUMN IF NOT EXISTS unit VARCHAR(50),
ADD COLUMN IF NOT EXISTS reference VARCHAR(100),
ADD COLUMN IF NOT EXISTS narration TEXT,
ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL;

-- Update movement_type check constraint for Phase 6 canonical movement types
ALTER TABLE inventory_movements DROP CONSTRAINT IF EXISTS inventory_movements_movement_type_check;

ALTER TABLE inventory_movements ADD CONSTRAINT inventory_movements_movement_type_check CHECK (
    movement_type IN (
        'OPENING',
        'PURCHASE_IN',
        'SALE_OUT',
        'SALES_RETURN_IN',
        'PURCHASE_RETURN_OUT',
        'ADJUSTMENT_IN',
        'ADJUSTMENT_OUT',
        -- Backward-compatible aliases:
        'PURCHASE',
        'SALE',
        'PURCHASE_RETURN',
        'SALES_RETURN',
        'ADJUSTMENT'
    )
);

-- 3. High-Performance Indexes for Inventory & Analytics
CREATE INDEX IF NOT EXISTS idx_inventory_movements_comp_prod 
ON inventory_movements (company_id, product_id);

CREATE INDEX IF NOT EXISTS idx_inventory_movements_date_type 
ON inventory_movements (company_id, movement_date, movement_type);

CREATE INDEX IF NOT EXISTS idx_inventory_movements_voucher_fk 
ON inventory_movements (voucher_id);

CREATE INDEX IF NOT EXISTS idx_vouchers_comp_date_type 
ON vouchers (company_id, voucher_date, voucher_type);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_acc_date 
ON ledger_entries (account_id, entry_date);

-- ============================================================================
-- 4. Phase 6 Core Database Functions: Stock Balance & Valuation
-- ============================================================================

-- 4.1 Stock Balance Calculation (Opening + In - Out)
CREATE OR REPLACE FUNCTION get_product_stock_balance(
    p_company_id UUID,
    p_product_id UUID,
    p_as_of_date DATE DEFAULT NULL
)
RETURNS NUMERIC AS $$
DECLARE
    v_balance NUMERIC;
BEGIN
    SELECT COALESCE(SUM(
        CASE 
            WHEN movement_type IN ('OPENING', 'PURCHASE_IN', 'SALES_RETURN_IN', 'ADJUSTMENT_IN', 'PURCHASE', 'SALES_RETURN') 
                 OR (movement_type = 'ADJUSTMENT' AND quantity > 0) THEN ABS(quantity)
            WHEN movement_type IN ('SALE_OUT', 'PURCHASE_RETURN_OUT', 'ADJUSTMENT_OUT', 'SALE', 'PURCHASE_RETURN') 
                 OR (movement_type = 'ADJUSTMENT' AND quantity < 0) THEN -ABS(quantity)
            ELSE quantity
        END
    ), 0.000)
    INTO v_balance
    FROM inventory_movements
    WHERE company_id = p_company_id
      AND product_id = p_product_id
      AND (p_as_of_date IS NULL OR movement_date <= p_as_of_date);

    RETURN v_balance;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 4.2 Weighted Average Cost Calculation (Total Cost of Inflows / Total Inflow Qty)
CREATE OR REPLACE FUNCTION get_product_weighted_average_cost(
    p_company_id UUID,
    p_product_id UUID
)
RETURNS NUMERIC AS $$
DECLARE
    v_total_cost NUMERIC;
    v_total_qty NUMERIC;
    v_fallback_cost NUMERIC;
BEGIN
    -- Sum all inward movements: OPENING, PURCHASE_IN, PURCHASE, ADJUSTMENT_IN
    SELECT 
        COALESCE(SUM(total_value), 0.0),
        COALESCE(SUM(ABS(quantity)), 0.0)
    INTO v_total_cost, v_total_qty
    FROM inventory_movements
    WHERE company_id = p_company_id
      AND product_id = p_product_id
      AND movement_type IN ('OPENING', 'PURCHASE_IN', 'PURCHASE', 'ADJUSTMENT_IN', 'SALES_RETURN_IN', 'SALES_RETURN');

    IF v_total_qty > 0 THEN
        RETURN ROUND(v_total_cost / v_total_qty, 4);
    END IF;

    -- Fallback to master purchase price
    SELECT purchase_price INTO v_fallback_cost
    FROM products
    WHERE id = p_product_id AND company_id = p_company_id;

    RETURN COALESCE(v_fallback_cost, 0.00);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 4.3 Atomic Stock Adjustment Posting
CREATE OR REPLACE FUNCTION post_stock_adjustment(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_product_id UUID,
    p_physical_qty NUMERIC,
    p_reason VARCHAR,
    p_narration TEXT,
    p_date DATE,
    p_user_id UUID DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    v_system_qty NUMERIC;
    v_difference NUMERIC;
    v_avg_cost NUMERIC;
    v_adj_value NUMERIC;
    v_voucher_id UUID;
    v_voucher_no VARCHAR(50);
    v_movement_type VARCHAR(30);
    v_stock_in_hand_acc UUID;
    v_stock_adj_acc UUID;
BEGIN
    -- 1. Calculate current system quantity
    v_system_qty := get_product_stock_balance(p_company_id, p_product_id);
    v_difference := p_physical_qty - v_system_qty;

    IF v_difference = 0 THEN
        RAISE EXCEPTION 'Physical quantity matches system quantity. No adjustment needed.';
    END IF;

    -- 2. Determine valuation and accounts
    v_avg_cost := get_product_weighted_average_cost(p_company_id, p_product_id);
    v_adj_value := ROUND(ABS(v_difference) * v_avg_cost, 2);

    -- Find or default Stock-in-Hand and Stock Adjustment ledger accounts
    SELECT id INTO v_stock_in_hand_acc FROM accounts WHERE company_id = p_company_id AND code = 'STOCK_IN_HAND' LIMIT 1;
    SELECT id INTO v_stock_adj_acc FROM accounts WHERE company_id = p_company_id AND code = 'STOCK_ADJ' LIMIT 1;

    -- 3. Generate Voucher Number
    v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'STOCK_ADJUSTMENT');

    -- 4. Create Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'STOCK_ADJUSTMENT',
        p_date,
        COALESCE(p_narration, 'Stock Adjustment: ' || p_reason),
        v_adj_value,
        'POSTED',
        p_user_id
    ) RETURNING id INTO v_voucher_id;

    -- 5. Create Double-Entry Ledger Entries (if accounts configured)
    IF v_stock_in_hand_acc IS NOT NULL AND v_stock_adj_acc IS NOT NULL AND v_adj_value > 0 THEN
        IF v_difference > 0 THEN
            -- Stock In: Dr Stock-in-Hand, Cr Stock Adjustment Account
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_in_hand_acc, p_date, v_adj_value, 0.00, 'Physical stock excess');
            
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_adj_acc, p_date, 0.00, v_adj_value, 'Stock adjustment surplus');
        ELSE
            -- Stock Out: Dr Stock Adjustment Account, Cr Stock-in-Hand
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_adj_acc, p_date, v_adj_value, 0.00, 'Stock adjustment shortage/spoilage');
            
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (v_voucher_id, v_stock_in_hand_acc, p_date, 0.00, v_adj_value, 'Physical stock deficit');
        END IF;
    END IF;

    -- 6. Record Inventory Movement
    v_movement_type := CASE WHEN v_difference > 0 THEN 'ADJUSTMENT_IN' ELSE 'ADJUSTMENT_OUT' END;

    INSERT INTO inventory_movements (
        company_id,
        product_id,
        voucher_id,
        movement_type,
        quantity,
        unit_rate,
        total_value,
        movement_date,
        reference,
        narration,
        created_by
    ) VALUES (
        p_company_id,
        p_product_id,
        v_voucher_id,
        v_movement_type,
        v_difference, -- Positive for in, negative for out
        v_avg_cost,
        v_adj_value,
        p_date,
        v_voucher_no,
        p_reason,
        p_user_id
    );

    RETURN v_voucher_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 5. Phase 7 Database Functions: Dashboard & Business Analytics Aggregations
-- ============================================================================

-- 5.1 Financial Summary KPI Aggregation
CREATE OR REPLACE FUNCTION get_dashboard_financial_summary(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_sales NUMERIC := 0.0;
    v_purchases NUMERIC := 0.0;
    v_receipts NUMERIC := 0.0;
    v_payments NUMERIC := 0.0;
    v_expenses NUMERIC := 0.0;
    v_receivables NUMERIC := 0.0;
    v_payables NUMERIC := 0.0;
    v_cash_balance NUMERIC := 0.0;
    v_bank_balance NUMERIC := 0.0;
    v_stock_value NUMERIC := 0.0;
    v_low_stock_count INT := 0;
    v_out_of_stock_count INT := 0;
BEGIN
    -- Vouchers in period
    SELECT 
        COALESCE(SUM(CASE WHEN voucher_type = 'SALE' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'PURCHASE' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'RECEIPT' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'PAYMENT' THEN total_amount ELSE 0 END), 0.0),
        COALESCE(SUM(CASE WHEN voucher_type = 'EXPENSE' THEN total_amount ELSE 0 END), 0.0)
    INTO v_sales, v_purchases, v_receipts, v_payments, v_expenses
    FROM vouchers
    WHERE company_id = p_company_id
      AND status = 'POSTED'
      AND voucher_date BETWEEN p_start_date AND p_end_date;

    -- Cash and Bank Liquid Balances (from ledger)
    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_cash_balance
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id AND a.code = 'CASH';

    SELECT COALESCE(SUM(le.debit - le.credit), 0.0)
    INTO v_bank_balance
    FROM ledger_entries le
    JOIN accounts a ON a.id = le.account_id
    WHERE a.company_id = p_company_id AND (a.code LIKE 'BANK%' OR a.name ILIKE '%Bank%');

    -- Customer Receivables (Sundry Debtors)
    SELECT COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0.0)
    INTO v_receivables
    FROM (
        SELECT SUM(le.debit - le.credit) AS balance
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Debtors' OR a.code LIKE 'DEBTOR%')
        GROUP BY a.id
    ) sub_deb;

    -- Supplier Payables (Sundry Creditors)
    SELECT COALESCE(SUM(CASE WHEN balance > 0 THEN balance ELSE 0 END), 0.0)
    INTO v_payables
    FROM (
        SELECT SUM(le.credit - le.debit) AS balance
        FROM ledger_entries le
        JOIN accounts a ON a.id = le.account_id
        JOIN account_groups ag ON ag.id = a.account_group_id
        WHERE a.company_id = p_company_id
          AND (ag.name = 'Sundry Creditors' OR a.code LIKE 'CREDITOR%')
        GROUP BY a.id
    ) sub_cred;

    -- Inventory Status & Total Stock Valuation
    SELECT 
        COALESCE(SUM(CASE WHEN p_stock.balance > 0 THEN p_stock.balance * p_stock.avg_cost ELSE 0 END), 0.0),
        COUNT(CASE WHEN p_stock.balance > 0 AND p_stock.balance < p_stock.min_stock THEN 1 END),
        COUNT(CASE WHEN p_stock.balance <= 0 THEN 1 END)
    INTO v_stock_value, v_low_stock_count, v_out_of_stock_count
    FROM (
        SELECT 
            p.id,
            p.minimum_stock AS min_stock,
            get_product_stock_balance(p_company_id, p.id) AS balance,
            get_product_weighted_average_cost(p_company_id, p.id) AS avg_cost
        FROM products p
        WHERE p.company_id = p_company_id AND p.is_active = TRUE
    ) p_stock;

    RETURN jsonb_build_object(
        'sales', v_sales,
        'purchases', v_purchases,
        'receipts', v_receipts,
        'payments', v_payments,
        'expenses', v_expenses,
        'receivables', v_receivables,
        'payables', v_payables,
        'cash_balance', v_cash_balance,
        'bank_balance', v_bank_balance,
        'total_liquid', (v_cash_balance + v_bank_balance),
        'stock_value', v_stock_value,
        'low_stock_count', v_low_stock_count,
        'out_of_stock_count', v_out_of_stock_count
    );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 5.2 Sales vs Purchase Trend Aggregation
CREATE OR REPLACE FUNCTION get_sales_vs_purchase_trend(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE (
    point_date DATE,
    sales_amount NUMERIC,
    purchase_amount NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.voucher_date AS point_date,
        COALESCE(SUM(CASE WHEN v.voucher_type = 'SALE' THEN v.total_amount ELSE 0 END), 0.0) AS sales_amount,
        COALESCE(SUM(CASE WHEN v.voucher_type = 'PURCHASE' THEN v.total_amount ELSE 0 END), 0.0) AS purchase_amount
    FROM vouchers v
    WHERE v.company_id = p_company_id
      AND v.status = 'POSTED'
      AND v.voucher_date BETWEEN p_start_date AND p_end_date
      AND v.voucher_type IN ('SALE', 'PURCHASE')
    GROUP BY v.voucher_date
    ORDER BY v.voucher_date ASC;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 5.3 Top Selling Products Aggregation
CREATE OR REPLACE FUNCTION get_top_selling_products(
    p_company_id UUID,
    p_start_date DATE,
    p_end_date DATE,
    p_limit INT DEFAULT 5
)
RETURNS TABLE (
    product_id UUID,
    product_name VARCHAR,
    sku VARCHAR,
    quantity_sold NUMERIC,
    sales_value NUMERIC,
    unit_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id AS product_id,
        p.name AS product_name,
        p.sku,
        COALESCE(SUM(vi.quantity), 0.0) AS quantity_sold,
        COALESCE(SUM(vi.total_amount), 0.0) AS sales_value,
        COALESCE(u.name, 'Units') AS unit_name
    FROM voucher_items vi
    JOIN vouchers v ON v.id = vi.voucher_id
    JOIN products p ON p.id = vi.product_id
    LEFT JOIN units u ON u.id = p.unit_id
    WHERE v.company_id = p_company_id
      AND v.status = 'POSTED'
      AND v.voucher_type = 'SALE'
      AND v.voucher_date BETWEEN p_start_date AND p_end_date
    GROUP BY p.id, p.name, p.sku, u.name
    ORDER BY sales_value DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 06: VOUCHER ENGINE ENHANCEMENTS
-- ============================================================================
-- Adds:
-- 1. voucher_items table for line-item details (invoices & bills)
-- 2. generate_next_voucher_no function for sequential numbering (SAL-000001, etc.)
-- 3. Enhanced post_voucher function with line items support
-- 4. Standard business chart of accounts additions (Bank, Expenses, Returns)

-- ============================================================================
-- 1. VOUCHER ITEMS TABLE (Invoice / Bill Lines)
-- ============================================================================
CREATE TABLE IF NOT EXISTS voucher_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    quantity NUMERIC(15, 3) NOT NULL CHECK (quantity > 0),
    unit_rate NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (unit_rate >= 0),
    discount_amount NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (discount_amount >= 0),
    tax_rate_id UUID REFERENCES tax_rates(id) ON DELETE RESTRICT,
    tax_amount NUMERIC(15, 2) NOT NULL DEFAULT 0.00 CHECK (tax_amount >= 0),
    total_amount NUMERIC(15, 2) NOT NULL CHECK (total_amount >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_voucher_items_voucher ON voucher_items (voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_items_product ON voucher_items (product_id);

-- Enable RLS on voucher_items
ALTER TABLE voucher_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Voucher items inherit tenant isolation from parent voucher"
    ON voucher_items FOR ALL
    USING (
        EXISTS (
            SELECT 1 FROM vouchers v
            JOIN profiles p ON p.company_id = v.company_id
            WHERE v.id = voucher_items.voucher_id
            AND p.id = auth.uid()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM vouchers v
            JOIN profiles p ON p.company_id = v.company_id
            WHERE v.id = voucher_items.voucher_id
            AND p.id = auth.uid()
        )
    );

-- ============================================================================
-- 2. SEQUENTIAL VOUCHER NUMBER GENERATOR FUNCTION
-- ============================================================================
-- Formats: SAL-000001, PUR-000001, REC-000001, PAY-000001, EXP-000001, etc.
CREATE OR REPLACE FUNCTION generate_next_voucher_no(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_type VARCHAR
)
RETURNS VARCHAR AS $$
DECLARE
    v_prefix VARCHAR(10);
    v_max_no VARCHAR;
    v_next_seq INT := 1;
    v_curr_seq INT;
BEGIN
    -- Determine prefix based on voucher type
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

    -- Query the highest existing voucher sequence for this company, FY, and voucher type
    SELECT voucher_no INTO v_max_no
    FROM vouchers
    WHERE company_id = p_company_id
      AND financial_year_id = p_financial_year_id
      AND voucher_type = p_voucher_type
      AND voucher_no LIKE (v_prefix || '-%')
    ORDER BY voucher_no DESC
    LIMIT 1;

    IF v_max_no IS NOT NULL THEN
        -- Extract numeric part after '-'
        BEGIN
            v_curr_seq := substring(v_max_no from '[0-9]+$')::INT;
            IF v_curr_seq IS NOT NULL THEN
                v_next_seq := v_curr_seq + 1;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            v_next_seq := 1;
        END;
    END IF;

    RETURN v_prefix || '-' || LPAD(v_next_seq::TEXT, 6, '0');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 3. ENHANCED ATOMIC VOUCHER POSTING FUNCTION WITH LINE ITEMS
-- ============================================================================
CREATE OR REPLACE FUNCTION post_voucher_v2(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_type VARCHAR,
    p_voucher_date DATE,
    p_reference_no VARCHAR,
    p_contact_id UUID,
    p_narration TEXT,
    p_total_amount NUMERIC,
    p_ledger_entries JSONB, -- Array of {account_id, debit, credit, narration}
    p_inventory_movements JSONB DEFAULT '[]'::JSONB, -- Array of {product_id, movement_type, quantity, unit_rate, total_value}
    p_voucher_items JSONB DEFAULT '[]'::JSONB -- Array of {product_id, quantity, unit_rate, discount_amount, tax_rate_id, tax_amount, total_amount}
)
RETURNS UUID AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
BEGIN
    -- 1. Validate that ledger entries exist (minimum double entry rule)
    IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
        RAISE EXCEPTION 'Double-entry rule violation: A voucher must have at least 2 ledger entries (one debit, one credit).';
    END IF;

    -- 2. Validate mathematical equality: Total Debit MUST EQUAL Total Credit
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    -- Check with 2-decimal precision
    IF ROUND(v_total_debit, 2) != ROUND(v_total_credit, 2) THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%). Difference: ₹%',
            v_total_debit, v_total_credit, (v_total_debit - v_total_credit);
    END IF;

    IF v_total_debit <= 0 THEN
        RAISE EXCEPTION 'Financial validity error: Voucher total amount must be greater than zero.';
    END IF;

    -- 3. Resolve or Generate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, p_voucher_type);
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- 4. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        p_voucher_type,
        p_voucher_date,
        p_reference_no,
        p_contact_id,
        p_narration,
        p_total_amount,
        'POSTED',
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- 5. Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID,
        debit NUMERIC,
        credit NUMERIC,
        narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (
            voucher_id,
            account_id,
            entry_date,
            debit,
            credit,
            narration
        ) VALUES (
            v_voucher_id,
            v_entry.account_id,
            p_voucher_date,
            COALESCE(v_entry.debit, 0.00),
            COALESCE(v_entry.credit, 0.00),
            COALESCE(v_entry.narration, p_narration)
        );
    END LOOP;

    -- 6. Insert Voucher Line Items (if present)
    IF p_voucher_items IS NOT NULL AND jsonb_array_length(p_voucher_items) > 0 THEN
        FOR v_item IN SELECT * FROM jsonb_to_recordset(p_voucher_items) AS z(
            product_id UUID,
            quantity NUMERIC,
            unit_rate NUMERIC,
            discount_amount NUMERIC,
            tax_rate_id UUID,
            tax_amount NUMERIC,
            total_amount NUMERIC
        ) LOOP
            INSERT INTO voucher_items (
                voucher_id,
                product_id,
                quantity,
                unit_rate,
                discount_amount,
                tax_rate_id,
                tax_amount,
                total_amount
            ) VALUES (
                v_voucher_id,
                v_item.product_id,
                v_item.quantity,
                COALESCE(v_item.unit_rate, 0.00),
                COALESCE(v_item.discount_amount, 0.00),
                v_item.tax_rate_id,
                COALESCE(v_item.tax_amount, 0.00),
                v_item.total_amount
            );
        END LOOP;
    END IF;

    -- 7. Insert Inventory Movements (if present)
    IF p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
            product_id UUID,
            movement_type VARCHAR,
            quantity NUMERIC,
            unit_rate NUMERIC,
            total_value NUMERIC
        ) LOOP
            INSERT INTO inventory_movements (
                company_id,
                product_id,
                voucher_id,
                movement_type,
                quantity,
                unit_rate,
                total_value,
                movement_date
            ) VALUES (
                p_company_id,
                v_movement.product_id,
                v_voucher_id,
                v_movement.movement_type,
                v_movement.quantity,
                COALESCE(v_movement.unit_rate, 0.00),
                COALESCE(v_movement.total_value, 0.00),
                p_voucher_date
            );
        END LOOP;
    END IF;

    -- 8. Record Audit Log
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
        'POST_VOUCHER',
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'voucher_type', p_voucher_type,
            'total_amount', p_total_amount,
            'total_debit', v_total_debit,
            'total_credit', v_total_credit
        )
    );

    RETURN v_voucher_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 4. ADDITIONAL DEFAULT STANDARD ACCOUNTS
-- ============================================================================
INSERT INTO accounts (id, company_id, account_group_id, name, code, account_type, opening_balance, opening_balance_type)
VALUES
    -- Bank Account
    ('00000000-0000-0000-0000-000000000210', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000111', 'HDFC Current Bank A/c', 'BANK_HDFC', 'BANK', 50000.00, 'DR'),
    -- Returns
    ('00000000-0000-0000-0000-000000000211', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000140', 'Sales Return Account', 'SALES_RET', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000212', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000150', 'Purchase Return Account', 'PUR_RET', 'GENERAL', 0.00, 'CR'),
    -- Standard Operating Expenses
    ('00000000-0000-0000-0000-000000000220', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Shop Rent Expense', 'EXP_RENT', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000221', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Electricity & Utility Charges', 'EXP_ELEC', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000222', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Staff Welfare & Tea Expenses', 'EXP_TEA', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000223', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Printing & Stationery', 'EXP_STAT', 'GENERAL', 0.00, 'DR'),
    ('00000000-0000-0000-0000-000000000224', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000151', 'Freight & Delivery Charges', 'EXP_FRT', 'GENERAL', 0.00, 'DR')
ON CONFLICT (id) DO NOTHING;

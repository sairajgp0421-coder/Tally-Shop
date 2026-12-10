-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 03: ATOMIC ACCOUNTING FUNCTIONS & TRIGGERS
-- ============================================================================
-- Core Principle: Every financial voucher must pass through a centralized
-- atomic pipeline where SUM(Debit) == SUM(Credit).

-- ============================================================================
-- 1. ATOMIC VOUCHER POSTING FUNCTION
-- ============================================================================
-- Accepts voucher header, ledger entry array, and inventory movement array as JSON.
-- Validates debit = credit before committing anything.
CREATE OR REPLACE FUNCTION post_voucher(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_type VARCHAR,
    p_voucher_date DATE,
    p_reference_no VARCHAR,
    p_contact_id UUID,
    p_narration TEXT,
    p_total_amount NUMERIC,
    p_ledger_entries JSONB, -- Array of {account_id: UUID, debit: NUMERIC, credit: NUMERIC, narration: TEXT}
    p_inventory_movements JSONB DEFAULT '[]'::JSONB -- Array of {product_id: UUID, movement_type: VARCHAR, quantity: NUMERIC, unit_rate: NUMERIC, total_value: NUMERIC}
)
RETURNS UUID AS $$
DECLARE
    v_voucher_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
BEGIN
    -- 1. Validate that ledger entries exist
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

    IF v_total_debit != v_total_credit THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
            v_total_debit, v_total_credit;
    END IF;

    IF v_total_debit <= 0 THEN
        RAISE EXCEPTION 'Financial validity error: Voucher total amount must be greater than zero.';
    END IF;

    -- 3. Insert Voucher Header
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
        p_voucher_no,
        p_voucher_type,
        p_voucher_date,
        p_reference_no,
        p_contact_id,
        p_narration,
        p_total_amount,
        'POSTED',
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- 4. Insert Ledger Entries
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

    -- 5. Insert Inventory Movements (if applicable, e.g. for Sales, Purchases, Returns, Adjustments)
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

    -- 6. Record Audit Trail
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
            'voucher_no', p_voucher_no,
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
-- 2. AUDIT TRIGGER FOR SENSITIVE ACCOUNTING RECORD MUTATIONS
-- ============================================================================
CREATE OR REPLACE FUNCTION audit_record_mutation()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO audit_logs (
        company_id,
        user_id,
        action,
        table_name,
        record_id,
        old_data,
        new_data
    ) VALUES (
        COALESCE(NEW.company_id, OLD.company_id),
        auth.uid(),
        TG_OP,
        TG_TABLE_NAME,
        COALESCE(NEW.id, OLD.id),
        CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) ELSE NULL END,
        CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Attach audit trigger to vouchers table
DROP TRIGGER IF EXISTS trg_audit_vouchers ON vouchers;
CREATE TRIGGER trg_audit_vouchers
    AFTER UPDATE OR DELETE ON vouchers
    FOR EACH ROW
    EXECUTE FUNCTION audit_record_mutation();

-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 14: SALES VOUCHER SYSTEM (A6)
-- ============================================================================
-- Description: Phase A6 — Sales Voucher + Sales Invoices
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation: Customer or Both allowed for sales; Supplier rejected.
--   3. Sales Types: Credit (Customer Receivable), Cash (CASH A/c), Bank (BANK A/c).
--   4. Double-Entry Integrity: Total Debit == Total Credit.
--   5. Inventory Stock OUT: Perpetual outward movement linked to sales voucher.
--   6. Stock Availability Validation: Reject sale if insufficient stock and negative stock disallowed.
--   7. Draft Lifecycle: Drafts do not mutate accounting ledgers or stock.
--   8. Controlled Cancellation: Compensating stock IN and marks cancelled with audit log.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR SALES METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'sales_type') THEN
        ALTER TABLE vouchers ADD COLUMN sales_type VARCHAR(20) DEFAULT 'CREDIT';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'due_date') THEN
        ALTER TABLE vouchers ADD COLUMN due_date DATE;
    END IF;
END $$;

-- Add check constraint on sales_type if not present
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_sales_type'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_sales_type 
            CHECK (sales_type IS NULL OR sales_type IN ('CREDIT', 'CASH', 'BANK'));
    END IF;
END $$;

-- 2. STORED PROCEDURE: ATOMIC SALES VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_sales_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_sales_type VARCHAR, -- 'CREDIT', 'CASH', 'BANK'
    p_customer_contact_id UUID,
    p_reference_no VARCHAR,
    p_due_date DATE,
    p_payment_account_id UUID, -- Required if CASH or BANK
    p_narration TEXT,
    p_subtotal NUMERIC,
    p_discount_amount NUMERIC,
    p_tax_amount NUMERIC,
    p_grand_total NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED', -- 'POSTED' or 'DRAFT'
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_inventory_movements JSONB DEFAULT '[]'::JSONB,
    p_voucher_items JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_customer_ledger_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
    v_allow_negative BOOLEAN := FALSE;
    v_curr_stock NUMERIC;
    v_prod_name VARCHAR;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Customer if provided
    IF p_customer_contact_id IS NOT NULL THEN
        SELECT id, company_id, contact_type, is_active, ledger_account_id, name
        INTO v_contact
        FROM contacts
        WHERE id = p_customer_contact_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Customer party with ID % does not exist.', p_customer_contact_id;
        END IF;

        IF v_contact.company_id <> p_company_id THEN
            RAISE EXCEPTION 'Business isolation violation: Customer belongs to another business.';
        END IF;

        IF NOT v_contact.is_active THEN
            RAISE EXCEPTION 'Inactive customer violation: Party "%" is inactive.', v_contact.name;
        END IF;

        IF v_contact.contact_type NOT IN ('CUSTOMER', 'BOTH') THEN
            RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot be used as a sales customer (Customer or Both required).',
                v_contact.name, v_contact.contact_type;
        END IF;

        v_customer_ledger_id := v_contact.ledger_account_id;
    END IF;

    -- C. Validate Sales Type Invariants
    IF UPPER(p_sales_type) = 'CREDIT' THEN
        IF p_customer_contact_id IS NULL THEN
            RAISE EXCEPTION 'Credit sale requires a valid Customer party.';
        END IF;
        IF v_customer_ledger_id IS NULL THEN
            -- Provision or resolve the authoritative single ledger (One Party = One Ledger)
            v_customer_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
        END IF;
    ELSIF UPPER(p_sales_type) IN ('CASH', 'BANK') THEN
        IF p_status = 'POSTED' AND p_payment_account_id IS NULL THEN
            RAISE EXCEPTION '% sale requires a valid payment account (Cash or Bank account).', p_sales_type;
        END IF;
    END IF;

    -- D. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'SALE');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- E. Inventory Stock Availability Check (for POSTED sales)
    IF p_status = 'POSTED' AND p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        SELECT COALESCE(allow_negative_stock, FALSE) INTO v_allow_negative
        FROM companies
        WHERE id = p_company_id;

        IF NOT v_allow_negative THEN
            FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
                product_id UUID,
                quantity NUMERIC
            ) LOOP
                -- Calculate current on-hand stock for product
                SELECT COALESCE(SUM(quantity), 0.0) INTO v_curr_stock
                FROM inventory_movements
                WHERE company_id = p_company_id AND product_id = v_movement.product_id;

                IF v_curr_stock < ABS(v_movement.quantity) THEN
                    SELECT name INTO v_prod_name FROM products WHERE id = v_movement.product_id;
                    RAISE EXCEPTION 'Insufficient stock for product "%": Available %, Requested %.',
                        COALESCE(v_prod_name, v_movement.product_id::text), v_curr_stock, ABS(v_movement.quantity);
                END IF;
            END LOOP;
        END IF;
    END IF;

    -- F. Double-Entry Validation for POSTED sales
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
            RAISE EXCEPTION 'Double-entry rule violation: A posted sales voucher must have at least 2 ledger entries.';
        END IF;

        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID,
            debit NUMERIC,
            credit NUMERIC,
            narration TEXT
        ) LOOP
            v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
            v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
        END LOOP;

        IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%). Difference: ₹%',
                v_total_debit, v_total_credit, (v_total_debit - v_total_credit);
        END IF;

        IF v_total_debit <= 0 THEN
            RAISE EXCEPTION 'Financial validity error: Voucher total must be greater than zero.';
        END IF;
    END IF;

    -- G. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        due_date,
        sales_type,
        contact_id,
        narration,
        subtotal,
        discount_amount,
        tax_amount,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'SALE',
        p_voucher_date,
        p_reference_no,
        p_due_date,
        UPPER(p_sales_type),
        p_customer_contact_id,
        p_narration,
        COALESCE(p_subtotal, 0.00),
        COALESCE(p_discount_amount, 0.00),
        COALESCE(p_tax_amount, 0.00),
        p_grand_total,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- H. Insert Line Items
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

    -- I. Insert Accounting Ledgers & Inventory Movements ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        -- Insert Ledger Entries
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

        -- Insert Inventory Movements (Outward Stock - Negative Quantity)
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
                    movement_date,
                    reference,
                    narration
                ) VALUES (
                    p_company_id,
                    v_movement.product_id,
                    v_voucher_id,
                    'SALE_OUT',
                    -ABS(v_movement.quantity), -- Strictly negative outward stock
                    COALESCE(v_movement.unit_rate, 0.00),
                    COALESCE(v_movement.total_value, 0.00),
                    p_voucher_date,
                    v_voucher_no,
                    p_narration
                );
            END LOOP;
        END IF;
    END IF;

    -- J. Audit Log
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
        CASE WHEN p_status = 'DRAFT' THEN 'SALES_DRAFT_CREATED' ELSE 'SALES_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'sales_type', p_sales_type,
            'grand_total', p_grand_total,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 3. STORED PROCEDURE: PROMOTE DRAFT TO POSTED SALES VOUCHER
CREATE OR REPLACE FUNCTION post_draft_sales_voucher(
    p_voucher_id UUID,
    p_ledger_entries JSONB,
    p_inventory_movements JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_movement RECORD;
    v_allow_negative BOOLEAN := FALSE;
    v_curr_stock NUMERIC;
    v_prod_name VARCHAR;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
    END IF;

    -- Stock check if negative stock is disallowed
    SELECT COALESCE(allow_negative_stock, FALSE) INTO v_allow_negative
    FROM companies
    WHERE id = v_voucher.company_id;

    IF NOT v_allow_negative AND p_inventory_movements IS NOT NULL AND jsonb_array_length(p_inventory_movements) > 0 THEN
        FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
            product_id UUID, quantity NUMERIC
        ) LOOP
            SELECT COALESCE(SUM(quantity), 0.0) INTO v_curr_stock
            FROM inventory_movements
            WHERE company_id = v_voucher.company_id AND product_id = v_movement.product_id;

            IF v_curr_stock < ABS(v_movement.quantity) THEN
                SELECT name INTO v_prod_name FROM products WHERE id = v_movement.product_id;
                RAISE EXCEPTION 'Insufficient stock for product "%": Available %, Requested %.',
                    COALESCE(v_prod_name, v_movement.product_id::text), v_curr_stock, ABS(v_movement.quantity);
            END IF;
        END LOOP;
    END IF;

    -- Double-Entry Check
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
        v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
    END LOOP;

    IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
        RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) != Total Credit (₹%).', v_total_debit, v_total_credit;
    END IF;

    -- Insert Ledger Entries
    FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
        account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
    ) LOOP
        INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
        VALUES (p_voucher_id, v_entry.account_id, v_voucher.voucher_date, COALESCE(v_entry.debit, 0.00), COALESCE(v_entry.credit, 0.00), v_entry.narration);
    END LOOP;

    -- Insert Outward Stock
    FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
        product_id UUID, movement_type VARCHAR, quantity NUMERIC, unit_rate NUMERIC, total_value NUMERIC
    ) LOOP
        INSERT INTO inventory_movements (company_id, product_id, voucher_id, movement_type, quantity, unit_rate, total_value, movement_date, reference, narration)
        VALUES (v_voucher.company_id, v_movement.product_id, p_voucher_id, 'SALE_OUT', -ABS(v_movement.quantity), v_movement.unit_rate, v_movement.total_value, v_voucher.voucher_date, v_voucher.voucher_no, v_voucher.narration);
    END LOOP;

    -- Update Voucher Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (v_voucher.company_id, auth.uid(), 'SALES_POSTED_FROM_DRAFT', 'vouchers', p_voucher_id, jsonb_build_object('voucher_no', v_voucher.voucher_no));
END;
$$;

-- 4. STORED PROCEDURE: CONTROLLED SALES CANCELLATION & STOCK REVERSAL
CREATE OR REPLACE FUNCTION cancel_sales_voucher(
    p_voucher_id UUID,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_mov RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Voucher % is already cancelled.', v_voucher.voucher_no;
    END IF;

    -- If the voucher was POSTED, reverse stock movements by posting compensating inward movements
    IF v_voucher.status = 'POSTED' THEN
        FOR v_mov IN SELECT * FROM inventory_movements WHERE voucher_id = p_voucher_id LOOP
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
                narration
            ) VALUES (
                v_voucher.company_id,
                v_mov.product_id,
                p_voucher_id,
                'SALES_RETURN_IN',
                ABS(v_mov.quantity), -- Positive quantity to restore stock
                v_mov.unit_rate,
                v_mov.total_value,
                CURRENT_DATE,
                'REV-' || v_voucher.voucher_no,
                'Reversal of Sales Invoice ' || v_voucher.voucher_no || ': ' || COALESCE(p_reason, 'Cancelled')
            );
        END LOOP;
    END IF;

    -- Update voucher header
    UPDATE vouchers
    SET status = 'CANCELLED',
        cancelled_at = NOW(),
        cancellation_reason = p_reason,
        narration = 'CANCELLED: ' || COALESCE(p_reason, 'No reason given') || ' | ' || COALESCE(narration, ''),
        updated_at = NOW()
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        'SALES_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;

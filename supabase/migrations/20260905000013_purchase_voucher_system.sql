-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 13: PURCHASE VOUCHER SYSTEM (A5)
-- ============================================================================
-- Description: Phase A5 — Purchase Voucher + Purchase Bills
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation: Supplier or Both allowed for purchases; Customer rejected.
--   3. Purchase Types: Credit (Supplier Payable), Cash (CASH A/c), Bank (BANK A/c).
--   4. Double-Entry Integrity: Total Debit == Total Credit.
--   5. Inventory Stock IN: Perpetual inward movement linked to purchase voucher.
--   6. Duplicate Supplier Invoice Protection: (company_id, contact_id, invoice_no).
--   7. Draft Lifecycle: Drafts do not mutate accounting ledgers or stock.
--   8. Controlled Cancellation: Offsets inventory and marks cancelled with audit log.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR PURCHASE BILL METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'supplier_invoice_date') THEN
        ALTER TABLE vouchers ADD COLUMN supplier_invoice_date DATE;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'purchase_type') THEN
        ALTER TABLE vouchers ADD COLUMN purchase_type VARCHAR(20) DEFAULT 'CREDIT';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'subtotal') THEN
        ALTER TABLE vouchers ADD COLUMN subtotal NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'discount_amount') THEN
        ALTER TABLE vouchers ADD COLUMN discount_amount NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'tax_amount') THEN
        ALTER TABLE vouchers ADD COLUMN tax_amount NUMERIC(15, 2) DEFAULT 0.00;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_terms') THEN
        ALTER TABLE vouchers ADD COLUMN payment_terms VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'cancelled_at') THEN
        ALTER TABLE vouchers ADD COLUMN cancelled_at TIMESTAMPTZ;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'cancellation_reason') THEN
        ALTER TABLE vouchers ADD COLUMN cancellation_reason TEXT;
    END IF;
END $$;

-- Add check constraint on purchase_type if not present
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_purchase_type'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_purchase_type 
            CHECK (purchase_type IS NULL OR purchase_type IN ('CREDIT', 'CASH', 'BANK'));
    END IF;
END $$;

-- 2. DUPLICATE SUPPLIER INVOICE PROTECTION
-- Guarantees within the same business tenant that a supplier bill number is unique per supplier
CREATE UNIQUE INDEX IF NOT EXISTS uq_purchase_supplier_invoice
ON vouchers (company_id, contact_id, LOWER(TRIM(reference_no)))
WHERE voucher_type = 'PURCHASE' 
  AND contact_id IS NOT NULL 
  AND reference_no IS NOT NULL 
  AND TRIM(reference_no) <> '' 
  AND status <> 'CANCELLED';

-- 3. STORED PROCEDURE: CHECK DUPLICATE SUPPLIER INVOICE
CREATE OR REPLACE FUNCTION check_duplicate_supplier_invoice(
    p_company_id UUID,
    p_contact_id UUID,
    p_supplier_invoice_no TEXT,
    p_exclude_voucher_id UUID DEFAULT NULL
)
RETURNS TABLE (
    is_duplicate BOOLEAN,
    existing_voucher_id UUID,
    existing_voucher_no VARCHAR,
    existing_voucher_date DATE,
    existing_amount NUMERIC
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_ref TEXT := LOWER(TRIM(COALESCE(p_supplier_invoice_no, '')));
BEGIN
    IF v_clean_ref = '' OR p_contact_id IS NULL THEN
        RETURN QUERY SELECT FALSE, NULL::UUID, NULL::VARCHAR, NULL::DATE, NULL::NUMERIC;
        RETURN;
    END IF;

    RETURN QUERY
    SELECT 
        TRUE AS is_duplicate,
        v.id AS existing_voucher_id,
        v.voucher_no AS existing_voucher_no,
        v.voucher_date AS existing_voucher_date,
        v.total_amount AS existing_amount
    FROM vouchers v
    WHERE v.company_id = p_company_id
      AND v.contact_id = p_contact_id
      AND v.voucher_type = 'PURCHASE'
      AND LOWER(TRIM(COALESCE(v.reference_no, ''))) = v_clean_ref
      AND v.status <> 'CANCELLED'
      AND (p_exclude_voucher_id IS NULL OR v.id <> p_exclude_voucher_id)
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, NULL::UUID, NULL::VARCHAR, NULL::DATE, NULL::NUMERIC;
    END IF;
END;
$$;

-- 4. STORED PROCEDURE: ATOMIC PURCHASE VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_purchase_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_purchase_type VARCHAR, -- 'CREDIT', 'CASH', 'BANK'
    p_supplier_contact_id UUID,
    p_supplier_invoice_no VARCHAR,
    p_supplier_invoice_date DATE,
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
    v_supplier_ledger_id UUID;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_dup RECORD;
    v_entry RECORD;
    v_movement RECORD;
    v_item RECORD;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Supplier if provided
    IF p_supplier_contact_id IS NOT NULL THEN
        SELECT id, company_id, contact_type, is_active, ledger_account_id, name
        INTO v_contact
        FROM contacts
        WHERE id = p_supplier_contact_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Supplier party with ID % does not exist.', p_supplier_contact_id;
        END IF;

        IF v_contact.company_id <> p_company_id THEN
            RAISE EXCEPTION 'Business isolation violation: Supplier belongs to another business.';
        END IF;

        IF NOT v_contact.is_active THEN
            RAISE EXCEPTION 'Inactive supplier violation: Party "%" is inactive.', v_contact.name;
        END IF;

        IF v_contact.contact_type NOT IN ('SUPPLIER', 'BOTH') THEN
            RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot be used as a purchase supplier (Supplier or Both required).',
                v_contact.name, v_contact.contact_type;
        END IF;

        v_supplier_ledger_id := v_contact.ledger_account_id;
    END IF;

    -- C. Validate Purchase Type Invariants
    IF UPPER(p_purchase_type) = 'CREDIT' THEN
        IF p_supplier_contact_id IS NULL THEN
            RAISE EXCEPTION 'Credit purchase requires a valid Supplier party.';
        END IF;
        IF v_supplier_ledger_id IS NULL THEN
            -- Provision or resolve the authoritative single ledger
            v_supplier_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
        END IF;
    ELSIF UPPER(p_purchase_type) IN ('CASH', 'BANK') THEN
        IF p_status = 'POSTED' AND p_payment_account_id IS NULL THEN
            RAISE EXCEPTION '% purchase requires a valid payment account (Cash or Bank account).', p_purchase_type;
        END IF;
    END IF;

    -- D. Check Duplicate Supplier Invoice
    IF p_supplier_contact_id IS NOT NULL AND p_supplier_invoice_no IS NOT NULL AND TRIM(p_supplier_invoice_no) <> '' THEN
        SELECT * INTO v_dup FROM check_duplicate_supplier_invoice(p_company_id, p_supplier_contact_id, p_supplier_invoice_no);
        IF v_dup.is_duplicate THEN
            RAISE EXCEPTION 'Duplicate supplier invoice: Bill "%" has already been recorded for this supplier under voucher % on % (Amount: ₹%).',
                p_supplier_invoice_no, v_dup.existing_voucher_no, v_dup.existing_voucher_date, v_dup.existing_amount;
        END IF;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'PURCHASE');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED purchases
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NULL OR jsonb_array_length(p_ledger_entries) < 2 THEN
            RAISE EXCEPTION 'Double-entry rule violation: A posted purchase voucher must have at least 2 ledger entries.';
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
        supplier_invoice_date,
        purchase_type,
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
        'PURCHASE',
        p_voucher_date,
        p_supplier_invoice_no,
        p_supplier_invoice_date,
        UPPER(p_purchase_type),
        p_supplier_contact_id,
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

        -- Insert Inventory Movements (Inward Stock)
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
                    'PURCHASE_IN',
                    ABS(v_movement.quantity), -- Always positive inward stock
                    COALESCE(v_movement.unit_rate, 0.00),
                    COALESCE(v_movement.total_value, 0.00),
                    p_voucher_date,
                    COALESCE(p_supplier_invoice_no, v_voucher_no),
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
        CASE WHEN p_status = 'DRAFT' THEN 'PURCHASE_DRAFT_CREATED' ELSE 'PURCHASE_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'purchase_type', p_purchase_type,
            'supplier_invoice_no', p_supplier_invoice_no,
            'grand_total', p_grand_total,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 5. STORED PROCEDURE: PROMOTE DRAFT TO POSTED PURCHASE
CREATE OR REPLACE FUNCTION post_draft_purchase_voucher(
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
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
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

    -- Insert Stock In
    FOR v_movement IN SELECT * FROM jsonb_to_recordset(p_inventory_movements) AS y(
        product_id UUID, movement_type VARCHAR, quantity NUMERIC, unit_rate NUMERIC, total_value NUMERIC
    ) LOOP
        INSERT INTO inventory_movements (company_id, product_id, voucher_id, movement_type, quantity, unit_rate, total_value, movement_date, reference, narration)
        VALUES (v_voucher.company_id, v_movement.product_id, p_voucher_id, 'PURCHASE_IN', ABS(v_movement.quantity), v_movement.unit_rate, v_movement.total_value, v_voucher.voucher_date, COALESCE(v_voucher.reference_no, v_voucher.voucher_no), v_voucher.narration);
    END LOOP;

    -- Update Voucher Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (v_voucher.company_id, auth.uid(), 'PURCHASE_POSTED_FROM_DRAFT', 'vouchers', p_voucher_id, jsonb_build_object('voucher_no', v_voucher.voucher_no));
END;
$$;

-- 6. STORED PROCEDURE: CONTROLLED PURCHASE CANCELLATION & STOCK REVERSAL
CREATE OR REPLACE FUNCTION cancel_purchase_voucher(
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

    -- If the voucher was POSTED, reverse stock movements by posting compensating outward movements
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
                'PURCHASE_RETURN_OUT',
                -ABS(v_mov.quantity), -- Negative quantity to cleanly reverse inward stock
                v_mov.unit_rate,
                v_mov.total_value,
                CURRENT_DATE,
                'REV-' || v_voucher.voucher_no,
                'Reversal of Purchase Voucher ' || v_voucher.voucher_no || ': ' || COALESCE(p_reason, 'Cancelled')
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
        'PURCHASE_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;

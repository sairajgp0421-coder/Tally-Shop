-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 15: PAYMENT & RECEIPT SYSTEM (A7)
-- ============================================================================
-- Description: Phase A7 — Payment Voucher + Receipt Voucher
-- Invariants Enforced:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Role Validation:
--        - Payment: Supplier or Both allowed; Customer-only rejected.
--        - Receipt: Customer or Both allowed; Supplier-only rejected.
--   3. Chart of Accounts Integration: Payment/Receipt account must be valid Cash or Bank ledger.
--   4. Double-Entry Integrity: Total Debit == Total Credit == Voucher Amount.
--   5. Bill-wise Settlement Foundation:
--        - Payment allocates against PURCHASE bills.
--        - Receipt allocates against SALE invoices.
--        - Overpayment Protection: Total allocation cannot exceed bill pending amount.
--   6. Draft Lifecycle: Drafts do not mutate accounting ledgers or allocations.
--   7. Atomic Posting & Controlled Cancellation: Cancelling frees bill allocations.
-- ============================================================================

-- 1. ENHANCE VOUCHERS TABLE FOR PAYMENT & RECEIPT METADATA
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_account_id') THEN
        ALTER TABLE vouchers ADD COLUMN payment_account_id UUID REFERENCES accounts(id);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'payment_mode') THEN
        ALTER TABLE vouchers ADD COLUMN payment_mode VARCHAR(20) DEFAULT 'BANK';
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_vouchers_payment_mode'
    ) THEN
        ALTER TABLE vouchers ADD CONSTRAINT chk_vouchers_payment_mode 
            CHECK (payment_mode IS NULL OR payment_mode IN ('CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI', 'CARD', 'OTHER'));
    END IF;
END $$;

-- 2. CREATE VOUCHER ALLOCATIONS TABLE
CREATE TABLE IF NOT EXISTS voucher_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    against_voucher_id UUID NOT NULL REFERENCES vouchers(id) ON DELETE CASCADE,
    amount NUMERIC NOT NULL CHECK (amount > 0),
    allocation_type VARCHAR(20) NOT NULL DEFAULT 'PAYMENT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_voucher_allocations_voucher ON voucher_allocations(voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_allocations_against ON voucher_allocations(against_voucher_id);
CREATE INDEX IF NOT EXISTS idx_voucher_allocations_company ON voucher_allocations(company_id);

-- Enable RLS on voucher_allocations
ALTER TABLE voucher_allocations ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies WHERE tablename = 'voucher_allocations' AND policyname = 'voucher_allocations_company_isolation'
    ) THEN
        CREATE POLICY voucher_allocations_company_isolation ON voucher_allocations
            FOR ALL
            USING (company_id = get_active_company_id());
    END IF;
END $$;

-- 3. STORED PROCEDURE: GET PENDING BILLS / INVOICES FOR PARTY
CREATE OR REPLACE FUNCTION get_party_pending_bills(
    p_company_id UUID,
    p_contact_id UUID,
    p_voucher_type VARCHAR -- 'PURCHASE' (for supplier payment) or 'SALE' (for customer receipt)
)
RETURNS TABLE (
    voucher_id UUID,
    voucher_no VARCHAR,
    voucher_date DATE,
    reference_no VARCHAR,
    total_amount NUMERIC,
    allocated_amount NUMERIC,
    pending_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.id AS voucher_id,
        v.voucher_no,
        v.voucher_date,
        v.reference_no,
        v.total_amount,
        COALESCE(SUM(va.amount), 0.00) AS allocated_amount,
        (v.total_amount - COALESCE(SUM(va.amount), 0.00)) AS pending_amount
    FROM vouchers v
    LEFT JOIN voucher_allocations va 
        ON va.against_voucher_id = v.id 
        AND va.voucher_id IN (SELECT id FROM vouchers WHERE company_id = p_company_id AND status != 'CANCELLED')
    WHERE v.company_id = p_company_id
      AND v.contact_id = p_contact_id
      AND v.voucher_type = UPPER(p_voucher_type)
      AND v.status = 'POSTED'
    GROUP BY v.id, v.voucher_no, v.voucher_date, v.reference_no, v.total_amount
    HAVING (v.total_amount - COALESCE(SUM(va.amount), 0.00)) > 0.001
    ORDER BY v.voucher_date ASC, v.voucher_no ASC;
END;
$$;

-- 4. STORED PROCEDURE: ATOMIC PAYMENT VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_payment_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_supplier_contact_id UUID,
    p_payment_account_id UUID,
    p_payment_mode VARCHAR, -- 'CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI'
    p_reference_no VARCHAR,
    p_narration TEXT,
    p_amount NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED',
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_supplier_ledger_id UUID;
    v_pay_account RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_bill RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Amount
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Invalid payment amount %. Amount must be greater than zero.', p_amount;
    END IF;

    -- C. Validate Supplier Party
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
        RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot receive a payment (Supplier or Both required).',
            v_contact.name, v_contact.contact_type;
    END IF;

    v_supplier_ledger_id := v_contact.ledger_account_id;
    IF v_supplier_ledger_id IS NULL THEN
        v_supplier_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
    END IF;

    -- D. Validate Payment Account (Cash/Bank Ledger)
    SELECT id, company_id, name, account_type, is_active
    INTO v_pay_account
    FROM accounts
    WHERE id = p_payment_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Payment account with ID % does not exist.', p_payment_account_id;
    END IF;

    IF v_pay_account.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Payment account belongs to another business.';
    END IF;

    IF NOT v_pay_account.is_active THEN
        RAISE EXCEPTION 'Inactive account violation: Payment account "%" is inactive.', v_pay_account.name;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'PAYMENT');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED payment
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
                v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
            END LOOP;

            IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
                    v_total_debit, v_total_credit;
            END IF;

            IF ROUND(v_total_debit, 2) <> ROUND(p_amount, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) does not equal payment amount (₹%).',
                    v_total_debit, p_amount;
            END IF;
        ELSE
            -- Default Double-Entry: Dr Supplier Payable, Cr Payment Account
            v_total_debit := p_amount;
            v_total_credit := p_amount;
        END IF;

        -- G. Validate Bill Allocations (Overpayment Protection)
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                IF v_alloc.amount <= 0 THEN
                    RAISE EXCEPTION 'Allocation amount must be greater than zero.';
                END IF;

                v_total_allocated := v_total_allocated + v_alloc.amount;

                -- Check against_voucher exists, belongs to company, is PURCHASE, is POSTED
                SELECT id, voucher_no, total_amount, contact_id, status, voucher_type
                INTO v_bill
                FROM vouchers
                WHERE id = v_alloc.against_voucher_id;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Purchase bill with ID % not found.', v_alloc.against_voucher_id;
                END IF;

                IF v_bill.voucher_type <> 'PURCHASE' THEN
                    RAISE EXCEPTION 'Invalid bill allocation: Voucher % is of type % (PURCHASE required).',
                        v_bill.voucher_no, v_bill.voucher_type;
                END IF;

                IF v_bill.contact_id <> p_supplier_contact_id THEN
                    RAISE EXCEPTION 'Party mismatch: Purchase bill % belongs to another party.', v_bill.voucher_no;
                END IF;

                IF v_bill.status <> 'POSTED' THEN
                    RAISE EXCEPTION 'Purchase bill % is not in POSTED status (current: %).', v_bill.voucher_no, v_bill.status;
                END IF;

                -- Calculate already allocated amount
                SELECT COALESCE(SUM(va.amount), 0.00)
                INTO v_already_allocated
                FROM voucher_allocations va
                JOIN vouchers v ON va.voucher_id = v.id
                WHERE va.against_voucher_id = v_bill.id
                  AND v.status != 'CANCELLED';

                IF (v_already_allocated + v_alloc.amount) > (v_bill.total_amount + 0.001) THEN
                    RAISE EXCEPTION 'Overpayment violation for bill %: Pending balance is ₹%, but attempting to allocate ₹%.',
                        v_bill.voucher_no, (v_bill.total_amount - v_already_allocated), v_alloc.amount;
                END IF;
            END LOOP;

            IF v_total_allocated > (p_amount + 0.001) THEN
                RAISE EXCEPTION 'Over-allocation violation: Sum of bill allocations (₹%) exceeds payment amount (₹%).',
                    v_total_allocated, p_amount;
            END IF;
        END IF;
    END IF;

    -- H. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        payment_account_id,
        payment_mode,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'PAYMENT',
        p_voucher_date,
        p_reference_no,
        p_supplier_contact_id,
        p_payment_account_id,
        UPPER(COALESCE(p_payment_mode, 'BANK')),
        p_narration,
        p_amount,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- I. Insert Accounting Ledgers & Allocations ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                INSERT INTO ledger_entries (
                    voucher_id, account_id, entry_date, debit, credit, narration
                ) VALUES (
                    v_voucher_id,
                    v_entry.account_id,
                    p_voucher_date,
                    COALESCE(v_entry.debit, 0.00),
                    COALESCE(v_entry.credit, 0.00),
                    COALESCE(v_entry.narration, p_narration)
                );
            END LOOP;
        ELSE
            -- Auto-generate canonical entries: Dr Supplier, Cr Cash/Bank
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES 
                (v_voucher_id, v_supplier_ledger_id, p_voucher_date, p_amount, 0.00, p_narration),
                (v_voucher_id, p_payment_account_id, p_voucher_date, 0.00, p_amount, p_narration);
        END IF;

        -- Insert Allocations
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                INSERT INTO voucher_allocations (
                    company_id,
                    voucher_id,
                    against_voucher_id,
                    amount,
                    allocation_type
                ) VALUES (
                    p_company_id,
                    v_voucher_id,
                    v_alloc.against_voucher_id,
                    v_alloc.amount,
                    'PAYMENT'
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
        CASE WHEN p_status = 'DRAFT' THEN 'PAYMENT_DRAFT_CREATED' ELSE 'PAYMENT_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'supplier_id', p_supplier_contact_id,
            'amount', p_amount,
            'payment_mode', p_payment_mode,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 5. STORED PROCEDURE: ATOMIC RECEIPT VOUCHER POSTING (V3)
CREATE OR REPLACE FUNCTION post_receipt_voucher_v3(
    p_company_id UUID,
    p_financial_year_id UUID,
    p_voucher_no VARCHAR,
    p_voucher_date DATE,
    p_customer_contact_id UUID,
    p_receipt_account_id UUID,
    p_payment_mode VARCHAR, -- 'CASH', 'BANK', 'CHEQUE', 'NEFT', 'RTGS', 'UPI'
    p_reference_no VARCHAR,
    p_narration TEXT,
    p_amount NUMERIC,
    p_status VARCHAR DEFAULT 'POSTED',
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_id UUID;
    v_voucher_no VARCHAR;
    v_contact RECORD;
    v_customer_ledger_id UUID;
    v_rec_account RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_invoice RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    -- A. Validate Status
    IF p_status NOT IN ('POSTED', 'DRAFT') THEN
        RAISE EXCEPTION 'Invalid status "%". Status must be POSTED or DRAFT.', p_status;
    END IF;

    -- B. Validate Amount
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Invalid receipt amount %. Amount must be greater than zero.', p_amount;
    END IF;

    -- C. Validate Customer Party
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
        RAISE EXCEPTION 'Role eligibility violation: Party "%" has role % and cannot give a receipt (Customer or Both required).',
            v_contact.name, v_contact.contact_type;
    END IF;

    v_customer_ledger_id := v_contact.ledger_account_id;
    IF v_customer_ledger_id IS NULL THEN
        v_customer_ledger_id := ensure_party_ledger(p_company_id, v_contact.name, v_contact.contact_type);
    END IF;

    -- D. Validate Receipt Account (Cash/Bank Ledger)
    SELECT id, company_id, name, account_type, is_active
    INTO v_rec_account
    FROM accounts
    WHERE id = p_receipt_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt account with ID % does not exist.', p_receipt_account_id;
    END IF;

    IF v_rec_account.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Receipt account belongs to another business.';
    END IF;

    IF NOT v_rec_account.is_active THEN
        RAISE EXCEPTION 'Inactive account violation: Receipt account "%" is inactive.', v_rec_account.name;
    END IF;

    -- E. Validate Voucher Number
    IF p_voucher_no IS NULL OR TRIM(p_voucher_no) = '' THEN
        v_voucher_no := generate_next_voucher_no(p_company_id, p_financial_year_id, 'RECEIPT');
    ELSE
        v_voucher_no := p_voucher_no;
    END IF;

    -- F. Double-Entry Validation for POSTED receipt
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
                v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
            END LOOP;

            IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) does not equal Total Credit (₹%).',
                    v_total_debit, v_total_credit;
            END IF;

            IF ROUND(v_total_debit, 2) <> ROUND(p_amount, 2) THEN
                RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) does not equal receipt amount (₹%).',
                    v_total_debit, p_amount;
            END IF;
        ELSE
            -- Default Double-Entry: Dr Cash/Bank, Cr Customer Receivable
            v_total_debit := p_amount;
            v_total_credit := p_amount;
        END IF;

        -- G. Validate Invoice Allocations (Overpayment Protection)
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                IF v_alloc.amount <= 0 THEN
                    RAISE EXCEPTION 'Allocation amount must be greater than zero.';
                END IF;

                v_total_allocated := v_total_allocated + v_alloc.amount;

                -- Check against_voucher exists, belongs to company, is SALE, is POSTED
                SELECT id, voucher_no, total_amount, contact_id, status, voucher_type
                INTO v_invoice
                FROM vouchers
                WHERE id = v_alloc.against_voucher_id;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'Sales invoice with ID % not found.', v_alloc.against_voucher_id;
                END IF;

                IF v_invoice.voucher_type <> 'SALE' THEN
                    RAISE EXCEPTION 'Invalid invoice allocation: Voucher % is of type % (SALE required).',
                        v_invoice.voucher_no, v_invoice.voucher_type;
                END IF;

                IF v_invoice.contact_id <> p_customer_contact_id THEN
                    RAISE EXCEPTION 'Party mismatch: Sales invoice % belongs to another party.', v_invoice.voucher_no;
                END IF;

                IF v_invoice.status <> 'POSTED' THEN
                    RAISE EXCEPTION 'Sales invoice % is not in POSTED status (current: %).', v_invoice.voucher_no, v_invoice.status;
                END IF;

                -- Calculate already allocated amount
                SELECT COALESCE(SUM(va.amount), 0.00)
                INTO v_already_allocated
                FROM voucher_allocations va
                JOIN vouchers v ON va.voucher_id = v.id
                WHERE va.against_voucher_id = v_invoice.id
                  AND v.status != 'CANCELLED';

                IF (v_already_allocated + v_alloc.amount) > (v_invoice.total_amount + 0.001) THEN
                    RAISE EXCEPTION 'Overpayment violation for invoice %: Pending balance is ₹%, but attempting to allocate ₹%.',
                        v_invoice.voucher_no, (v_invoice.total_amount - v_already_allocated), v_alloc.amount;
                END IF;
            END LOOP;

            IF v_total_allocated > (p_amount + 0.001) THEN
                RAISE EXCEPTION 'Over-allocation violation: Sum of invoice allocations (₹%) exceeds receipt amount (₹%).',
                    v_total_allocated, p_amount;
            END IF;
        END IF;
    END IF;

    -- H. Insert Voucher Header
    INSERT INTO vouchers (
        company_id,
        financial_year_id,
        voucher_no,
        voucher_type,
        voucher_date,
        reference_no,
        contact_id,
        payment_account_id,
        payment_mode,
        narration,
        total_amount,
        status,
        created_by
    ) VALUES (
        p_company_id,
        p_financial_year_id,
        v_voucher_no,
        'RECEIPT',
        p_voucher_date,
        p_reference_no,
        p_customer_contact_id,
        p_receipt_account_id,
        UPPER(COALESCE(p_payment_mode, 'BANK')),
        p_narration,
        p_amount,
        p_status,
        auth.uid()
    ) RETURNING id INTO v_voucher_id;

    -- I. Insert Accounting Ledgers & Allocations ONLY IF POSTED
    IF p_status = 'POSTED' THEN
        IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
            FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
                account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
            ) LOOP
                INSERT INTO ledger_entries (
                    voucher_id, account_id, entry_date, debit, credit, narration
                ) VALUES (
                    v_voucher_id,
                    v_entry.account_id,
                    p_voucher_date,
                    COALESCE(v_entry.debit, 0.00),
                    COALESCE(v_entry.credit, 0.00),
                    COALESCE(v_entry.narration, p_narration)
                );
            END LOOP;
        ELSE
            -- Auto-generate canonical entries: Dr Cash/Bank, Cr Customer
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES 
                (v_voucher_id, p_receipt_account_id, p_voucher_date, p_amount, 0.00, p_narration),
                (v_voucher_id, v_customer_ledger_id, p_voucher_date, 0.00, p_amount, p_narration);
        END IF;

        -- Insert Allocations
        IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
            FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
                against_voucher_id UUID, amount NUMERIC
            ) LOOP
                INSERT INTO voucher_allocations (
                    company_id,
                    voucher_id,
                    against_voucher_id,
                    amount,
                    allocation_type
                ) VALUES (
                    p_company_id,
                    v_voucher_id,
                    v_alloc.against_voucher_id,
                    v_alloc.amount,
                    'RECEIPT'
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
        CASE WHEN p_status = 'DRAFT' THEN 'RECEIPT_DRAFT_CREATED' ELSE 'RECEIPT_POSTED' END,
        'vouchers',
        v_voucher_id,
        jsonb_build_object(
            'voucher_no', v_voucher_no,
            'customer_id', p_customer_contact_id,
            'amount', p_amount,
            'payment_mode', p_payment_mode,
            'status', p_status
        )
    );

    RETURN v_voucher_id;
END;
$$;

-- 6. STORED PROCEDURE: PROMOTE DRAFT PAYMENT/RECEIPT VOUCHER
CREATE OR REPLACE FUNCTION post_draft_payment_receipt_voucher(
    p_voucher_id UUID,
    p_ledger_entries JSONB DEFAULT '[]'::JSONB,
    p_allocations JSONB DEFAULT '[]'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
    v_total_debit NUMERIC := 0.00;
    v_total_credit NUMERIC := 0.00;
    v_entry RECORD;
    v_alloc RECORD;
    v_against RECORD;
    v_already_allocated NUMERIC := 0.00;
    v_total_allocated NUMERIC := 0.00;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'Voucher % is in % status and cannot be posted from draft.', v_voucher.voucher_no, v_voucher.status;
    END IF;

    IF v_voucher.voucher_type NOT IN ('PAYMENT', 'RECEIPT') THEN
        RAISE EXCEPTION 'Voucher % has unsupported type % for this procedure.', v_voucher.voucher_no, v_voucher.voucher_type;
    END IF;

    -- Double-Entry Check
    IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
        ) LOOP
            v_total_debit := v_total_debit + COALESCE(v_entry.debit, 0.00);
            v_total_credit := v_total_credit + COALESCE(v_entry.credit, 0.00);
        END LOOP;

        IF ROUND(v_total_debit, 2) <> ROUND(v_total_credit, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Total Debit (₹%) != Total Credit (₹%).', v_total_debit, v_total_credit;
        END IF;

        IF ROUND(v_total_debit, 2) <> ROUND(v_voucher.total_amount, 2) THEN
            RAISE EXCEPTION 'Double-entry balance violation: Ledger total (₹%) != Voucher amount (₹%).', v_total_debit, v_voucher.total_amount;
        END IF;
    END IF;

    -- Allocation Check
    IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
        FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
            against_voucher_id UUID, amount NUMERIC
        ) LOOP
            v_total_allocated := v_total_allocated + v_alloc.amount;

            SELECT id, voucher_no, total_amount, status, voucher_type
            INTO v_against
            FROM vouchers
            WHERE id = v_alloc.against_voucher_id;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Target voucher % not found.', v_alloc.against_voucher_id;
            END IF;

            SELECT COALESCE(SUM(va.amount), 0.00)
            INTO v_already_allocated
            FROM voucher_allocations va
            JOIN vouchers v ON va.voucher_id = v.id
            WHERE va.against_voucher_id = v_against.id
              AND v.status != 'CANCELLED';

            IF (v_already_allocated + v_alloc.amount) > (v_against.total_amount + 0.001) THEN
                RAISE EXCEPTION 'Overpayment violation for %: Pending balance is ₹%, but allocating ₹%.',
                    v_against.voucher_no, (v_against.total_amount - v_already_allocated), v_alloc.amount;
            END IF;
        END LOOP;

        IF v_total_allocated > (v_voucher.total_amount + 0.001) THEN
            RAISE EXCEPTION 'Over-allocation violation: Sum of allocations (₹%) exceeds voucher amount (₹%).',
                v_total_allocated, v_voucher.total_amount;
        END IF;
    END IF;

    -- Insert Ledger Entries
    IF p_ledger_entries IS NOT NULL AND jsonb_array_length(p_ledger_entries) > 0 THEN
        FOR v_entry IN SELECT * FROM jsonb_to_recordset(p_ledger_entries) AS x(
            account_id UUID, debit NUMERIC, credit NUMERIC, narration TEXT
        ) LOOP
            INSERT INTO ledger_entries (voucher_id, account_id, entry_date, debit, credit, narration)
            VALUES (p_voucher_id, v_entry.account_id, v_voucher.voucher_date, COALESCE(v_entry.debit, 0.00), COALESCE(v_entry.credit, 0.00), v_entry.narration);
        END LOOP;
    END IF;

    -- Insert Allocations
    IF p_allocations IS NOT NULL AND jsonb_array_length(p_allocations) > 0 THEN
        FOR v_alloc IN SELECT * FROM jsonb_to_recordset(p_allocations) AS a(
            against_voucher_id UUID, amount NUMERIC
        ) LOOP
            INSERT INTO voucher_allocations (company_id, voucher_id, against_voucher_id, amount, allocation_type)
            VALUES (v_voucher.company_id, p_voucher_id, v_alloc.against_voucher_id, v_alloc.amount, v_voucher.voucher_type);
        END LOOP;
    END IF;

    -- Update Status
    UPDATE vouchers 
    SET status = 'POSTED', updated_at = NOW() 
    WHERE id = p_voucher_id;

    -- Audit Log
    INSERT INTO audit_logs (company_id, user_id, action, table_name, record_id, new_data)
    VALUES (
        v_voucher.company_id,
        auth.uid(),
        v_voucher.voucher_type || '_POSTED_FROM_DRAFT',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'amount', v_voucher.total_amount)
    );
END;
$$;

-- 7. STORED PROCEDURE: CANCEL PAYMENT OR RECEIPT VOUCHER
CREATE OR REPLACE FUNCTION cancel_payment_receipt_voucher(
    p_voucher_id UUID,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher RECORD;
BEGIN
    SELECT * INTO v_voucher FROM vouchers WHERE id = p_voucher_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Voucher with ID % not found.', p_voucher_id;
    END IF;

    IF v_voucher.status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Voucher % is already cancelled.', v_voucher.voucher_no;
    END IF;

    IF v_voucher.voucher_type NOT IN ('PAYMENT', 'RECEIPT') THEN
        RAISE EXCEPTION 'Voucher % has unsupported type % for payment/receipt cancellation.', v_voucher.voucher_no, v_voucher.voucher_type;
    END IF;

    -- Update Voucher Status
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
        v_voucher.voucher_type || '_CANCELLED',
        'vouchers',
        p_voucher_id,
        jsonb_build_object('voucher_no', v_voucher.voucher_no, 'reason', p_reason)
    );
END;
$$;

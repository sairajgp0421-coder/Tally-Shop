-- ============================================================================
-- Migration: 20260905000012_party_accounting_behavior.sql
-- Description: Phase A4 — Customer / Supplier Accounting Behavior
-- Authoritative Invariants:
--   1. Role-based Transaction Eligibility:
--      CUSTOMER -> Sales, Credit Note, Receipt (Receivable)
--      SUPPLIER -> Purchase, Debit Note, Payment (Payable)
--      BOTH     -> Sales, Purchase, Receipts, Payments (Single Authoritative Ledger)
--   2. Inactive parties are excluded from active transaction creation
--   3. Safe role transitions preventing invalid historical down-scoping
--   4. Business isolation on party selection and transaction posting
-- ============================================================================

-- 1. Function: Get Eligible Parties for a Transaction Type
CREATE OR REPLACE FUNCTION get_eligible_parties_for_transaction(
    p_company_id UUID,
    p_transaction_type TEXT
)
RETURNS TABLE (
    id UUID,
    name VARCHAR(255),
    contact_type VARCHAR(20),
    mobile VARCHAR(20),
    gstin VARCHAR(15),
    ledger_account_id UUID,
    credit_limit NUMERIC,
    opening_balance NUMERIC,
    opening_balance_type VARCHAR(2),
    is_active BOOLEAN
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_type TEXT := UPPER(TRIM(p_transaction_type));
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.name,
        c.contact_type,
        c.mobile,
        c.gstin,
        c.ledger_account_id,
        c.credit_limit,
        c.opening_balance,
        c.opening_balance_type,
        c.is_active
    FROM contacts c
    WHERE c.company_id = p_company_id
      AND c.is_active = TRUE
      AND (
          -- Sales / Inflow transactions: CUSTOMER or BOTH
          (v_clean_type IN ('SALE', 'SALES', 'CREDIT_NOTE', 'RECEIPT') AND c.contact_type IN ('CUSTOMER', 'BOTH'))
          OR
          -- Purchase / Outflow transactions: SUPPLIER or BOTH
          (v_clean_type IN ('PURCHASE', 'PURCHASES', 'DEBIT_NOTE', 'PAYMENT') AND c.contact_type IN ('SUPPLIER', 'BOTH'))
          OR
          -- Generic / Any transaction (for dual or flexible lookups)
          (v_clean_type NOT IN ('SALE', 'SALES', 'CREDIT_NOTE', 'RECEIPT', 'PURCHASE', 'PURCHASES', 'DEBIT_NOTE', 'PAYMENT'))
      )
    ORDER BY c.name ASC;
END;
$$;

-- 2. Function: Validate Party Transaction Eligibility
CREATE OR REPLACE FUNCTION validate_party_transaction_eligibility(
    p_company_id UUID,
    p_contact_id UUID,
    p_voucher_type TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_contact RECORD;
    v_clean_type TEXT := UPPER(TRIM(p_voucher_type));
BEGIN
    IF p_contact_id IS NULL THEN
        RETURN TRUE; -- Optional contact (e.g. cash sale/purchase)
    END IF;

    SELECT id, company_id, contact_type, is_active 
    INTO v_contact
    FROM contacts
    WHERE id = p_contact_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Party with ID % does not exist.', p_contact_id;
    END IF;

    IF v_contact.company_id <> p_company_id THEN
        RAISE EXCEPTION 'Business isolation violation: Party % belongs to another company.', p_contact_id;
    END IF;

    IF NOT v_contact.is_active THEN
        RAISE EXCEPTION 'Inactive party violation: Party "%" is inactive and cannot be used for new transactions.', p_contact_id;
    END IF;

    IF v_clean_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT') AND v_contact.contact_type NOT IN ('CUSTOMER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party is a % and cannot be used in a % transaction (Customer or Both required).', v_contact.contact_type, v_clean_type;
    END IF;

    IF v_clean_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT') AND v_contact.contact_type NOT IN ('SUPPLIER', 'BOTH') THEN
        RAISE EXCEPTION 'Role eligibility violation: Party is a % and cannot be used in a % transaction (Supplier or Both required).', v_contact.contact_type, v_clean_type;
    END IF;

    RETURN TRUE;
END;
$$;

-- 3. Trigger: Enforce Party Eligibility on Voucher Creation
CREATE OR REPLACE FUNCTION trg_fn_validate_voucher_contact_eligibility()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.contact_id IS NOT NULL THEN
        PERFORM validate_party_transaction_eligibility(NEW.company_id, NEW.contact_id, NEW.voucher_type);
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_vouchers_validate_contact_eligibility ON vouchers;
CREATE TRIGGER trg_vouchers_validate_contact_eligibility
    BEFORE INSERT ON vouchers
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_validate_voucher_contact_eligibility();

-- 4. Function: Check If Party Role Can Be Safely Changed
CREATE OR REPLACE FUNCTION can_safely_change_party_role(
    p_party_id UUID,
    p_new_role TEXT
)
RETURNS TABLE (
    can_change BOOLEAN,
    reason TEXT,
    conflicting_voucher_count INT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_curr_role TEXT;
    v_new_clean TEXT := UPPER(TRIM(p_new_role));
    v_sales_count INT := 0;
    v_purchase_count INT := 0;
BEGIN
    SELECT contact_type INTO v_curr_role FROM contacts WHERE id = p_party_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Party does not exist.', 0;
        RETURN;
    END IF;

    -- If role is unchanged or upgrading to BOTH, it is always safe!
    IF v_curr_role = v_new_clean OR v_new_clean = 'BOTH' THEN
        RETURN QUERY SELECT TRUE, 'Safe role transition.', 0;
        RETURN;
    END IF;

    -- If changing from BOTH to CUSTOMER, check if any Purchase/Debit Note/Payment transactions exist
    IF v_curr_role = 'BOTH' AND v_new_clean = 'CUSTOMER' THEN
        SELECT COUNT(*) INTO v_purchase_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT');

        IF v_purchase_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot demote dual-role party to Customer only because ' || v_purchase_count || ' purchase/payment transaction(s) exist.', 
                v_purchase_count;
            RETURN;
        END IF;
    END IF;

    -- If changing from BOTH to SUPPLIER, check if any Sales/Credit Note/Receipt transactions exist
    IF v_curr_role = 'BOTH' AND v_new_clean = 'SUPPLIER' THEN
        SELECT COUNT(*) INTO v_sales_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT');

        IF v_sales_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot demote dual-role party to Supplier only because ' || v_sales_count || ' sales/receipt transaction(s) exist.', 
                v_sales_count;
            RETURN;
        END IF;
    END IF;

    -- If changing direct CUSTOMER to SUPPLIER or vice versa, check conflicting vouchers
    IF v_curr_role = 'CUSTOMER' AND v_new_clean = 'SUPPLIER' THEN
        SELECT COUNT(*) INTO v_sales_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('SALE', 'CREDIT_NOTE', 'RECEIPT');

        IF v_sales_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot change Customer with ' || v_sales_count || ' sales transaction(s) to Supplier only. Promote to BOTH instead.', 
                v_sales_count;
            RETURN;
        END IF;
    END IF;

    IF v_curr_role = 'SUPPLIER' AND v_new_clean = 'CUSTOMER' THEN
        SELECT COUNT(*) INTO v_purchase_count
        FROM vouchers
        WHERE contact_id = p_party_id 
          AND voucher_type IN ('PURCHASE', 'DEBIT_NOTE', 'PAYMENT');

        IF v_purchase_count > 0 THEN
            RETURN QUERY SELECT FALSE, 
                'Cannot change Supplier with ' || v_purchase_count || ' purchase transaction(s) to Customer only. Promote to BOTH instead.', 
                v_purchase_count;
            RETURN;
        END IF;
    END IF;

    RETURN QUERY SELECT TRUE, 'Safe role transition.', 0;
END;
$$;

-- 5. Stored Procedure: Safely Change Party Role
CREATE OR REPLACE FUNCTION change_party_role(
    p_company_id UUID,
    p_party_id UUID,
    p_new_role TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_safety RECORD;
BEGIN
    SELECT * INTO v_safety FROM can_safely_change_party_role(p_party_id, p_new_role);

    IF NOT v_safety.can_change THEN
        RAISE EXCEPTION 'Role transition blocked: %', v_safety.reason;
    END IF;

    UPDATE contacts
    SET contact_type = UPPER(TRIM(p_new_role)),
        updated_at = NOW()
    WHERE id = p_party_id AND company_id = p_company_id;
END;
$$;

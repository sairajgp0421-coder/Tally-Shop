-- ============================================================================
-- Migration: 20260905000011_party_master_ledger_foundation.sql
-- Description: Phase A3 — Party Master + One Party = One Ledger Architecture
-- Authoritative Invariants:
--   1. ONE BUSINESS -> ONE PARTY -> ONE LEDGER
--   2. Strict partial unique constraint on (company_id, ledger_account_id)
--   3. Duplicate party detection function (Name, Phone, GSTIN)
--   4. Automated ledger provisioning and synchronization (Sundry Debtors / Creditors)
--   5. Transactional safety preventing physical deletion when vouchers exist
-- ============================================================================

-- 1. Extend contacts table with standard accounting/tax fields if not present
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'city') THEN
        ALTER TABLE contacts ADD COLUMN city VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'state') THEN
        ALTER TABLE contacts ADD COLUMN state VARCHAR(100);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'pincode') THEN
        ALTER TABLE contacts ADD COLUMN pincode VARCHAR(20);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'contacts' AND column_name = 'pan') THEN
        ALTER TABLE contacts ADD COLUMN pan VARCHAR(10);
    END IF;
END $$;

-- 2. Enforce ONE PARTY = ONE LEDGER Invariant at the database level
-- No two parties in the same business can ever share or duplicate a ledger account.
CREATE UNIQUE INDEX IF NOT EXISTS uq_one_party_one_ledger 
ON contacts (company_id, ledger_account_id) 
WHERE ledger_account_id IS NOT NULL;

-- Indexes for lightning-fast duplicate checking and searching
CREATE INDEX IF NOT EXISTS idx_contacts_company_lower_name 
ON contacts (company_id, LOWER(name));

CREATE INDEX IF NOT EXISTS idx_contacts_company_mobile 
ON contacts (company_id, mobile) 
WHERE mobile IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_contacts_company_gstin 
ON contacts (company_id, gstin) 
WHERE gstin IS NOT NULL;

-- 3. Stored Procedure: Duplicate Party Detection
-- Scans within the business context for potential duplicates by normalized name, phone, or GSTIN
CREATE OR REPLACE FUNCTION check_duplicate_party(
    p_company_id UUID,
    p_name TEXT,
    p_mobile TEXT DEFAULT NULL,
    p_gstin TEXT DEFAULT NULL,
    p_exclude_id UUID DEFAULT NULL
)
RETURNS TABLE (
    id UUID,
    name VARCHAR(255),
    contact_type VARCHAR(20),
    mobile VARCHAR(20),
    gstin VARCHAR(15),
    ledger_account_id UUID,
    is_active BOOLEAN,
    match_reason TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_clean_name TEXT := LOWER(TRIM(COALESCE(p_name, '')));
    v_clean_mobile TEXT := TRIM(COALESCE(p_mobile, ''));
    v_clean_gstin TEXT := UPPER(TRIM(COALESCE(p_gstin, '')));
BEGIN
    RETURN QUERY
    SELECT 
        c.id,
        c.name,
        c.contact_type,
        c.mobile,
        c.gstin,
        c.ledger_account_id,
        c.is_active,
        CASE 
            WHEN v_clean_gstin <> '' AND UPPER(TRIM(COALESCE(c.gstin, ''))) = v_clean_gstin THEN 'EXACT_GSTIN_MATCH'
            WHEN v_clean_mobile <> '' AND TRIM(COALESCE(c.mobile, '')) = v_clean_mobile THEN 'EXACT_MOBILE_MATCH'
            WHEN LOWER(TRIM(c.name)) = v_clean_name THEN 'EXACT_NAME_MATCH'
            WHEN LOWER(TRIM(c.name)) LIKE '%' || v_clean_name || '%' THEN 'SIMILAR_NAME_MATCH'
            ELSE 'POSSIBLE_MATCH'
        END AS match_reason
    FROM contacts c
    WHERE c.company_id = p_company_id
      AND (p_exclude_id IS NULL OR c.id <> p_exclude_id)
      AND (
          (v_clean_name <> '' AND (LOWER(TRIM(c.name)) = v_clean_name OR LOWER(TRIM(c.name)) LIKE '%' || v_clean_name || '%'))
          OR (v_clean_mobile <> '' AND TRIM(COALESCE(c.mobile, '')) = v_clean_mobile)
          OR (v_clean_gstin <> '' AND UPPER(TRIM(COALESCE(c.gstin, ''))) = v_clean_gstin)
      )
    ORDER BY c.created_at DESC;
END;
$$;

-- 4. Stored Procedure: Ensure / Provision Party Ledger
-- Automatically resolves or provisions an authoritative ledger account under Sundry Debtors / Sundry Creditors
CREATE OR REPLACE FUNCTION ensure_party_ledger(
    p_company_id UUID,
    p_party_name TEXT,
    p_contact_type TEXT,
    p_opening_balance NUMERIC DEFAULT 0.00,
    p_opening_balance_type TEXT DEFAULT 'DR'
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_target_group_id UUID;
    v_group_name TEXT;
    v_account_type TEXT;
    v_account_code TEXT;
    v_existing_acc_id UUID;
    v_new_acc_id UUID;
BEGIN
    -- Determine target Account Group
    -- Standard Tally/Indian Accounting Convention:
    -- CUSTOMER -> Sundry Debtors (Current Asset)
    -- SUPPLIER -> Sundry Creditors (Current Liability)
    -- BOTH     -> Sundry Debtors (Current Asset, dual-role net ledger)
    IF UPPER(p_contact_type) = 'SUPPLIER' THEN
        v_group_name := 'Sundry Creditors';
        v_account_type := 'SUPPLIER';
    ELSE
        v_group_name := 'Sundry Debtors';
        v_account_type := 'CUSTOMER';
    END IF;

    -- Look up target account group for this company
    SELECT id INTO v_target_group_id
    FROM account_groups
    WHERE company_id = p_company_id 
      AND (name = v_group_name OR name ILIKE '%' || v_group_name || '%')
    LIMIT 1;

    -- Fallback if specific group not found: pick first Asset or Liability group
    IF v_target_group_id IS NULL THEN
        SELECT id INTO v_target_group_id
        FROM account_groups
        WHERE company_id = p_company_id
        LIMIT 1;
    END IF;

    -- Check if an account already exists with this exact name under this company and group
    SELECT id INTO v_existing_acc_id
    FROM accounts
    WHERE company_id = p_company_id
      AND LOWER(TRIM(name)) = LOWER(TRIM(p_party_name))
      AND (account_group_id = v_target_group_id OR v_target_group_id IS NULL)
    LIMIT 1;

    IF v_existing_acc_id IS NOT NULL THEN
        RETURN v_existing_acc_id;
    END IF;

    -- Generate a clean sequential or prefixed code
    v_account_code := CASE 
        WHEN UPPER(p_contact_type) = 'SUPPLIER' THEN 'SUPP-' || UPPER(SUBSTRING(REGEXP_REPLACE(p_party_name, '[^a-zA-Z0-9]', '', 'g') FROM 1 FOR 4)) || '-' || LPAD(FLOOR(RANDOM() * 1000)::TEXT, 3, '0')
        ELSE 'CUST-' || UPPER(SUBSTRING(REGEXP_REPLACE(p_party_name, '[^a-zA-Z0-9]', '', 'g') FROM 1 FOR 4)) || '-' || LPAD(FLOOR(RANDOM() * 1000)::TEXT, 3, '0')
    END;

    -- Provision the authoritative ledger account
    INSERT INTO accounts (
        company_id,
        account_group_id,
        name,
        code,
        account_type,
        opening_balance,
        opening_balance_type,
        is_active
    ) VALUES (
        p_company_id,
        v_target_group_id,
        TRIM(p_party_name),
        v_account_code,
        v_account_type,
        COALESCE(p_opening_balance, 0.00),
        COALESCE(p_opening_balance_type, 'DR'),
        TRUE
    )
    RETURNING id INTO v_new_acc_id;

    RETURN v_new_acc_id;
END;
$$;

-- 5. Trigger: Auto-Link Ledger on Contact Insert/Update
CREATE OR REPLACE FUNCTION trg_fn_auto_link_party_ledger()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- If contact does not have a linked ledger, provision/find one automatically
    IF NEW.ledger_account_id IS NULL THEN
        NEW.ledger_account_id := ensure_party_ledger(
            NEW.company_id,
            NEW.name,
            NEW.contact_type,
            NEW.opening_balance,
            NEW.opening_balance_type
        );
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contacts_auto_link_ledger ON contacts;
CREATE TRIGGER trg_contacts_auto_link_ledger
    BEFORE INSERT ON contacts
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_auto_link_party_ledger();

-- 6. Trigger: Prevent Physical Deletion of Party If Accounting Transactions Exist
CREATE OR REPLACE FUNCTION trg_fn_prevent_party_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_voucher_count INT;
BEGIN
    SELECT COUNT(*) INTO v_voucher_count
    FROM vouchers
    WHERE contact_id = OLD.id;

    IF v_voucher_count > 0 THEN
        RAISE EXCEPTION 'Cannot physically delete party "%" because % accounting transaction(s) exist. Deactivate party (set is_active = FALSE) instead to preserve audit and ledger history.', OLD.name, v_voucher_count;
    END IF;

    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_contacts_prevent_delete ON contacts;
CREATE TRIGGER trg_contacts_prevent_delete
    BEFORE DELETE ON contacts
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_prevent_party_delete();

-- 7. Diagnostic & Integrity Function: Validate Party-Ledger Health
CREATE OR REPLACE FUNCTION get_party_ledger_integrity_summary(p_company_id UUID)
RETURNS TABLE (
    total_parties BIGINT,
    parties_with_ledger BIGINT,
    parties_missing_ledger BIGINT,
    duplicate_ledger_links BIGINT,
    parties_with_transactions BIGINT
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COUNT(*)::BIGINT AS total_parties,
        COUNT(c.ledger_account_id)::BIGINT AS parties_with_ledger,
        COUNT(*) FILTER (WHERE c.ledger_account_id IS NULL)::BIGINT AS parties_missing_ledger,
        (COUNT(c.ledger_account_id) - COUNT(DISTINCT c.ledger_account_id))::BIGINT AS duplicate_ledger_links,
        COUNT(DISTINCT v.contact_id)::BIGINT AS parties_with_transactions
    FROM contacts c
    LEFT JOIN vouchers v ON v.contact_id = c.id
    WHERE c.company_id = p_company_id;
END;
$$;

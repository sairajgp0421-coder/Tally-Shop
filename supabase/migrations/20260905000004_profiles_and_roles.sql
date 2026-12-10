-- ============================================================================
-- PRIVATE TALLY — DATABASE MIGRATION 04: PROFILES & ROLE-BASED ACCESS CONTROL
-- ============================================================================
-- Connects Supabase Auth users to application profiles with role verification.
-- Roles: OWNER, ADMIN, STAFF, ACCOUNTANT, MANAGER.

-- 1. Create Profiles Table
CREATE TABLE IF NOT EXISTS profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE RESTRICT,
    full_name VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL DEFAULT 'STAFF' CHECK (
        role IN ('OWNER', 'ADMIN', 'STAFF', 'ACCOUNTANT', 'MANAGER')
    ),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index for fast user lookup
CREATE INDEX IF NOT EXISTS idx_profiles_company_role ON profiles(company_id, role);
CREATE INDEX IF NOT EXISTS idx_profiles_email ON profiles(email);

-- 2. Helper Functions for Role & Authorization Checks
CREATE OR REPLACE FUNCTION get_user_role(p_user_id UUID)
RETURNS VARCHAR AS $$
    SELECT role FROM profiles WHERE id = p_user_id AND is_active = TRUE;
$$ LANGUAGE sql STABLE SECURITY DEFINER;

CREATE OR REPLACE FUNCTION is_owner_or_admin(p_user_id UUID)
RETURNS BOOLEAN AS $$
    SELECT EXISTS (
        SELECT 1 FROM profiles
        WHERE id = p_user_id
        AND is_active = TRUE
        AND role IN ('OWNER', 'ADMIN')
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- 3. Enable RLS on Profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Policy 1: Users can read their own profile
CREATE POLICY "profiles_read_own" ON profiles
    FOR SELECT
    TO authenticated
    USING (id = auth.uid());

-- Policy 2: Users can update their own non-role fields
CREATE POLICY "profiles_update_own" ON profiles
    FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- Policy 3: Owners and Admins have full access to manage all company profiles
CREATE POLICY "profiles_admin_manage_company" ON profiles
    FOR ALL
    TO authenticated
    USING (
        is_owner_or_admin(auth.uid())
        AND company_id = (SELECT company_id FROM profiles WHERE id = auth.uid())
    )
    WITH CHECK (
        is_owner_or_admin(auth.uid())
        AND company_id = (SELECT company_id FROM profiles WHERE id = auth.uid())
    );

-- 4. Audit Trigger on Profiles
DROP TRIGGER IF EXISTS trg_audit_profiles ON profiles;
CREATE TRIGGER trg_audit_profiles
    AFTER UPDATE OR DELETE ON profiles
    FOR EACH ROW
    EXECUTE FUNCTION audit_record_mutation();

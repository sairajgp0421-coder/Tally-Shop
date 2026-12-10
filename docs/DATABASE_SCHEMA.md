# Database Schema & Migration Control Document — Tally Shop

This document provides a comprehensive technical reference for the PostgreSQL / Supabase database architecture, migration sequence, schema definitions, and security policies for **Tally Shop**.

---

## 1. Migration History & Versioning

| Migration ID | File Name | Description |
| :--- | :--- | :--- |
| **001** | `20260905000001_initial_schema.sql` | Core schema: `companies`, `financial_years`, `account_groups`, `accounts`, `products`, `vouchers`, `ledger_entries`. |
| **002** | `20260905000002_rls_policies.sql` | Row-Level Security (RLS) policies enforcing multi-tenant isolation by `company_id`. |
| **003** | `20260905000003_atomic_functions.sql` | Atomic document sequence generator and financial balance audit functions. |
| **004** | `20260905000004_profiles_and_roles.sql` | `user_profiles` schema and role enum (`OWNER`, `ADMIN`, `ACCOUNTANT`, `STAFF`). |
| **005** | `20260905000005_master_data_enhancements.sql` | Enhanced `categories`, `units`, `tax_rates`, and `contacts` (parties). |
| **006** | `20260905000006_voucher_engine_enhancements.sql` | Multi-type voucher posting stored procedure, ledger verification, and voucher items. |
| **007** | `20260905000007_inventory_and_analytics_engine.sql` | `inventory_movements`, stock balance calculation, FIFO/Weighted average valuation routines. |
| **008** | `20260905000008_reporting_and_financial_statements.sql` | Financial statement stored procedures: Trial Balance, Profit & Loss, Balance Sheet views. |
| **009** | `20260905000009_audit_settings_backup_system.sql` | `audit_logs` immutability trigger, `app_settings` JSONB store, and `backup_metadata`. |

---

## 2. Core Tables & Schema Specifications

### `companies`
Tenant company profile and configuration:
* `id` (`UUID`, PK): Unique company identifier.
* `legal_name` (`VARCHAR(255)`, NOT NULL): Registered business entity name.
* `trade_name` (`VARCHAR(255)`): Brand/shop front name.
* `gstin` (`VARCHAR(15)`): Indian Goods & Services Tax identification number.
* `currency_code` (`VARCHAR(5)`, DEFAULT `'INR'`): Base operational currency.
* `is_active` (`BOOLEAN`, DEFAULT `TRUE`): Operational state.
* `created_at`, `updated_at` (`TIMESTAMPTZ`).

### `accounts` & `account_groups`
Hierarchical chart of accounts tree:
* `id` (`UUID`, PK): Account identifier.
* `company_id` (`UUID`, FK `companies.id`, NOT NULL).
* `account_group_id` (`UUID`, FK `account_groups.id`, NOT NULL).
* `name` (`VARCHAR(255)`, NOT NULL): Unique ledger name within company.
* `code` (`VARCHAR(50)`): Short accounting identifier.
* `account_type` (`VARCHAR(50)`, NOT NULL): Enum (`ASSET`, `LIABILITY`, `INCOME`, `EXPENSE`, `BANK`, `CASH`).
* `opening_balance` (`NUMERIC(15,2)`, DEFAULT `0.00`): Starting ledger position.
* `opening_balance_type` (`VARCHAR(2)`, DEFAULT `'DR'`): Debit (`DR`) or Credit (`CR`).

### `products` & `inventory_movements`
Perpetual stock ledger and item master:
* `products`:
  * `id` (`UUID`, PK).
  * `company_id` (`UUID`, FK `companies.id`).
  * `category_id` (`UUID`, FK `categories.id`).
  * `unit_id` (`UUID`, FK `units.id`).
  * `tax_rate_id` (`UUID`, FK `tax_rates.id`).
  * `name` (`VARCHAR(255)`, NOT NULL).
  * `sku`, `hsn_code` (`VARCHAR(50)`).
  * `purchase_price`, `selling_price` (`NUMERIC(15,2)`).
  * `opening_quantity`, `minimum_stock` (`NUMERIC(15,3)`).
* `inventory_movements`:
  * `id` (`UUID`, PK).
  * `product_id` (`UUID`, FK `products.id`).
  * `voucher_id` (`UUID`, FK `vouchers.id`).
  * `movement_type` (`VARCHAR(50)`): `PURCHASE`, `SALE`, `ADJUSTMENT`.
  * `quantity` (`NUMERIC(15,3)`): Positive for stock additions, negative for stock outflows.
  * `unit_rate`, `total_value` (`NUMERIC(15,2)`).

### `vouchers` & `ledger_entries`
Double-entry transactional ledger:
* `vouchers`:
  * `id` (`UUID`, PK).
  * `company_id` (`UUID`, FK `companies.id`).
  * `voucher_type` (`VARCHAR(50)`): `SALE`, `PURCHASE`, `PAYMENT`, `RECEIPT`, `CONTRA`, `JOURNAL`, `EXPENSE`.
  * `voucher_no` (`VARCHAR(100)`, UNIQUE within company/year).
  * `voucher_date` (`DATE`, NOT NULL).
  * `total_amount` (`NUMERIC(15,2)`, NOT NULL).
  * `status` (`VARCHAR(20)`, DEFAULT `'POSTED'`).
* `ledger_entries`:
  * `id` (`UUID`, PK).
  * `voucher_id` (`UUID`, FK `vouchers.id`, CASCADE).
  * `account_id` (`UUID`, FK `accounts.id`).
  * `debit`, `credit` (`NUMERIC(15,2)`, NOT NULL).
  * Constraint: `debit >= 0 AND credit >= 0 AND (debit > 0 OR credit > 0)`.

### `audit_logs`
Immutable compliance and activity journal:
* `id` (`UUID`, PK).
* `company_id` (`UUID`, FK `companies.id`).
* `user_name` (`VARCHAR(100)`).
* `module` (`VARCHAR(50)`): `Transactions`, `Inventory`, `Masters`, `Settings`, `Migration`.
* `action` (`VARCHAR(50)`): `CREATE`, `UPDATE`, `POST`, `RESTORE`.
* `old_data`, `new_data` (`JSONB`): Delta inspection payload.
* `diff_summary` (`TEXT`): Human-readable operational description.
* `created_at` (`TIMESTAMPTZ`, DEFAULT `NOW()`).

---

## 3. Database Triggers & Stored Procedures

1. **`enforce_audit_immutability()`**:
   * Fires: `BEFORE UPDATE OR DELETE ON audit_logs`.
   * Action: Throws exception `CANNOT_MODIFY_AUDIT_LOGS`, strictly prohibiting altering historical compliance trails.
2. **`generate_concurrency_safe_number(p_company_id, p_type)`**:
   * Uses `pg_advisory_xact_lock` to atomically generate sequential invoice/bill numbers (`SAL-000001`, `PUR-000001`, `CTR-000001`) preventing race conditions across multiple counters.
3. **`validate_system_integrity(p_company_id)`**:
   * Server-side stored procedure checking:
     * $\sum \text{Debits} = \sum \text{Credits}$ across all vouchers.
     * Identifying orphan ledger lines or orphan inventory movements.
     * Identifying negative stock occurrences.

---

## 4. Row-Level Security (RLS) Policy Architecture
Every table has RLS enabled (`ALTER TABLE ... ENABLE ROW LEVEL SECURITY`):
* `company_isolation_policy`:
  `USING (company_id = (auth.jwt() ->> 'company_id')::UUID)`
  `WITH CHECK (company_id = (auth.jwt() ->> 'company_id')::UUID)`
Ensures that no client query can read, insert, update, or delete data belonging to another business tenant.

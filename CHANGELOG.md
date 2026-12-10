# Changelog — Tally Shop

All notable changes to the **Tally Shop** accounting and inventory platform are documented in this file.
The project adheres strictly to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) (`MAJOR.MINOR.PATCH`).

---

## [1.0.0] — 2026-09-05 (Production Release)

### Added
- **Core Architecture & Design System**: Dark-themed enterprise desktop/web UI inspired by modern Tally interfaces with responsive typography, curated palette, and keyboard navigation.
- **Database & Row-Level Security**: 9 versioned PostgreSQL migrations enforcing tenant isolation by `company_id`, foreign key constraints, atomic sequence generation, and append-only audit triggers.
- **Authentication & RBAC**: Multi-user authentication with distinct roles (`Owner`, `Admin`, `Accountant`, `Staff`) and routing route-guards.
- **Master Data Catalog**: Complete management for Products, Categories, Units of Measure, Tax Rates, Customers (`SUNDRY_DEBTORS`), Suppliers (`SUNDRY_CREDITORS`), and hierarchical Chart of Accounts with automatic ledger account linkage.
- **Central Accounting Engine**: Strict double-entry posting engine enforcing $\sum \text{Debits} = \sum \text{Credits}$, multi-line journals, and financial year locking.
- **Real-Time Inventory Engine**: Stock movements linked to transactions ($\text{Closing} = \text{Opening} + \text{In} - \text{Out}$), valuation calculation, and negative stock controls.
- **Voucher Subsystem**: Sales Invoices (`SAL-`), Purchase Bills (`PUR-`), Receipts (`REC-`), Payments (`PAY-`), Contra Transfers (`CTR-`), Journals (`JRN-`), and Expenses (`EXP-`).
- **GST & Tax Engine**: Automated CGST, SGST, IGST calculations, HSN/SAC code tracking, and GSTIN validation.
- **Business Dashboard**: Executive overview featuring real-time Sales KPIs, Outstandings, Liquidity strip (Cash & Bank), and quick launchers.
- **Reporting & PDF System**: On-screen registers and vector PDF generation for Trial Balance, Profit & Loss, Balance Sheet, Day Book, Cash Book, Bank Book, and print-ready Tax Invoices.
- **Audit & System Administration**: Immutable audit trail, application policies configuration, and cryptographic SHA-256 backup archives with automated pre-restore safety snapshots.
- **Data Migration & Go-Live Cutover**: Controlled CSV/Excel import wizard, column auto-mapping, double-entry opening balance verification, reconciliation matrix, and dual-run checklists.
- **Continuous Maintenance & Monitoring Hub**: Application version registry, business anomaly detection, accounting/inventory health auditing, error logging, and disaster recovery SOPs.

### Improved
- Direct keyboard shortcuts: `F1` Dashboard, `F8` Sales, `F9` Purchase, `F6` Receipt, `F5` Payment, `F4` Contra, `F7` Journal, `F10` Expense.
- Tree-shaken font assets resulting in a 98%+ reduction in binary footprint.
- Zero-latency local repository layer with seamless offline/mock fallbacks.

### Security
- Cryptographic SHA-256 checksum validation for all backup and restore archives with bit-level tamper rejection.
- Database triggers rejecting `UPDATE` or `DELETE` operations on historical audit records.
- Complete separation of roles preventing counter staff from modifying accounting ledgers, GST filings, or system settings.

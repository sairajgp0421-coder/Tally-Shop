# Tally Shop — System Structure & Architectural Blueprint
**A Plain-English Operational & Technical Guide for Business Owners and Stakeholders**

---

## Executive Summary: What is Tally Shop?

**Tally Shop** is a modern, high-speed, desktop-and-web business management software designed for retail and wholesale businesses. It combines the familiar keyboard shortcuts and accounting principles of traditional systems like Tally with the clean visual interface and multi-platform accessibility of modern apps.

### The 3 Core Promises of the Software:
1. **Mathematical Accuracy (Strict Double-Entry)**: No money or stock enters or leaves the system without a documented reason. Debits and credits always balance to the exact cent/paisa.
2. **Real-Time Stock Synchronization (Perpetual Inventory)**: When an item is sold at the billing counter, stock decreases immediately, purchase costs are calculated, and profit numbers update instantly.
3. **Security & Compliance**: Every transaction is time-stamped and logged in an immutable audit trail. Staff can create sales invoices without being able to tamper with company accounting reports or change past records.

---

## 1. Folder & File Structure (Plain-English Map)

The project is built using Google's **Flutter** framework (allowing it to run on Windows, Mac, Linux, Web, and Mobile) with **Supabase / PostgreSQL** as its cloud and database backbone.

Here is what every directory and file in the codebase does:

```
tally_shop/
├── docs/                                # Technical & operational documentation
│   ├── DATABASE_SCHEMA.md               # Detailed database table & migration specs
│   ├── DISASTER_RECOVERY_SOP.md         # Emergency data restore and backup procedures
│   └── SYSTEM_STRUCTURE_DOCUMENT.md     # (This Document) Plain-English architectural manual
│
├── supabase/                            # Database setup and cloud scripts
│   └── migrations/                      # 9 sequential database migration scripts
│       ├── 001_initial_schema.sql       # Core company, accounts, products & voucher tables
│       ├── 002_rls_policies.sql         # Security rules ensuring companies cannot see each other's data
│       ├── 003_atomic_functions.sql     # Counter-safe invoice numbering (SAL-000001, etc.)
│       ├── 004_profiles_and_roles.sql   # User roles (Owner, Admin, Accountant, Staff)
│       ├── 005_master_data.sql          # Customer, supplier, category, and tax definitions
│       ├── 006_voucher_engine.sql       # Stored procedures that post transactions atomically
│       ├── 007_inventory_engine.sql     # Real-time stock movement & valuation calculations
│       ├── 008_reporting_engine.sql     # Instant Profit & Loss, Balance Sheet, and Trial Balance queries
│       └── 009_audit_and_backups.sql    # Un-deletable audit log & encrypted backup tables
│
├── lib/                                 # The entire Flutter application source code
│   ├── main.dart                        # Starting point of the app; loads configs & launches UI
│   │
│   ├── core/                            # Shared utilities and building blocks used everywhere
│   │   ├── constants/                   # Fixed values: app colors, shortcut keys, voucher types
│   │   ├── database/                    # Connection logic for Supabase & local offline fallbacks
│   │   ├── models/                      # Business data objects (Company, Product, Voucher, TaxRate)
│   │   ├── theme/                       # Visual design: dark/light theme, typography, color palette
│   │   ├── utils/                       # Formatting tools (dates, Indian Rupees currency, validations)
│   │   └── widgets/                     # Reusable visual elements (Buttons, Tables, Navigation bars)
│   │
│   ├── routing/                         # Traffic controller of the app
│   │   └── app_router.dart              # Directs users to pages and blocks unauthorized roles
│   │
│   └── features/                        # Dedicated functional business modules
│       ├── auth/                        # User login, passwords, session state, and permissions
│       ├── dashboard/                   # Home screen: sales graphs, profit KPIs, low-stock warnings
│       ├── masters/                     # Master registry: Products, Customers, Suppliers, Ledgers, Tax
│       ├── transactions/                # Fast voucher entry: Sales, Purchases, Receipts, Payments
│       ├── inventory/                   # Stock ledger, live item balances, and damage/loss adjustments
│       ├── accounting/                  # Financial statements: Day Book, Trial Balance, P&L, Balance Sheet
│       ├── gst/                         # Tax compliance reports (CGST, SGST, IGST summaries)
│       ├── reports/                     # PDF report generator and customer invoice printing
│       ├── settings/                    # Company profile, financial year management, audit viewer, backups
│       ├── migration/                   # Excel/CSV import tool for onboarding products and party balances
│       └── maintenance/                 # Health auditor: detects anomalies, checks balance integrity
│
├── pubspec.yaml                         # Project manifest, dependencies, and asset declarations
└── README.md                            # High-level developer introduction
```

---

## 2. High-Level Architecture

The software follows **Layered Clean Architecture**. This means the user interface, business rules, and database operations are separated into clean, organized layers. 

### Why does this matter to a business owner?
- **Speed & Stability**: If the internet disconnects, the system does not crash; it uses a safe local buffer.
- **Maintainability**: If the tax rates or user screens change, the underlying accounting math remains rock-solid and untouched.

```mermaid
graph TD
    subgraph UI_Layer ["1. Presentation Layer (What the User Sees & Interacts With)"]
        UI_Screens["Pages: Dashboard, Billing Screen (F8), Stock Ledger, Reports"]
        UI_Components["Components: Navigation Sidebar, Search Filters, Action Buttons"]
    end

    subgraph State_Layer ["2. State Management Layer (The Nervous System)"]
        Riverpod["Riverpod State Providers (Holds live screen data, active user session)"]
    end

    subgraph Domain_Layer ["3. Business Rules Layer (Accounting & Inventory Logic)"]
        DoubleEntryCheck["Double-Entry Rule Check (Sum of Debits MUST Equal Credits)"]
        StockCheck["Stock Availability Check (Prevents selling what is out of stock)"]
        RoleCheck["Role-Based Security Check (Is this user allowed to view this report?)"]
    end

    subgraph Data_Layer ["4. Repository & Storage Layer (The Memory)"]
        VoucherRepo["Voucher & Accounting Repositories"]
        InventoryRepo["Inventory & Movement Repositories"]
        SupabaseDB["Supabase PostgreSQL Cloud Database (Row-Level Security)"]
        OfflineMock["Local Offline Memory Cache (Resilient Fallback)"]
    end

    UI_Screens --> Riverpod
    UI_Components --> Riverpod
    Riverpod --> DoubleEntryCheck
    Riverpod --> StockCheck
    Riverpod --> RoleCheck
    DoubleEntryCheck --> VoucherRepo
    StockCheck --> InventoryRepo
    RoleCheck --> VoucherRepo
    VoucherRepo --> SupabaseDB
    VoucherRepo -. Offline Fallback .-> OfflineMock
    InventoryRepo --> SupabaseDB
    InventoryRepo -. Offline Fallback .-> OfflineMock
```

---

## 3. Database Structure & Core Entities

The database uses PostgreSQL (managed via Supabase). Every table is connected logically to maintain complete multi-tenant security and auditability.

```mermaid
erDiagram
    COMPANIES ||--o{ FINANCIAL_YEARS : has
    COMPANIES ||--o{ USER_PROFILES : employs
    COMPANIES ||--o{ ACCOUNT_GROUPS : defines
    ACCOUNT_GROUPS ||--o{ ACCOUNTS : categorizes
    COMPANIES ||--o{ CONTACTS : deals_with
    COMPANIES ||--o{ PRODUCTS : stocks
    COMPANIES ||--o{ VOUCHERS : records
    COMPANIES ||--o{ AUDIT_LOGS : audits

    CONTACTS ||--o| ACCOUNTS : linked_to_ledger
    PRODUCTS ||--o{ VOUCHER_ITEMS : sold_or_bought_in
    PRODUCTS ||--o{ INVENTORY_MOVEMENTS : tracked_by

    VOUCHERS ||--o{ VOUCHER_ITEMS : contains
    VOUCHERS ||--o{ LEDGER_ENTRIES : creates_double_entry
    VOUCHERS ||--o{ INVENTORY_MOVEMENTS : generates_stock_change
    ACCOUNTS ||--o{ LEDGER_ENTRIES : posted_to
```

### Explanation of the Core Database Tables:

| Table Name | Business Purpose | Real-World Example |
| :--- | :--- | :--- |
| **`companies`** | The business entity / tenant. | *"Acme Supermarket Pvt Ltd"* |
| **`financial_years`** | The fiscal accounting period. | *01-Apr-2026 to 31-Mar-2027* |
| **`user_profiles`** | System users and their access levels. | *John (Cashier/Staff), Sarah (Accountant), Dave (Owner)* |
| **`accounts`** | The Chart of Accounts (ledger list). | *Cash, HDFC Bank, Sales Account, Electricity Expense* |
| **`contacts`** | Customers & Suppliers with GST and phone. | *Rahul General Store (Customer), Apex Agro (Supplier)* |
| **`products`** | Items bought and sold, with SKU and tax. | *Royal Basmati Rice 5kg (SKU: RICE-01, Tax: 5%)* |
| **`vouchers`** | Header for any business transaction. | *Sales Invoice #SAL-000042 dated 06-Sep-2026* |
| **`voucher_items`** | Line-items inside an invoice. | *5 bags of Rice @ ₹500/bag = ₹2,500* |
| **`ledger_entries`** | The debits and credits for each voucher. | *Debit Cash ₹2,500 / Credit Sales ₹2,500* |
| **`inventory_movements`** | Live stock change log. | *Subtract 5 units of Basmati Rice from warehouse* |
| **`audit_logs`** | Un-deletable history of who changed what. | *User John created Invoice SAL-000042 at 12:05 PM* |

---

## 4. Module Connections Map

The software is divided into cohesive modules that talk to one another seamlessly:

```mermaid
graph LR
    Masters["1. Masters (Products, Parties, Ledgers)"] --> Transactions["2. Transactions (Sales, Purchases, Cash)"]
    Transactions --> Inventory["3. Inventory Engine (Live Stock In/Out)"]
    Transactions --> Accounting["4. Accounting Engine (Debits, Credits, Balances)"]
    
    Inventory --> Dashboard["5. Dashboard (Live Business Overview)"]
    Accounting --> Dashboard
    
    Accounting --> Reports["6. Reports & PDF Invoicing"]
    Inventory --> Reports
    
    Transactions --> GST["7. GST Tax Returns"]
    
    Security["8. Security & RBAC (Roles)"] -. Enforces Access .-> Masters
    Security -. Enforces Access .-> Transactions
    Security -. Enforces Access .-> Accounting
    Security -. Enforces Access .-> Reports
    
    Maintenance["9. System Maintenance & Backups"] -. Audits & Protects .-> Transactions
    Maintenance -. Audits & Protects .-> Accounting
```

### Module Responsibilities:
1. **Masters**: The foundational registry. You cannot bill an item or a customer until it is registered here (or added on the fly).
2. **Transactions (Voucher Hub)**: The front-line operational billing engine (Sales `F8`, Purchases `F9`, Receipts `F6`, Payments `F5`, Expenses `F10`, Transfers `F4`, Journals `F7`).
3. **Inventory Engine**: Keeps an exact physical count and valuation of goods.
4. **Accounting Engine**: Translates all operations into formal accounting records (Day Book, General Ledger, Trial Balance, P&L, Balance Sheet).
5. **GST Subsystem**: Groups tax lines into Output CGST/SGST/IGST and Input Tax Credit (ITC).
6. **Reports Hub**: Allows searching, date filtering, and one-click PDF printing for audits and customer slips.
7. **Maintenance & Monitoring**: Continuously scans for mathematical discrepancies, orphan data, or unauthorized attempts to alter history.

---

## 5. End-to-End Data Flow (Life of a Button Press)

What happens behind the scenes when a cashier hits **"Post Sale"** on the screen?

```mermaid
sequenceDiagram
    autonumber
    actor Cashier as Cashier / User
    participant UI as Voucher Entry Page (F8)
    participant State as Voucher Provider (Riverpod)
    participant Engine as Validation & Business Engine
    participant DB as Supabase PostgreSQL
    participant Stock as Inventory Ledger
    participant Book as Accounting Ledger

    Cashier->>UI: Types item, quantity, selects Cash, clicks "Post Voucher"
    UI->>State: Passes transaction details
    State->>Engine: Run Pre-Flight Checks
    Engine->>Engine: 1. Does Debit equal Credit? (Yes)
    Engine->>Engine: 2. Is there enough physical stock? (Yes)
    Engine->>Engine: 3. Is the user authorized? (Yes)
    Engine->>DB: Send Atomic Stored Procedure (`post_voucher_v2`)
    
    Note over DB: Database Transaction (All or Nothing)
    DB->>DB: Atomically generates sequence number (e.g. SAL-000045)
    DB->>Stock: Deducts 5 units of stock (Negative movement)
    DB->>Book: Credits Sales Account, Credits GST, Debits Cash Account
    DB->>DB: Writes tamper-proof record to Audit Log
    
    DB-->>State: Success confirmation + Voucher ID
    State-->>UI: Clear form, play success sound, present Print PDF button
    UI-->>Cashier: Shows invoice ready for printing & updates dashboard KPIs
```

> **Crucial Safety Guarantee**: Notice that the inventory deduction and the financial ledger posting happen in the **exact same atomic database step**. It is technically impossible for the system to deduct stock without recording the money, or record the money without updating the stock.

---

## 6. Accounting Flow: How the Books Work

Tally Shop follows standard double-entry bookkeeping rules. Money never disappears; it simply moves between accounts.

### 1. Transaction Mapping Table

| Voucher Type | Shortcut | Real-World Scenario | What Gets Debited? | What Gets Credited? |
| :--- | :---: | :--- | :--- | :--- |
| **Sale** | `F8` | Sold goods to a customer for cash or credit. | **Cash / Customer A/c** *(Asset increases)* | **Sales A/c & Output GST** *(Income increases)* |
| **Purchase** | `F9` | Bought stock from a supplier on credit. | **Purchase A/c & Input GST** *(Expense/Asset increases)* | **Supplier A/c** *(Liability increases)* |
| **Receipt** | `F6` | Customer pays you ₹5,000 via UPI. | **Bank A/c** *(Money arrives)* | **Customer A/c** *(Customer debt decreases)* |
| **Payment** | `F5` | Paid ₹10,000 to supplier via Cheque. | **Supplier A/c** *(Debt decreases)* | **Bank A/c** *(Money leaves bank)* |
| **Expense** | `F10` | Paid shop electricity bill or tea expenses. | **Electricity / Tea Expense A/c** | **Cash / Bank A/c** |
| **Contra** | `F4` | Deposited cash from shop drawer into HDFC Bank. | **HDFC Bank A/c** *(Destination)* | **Cash A/c** *(Source)* |
| **Journal** | `F7` | Year-end depreciation or non-cash adjustments. | **Depreciation Expense** | **Fixed Asset A/c** |

### 2. How Daily Transactions Become Financial Statements

```mermaid
graph TD
    Vouchers["Individual Vouchers (Sales, Purchases, Payments, Receipts)"]
    
    Vouchers --> DayBook["Day Book (Chronological list of all daily entries)"]
    Vouchers --> GeneralLedger["General Ledger (Separate statement for each Party, Bank, and Expense)"]
    
    GeneralLedger --> TrialBalance["Trial Balance (Arithmetic validation: Total Debits = Total Credits)"]
    
    TrialBalance --> TradingPL["Profit & Loss Statement (Income minus Expenses = Net Profit)"]
    TrialBalance --> BalanceSheet["Balance Sheet (Assets = Liabilities + Equity)"]
```

1. **Day Book**: Shows every rupee that moved today in chronological order.
2. **General Ledger**: Answers questions like *"How much do I owe Supplier Apex Agro?"* or *"How much did we spend on Shop Rent this quarter?"*
3. **Trial Balance**: Verifies that no mathematical error exists across the entire company.
4. **Profit & Loss**: Shows whether your business made or lost money over any date range.
5. **Balance Sheet**: Shows the net worth of the company at any given second (Cash + Bank + Stock + Receivables minus Payables).

---

## 7. Inventory Flow: How Stock is Tracked

Tally Shop uses a **Perpetual Inventory System**. You do not need to wait until the end of the month to count shelves to know your inventory value.

```mermaid
graph LR
    Opening["Opening Stock (Starting Inventory)"] --> Warehouse[("Warehouse / Shop Stock")]
    Purchase["+ Purchases (F9) (Inward Movement)"] --> Warehouse
    StockAdjIn["+ Physical Count Surplus (Stock Adjustment)"] --> Warehouse
    
    Warehouse --> Sales["- Sales (F8) (Outward Movement)"]
    Warehouse --> StockAdjOut["- Damage / Spoilage (Adjustment Out)"]
    
    Warehouse --> ClosingValuation["Closing Stock Value = Remaining Qty × Valuation Rate"]
    ClosingValuation --> PnLAsset["Auto-posted as Asset to Balance Sheet & P&L"]
```

### Key Stock Rules Enforced by the System:
1. **Closing Stock Equation**:
   $$\text{Closing Stock} = \text{Opening Balance} + \text{Total Purchased} - \text{Total Sold} \pm \text{Adjustments}$$
2. **Negative Stock Prevention**: If a cashier tries to sell 10 boxes of a product when the system only shows 4 boxes available, the software blocks the sale immediately and alerts the user, preventing ghost inventory.
3. **Stock Valuation**: Calculates item valuation using weighted average purchase rates, ensuring accurate profit calculation on the Profit & Loss statement.

---

## 8. Complete User Workflow (A Day in the Life of a Store)

Here is how a store owner and their team operate the software from day one:

```mermaid
graph TD
    subgraph Step1 ["Phase 1: Initial Setup (One-Time)"]
        A1["1. Register Company Profile (Name, Address, GSTIN)"] --> A2["2. Set Financial Year (e.g. 2026-2027)"]
        A2 --> A3["3. Import or Create Masters (Products, Suppliers, Customers)"]
        A3 --> A4["4. Set Opening Stock & Opening Ledger Balances"]
    end

    subgraph Step2 ["Phase 2: Daily Operations (Everyday Workflow)"]
        B1["Staff Logs in (Role: Staff / Cashier)"] --> B2["Morning: Check Dashboard for low-stock alerts"]
        B2 --> B3["Throughout Day: Rapid Billing (F8 Sales, F9 Purchases, F6 Receipts)"]
        B3 --> B4["Evening: View Day Book & Cash Book to tally physical drawer cash"]
    end

    subgraph Step3 ["Phase 3: Periodic Review (Weekly & Monthly)"]
        C1["Accountant / Owner Logs in (Role: Accountant / Owner)"] --> C2["Reconcile Bank Statements (Match bank transactions)"]
        C2 --> C3["Review Party Outstandings (Follow up on unpaid customer bills)"]
        C3 --> C4["Inspect GST Summaries for filing"]
        C4 --> C5["Review Profit & Loss Statement & Balance Sheet"]
    end

    subgraph Step4 ["Phase 4: Security & Maintenance (Continuous)"]
        D1["System Health Audit (Maintenance Hub)"] --> D2["Download Encrypted Backup Archive (SHA-256 Checksum)"]
    end

    Step1 --> Step2
    Step2 --> Step3
    Step3 --> Step4
```

---

## 9. Security, Permissions & User Roles

To prevent accidental mistakes or employee theft, the system enforces **Role-Based Access Control (RBAC)**:

| Feature / Screen | Staff / Cashier | Accountant | Manager | Owner / Admin |
| :--- | :---: | :---: | :---: | :---: |
| **Sales & Purchase Billing (`F8`, `F9`)** | ✅ Allowed | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Receipts & Payments (`F5`, `F6`)** | ✅ Allowed | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Stock Ledger & Product Catalog** | ✅ Allowed | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Day Book & Transaction Search** | ✅ Allowed | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **General Ledger & Bank Books** | ❌ Blocked | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Trial Balance, P&L, Balance Sheet** | ❌ Blocked | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **GST Tax Return Summaries** | ❌ Blocked | ✅ Allowed | ✅ Allowed | ✅ Allowed |
| **Company Settings & Financial Years** | ❌ Blocked | ❌ Blocked | ❌ Blocked | ✅ Allowed |
| **Database Backup & Restoration** | ❌ Blocked | ❌ Blocked | ❌ Blocked | ✅ Allowed |
| **Audit Logs Inspection** | ❌ Blocked | ❌ Blocked | ❌ Blocked | ✅ Allowed |

---

## 10. Summary for the Project Owner: Why This Software is Reliable

1. **Zero Double-Billing or Missing Vouchers**: Sequence numbers (`SAL-000001`, `PUR-000001`) are locked at the database level. Even if two cashiers click "Save" at the exact same millisecond on two different computers, each customer gets a unique, sequential number without collisions.
2. **Immutable Audit Trail**: Staff cannot delete an invoice to hide cash and pretend the sale never happened. Every action leaves a permanent footprint in the `audit_logs` table with previous and updated values.
3. **Data Portability & Peace of Mind**: With one click in the **Settings** or **Maintenance** tab, you can download a full, cryptographically verified backup file of your entire business history. If a laptop is damaged or lost, the system can be restored in minutes using the documented Disaster Recovery SOP.

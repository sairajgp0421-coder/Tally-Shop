# Disaster Recovery Standard Operating Procedure (SOP) — Tally Shop

This standard operating procedure outlines the emergency protocol, disaster recovery drills, and data restoration steps for the **Tally Shop** accounting application.

---

## 1. Recovery Principles

1. **Safety First**: Never attempt in-place repairs on corrupt production data without creating a raw snapshot of the current state first.
2. **Double-Entry Equilibrium Verification**: No restoration is declared complete until Trial Balance Debits equal Credits ($\sum \text{DR} = \sum \text{CR}$).
3. **Cryptographic Checksum Verification**: Every backup archive must pass a 256-bit SHA-256 hash match before restoration commences.
4. **Automated Safety Pre-Restore Snapshot**: The software automatically creates a snapshot (`SAFETY_PRE_RESTORE`) immediately before applying any restore.

---

## 2. Emergency Scenarios & Recovery Workflows

```
                                SYSTEM EMERGENCY
                                       │
            ┌──────────────────────────┴──────────────────────────┐
            ▼                                                     ▼
   Hard Drive / Machine Crash                           Data Corruption / Error
            │                                                     │
   1. Install Flutter App on new PC                     1. Do NOT delete existing records
   2. Configure Supabase credentials                    2. Launch System Monitoring Hub
   3. Locate latest validated .json backup              3. Check Anomaly & Audit Logs
   4. Navigate to Settings > Restore                   4. Navigate to Settings > Restore
   5. Choose backup file                                5. Select latest valid backup
   6. System verifies SHA-256 Checksum                 6. Pre-restore safety backup generated
   7. System applies restore                            7. Restore applied & confirmed
   8. Run Diagnostics Audit                             8. Run Diagnostics Audit
```

---

## 3. Step-by-Step Restoration Procedure

### Step 1: Access System Settings
* Open **Tally Shop** on your computer.
* Click **Settings** (`/settings`) from the left sidebar or press `Ctrl + ,`.
* Navigate to the **Backup & Restore** tab (Tab 7).

### Step 2: Select Archive Package
* Under the **Restore from Backup File** section, click **Select Backup Archive**.
* Choose your latest `.json` backup file (named e.g. `BCK-20260905-220000.json`).

### Step 3: Integrity Validation
* The system automatically computes the 256-bit SHA-256 hash of the JSON payload.
* If any bit in the file was corrupted or altered, the restore will abort with:
  `StateError: Backup Integrity Check Failed: SHA-256 Checksum mismatch.`

### Step 4: Confirm Restoration
* Enter administrator confirmation name (e.g., `Shop Owner Administrator`).
* The system automatically creates a `SAFETY_PRE_RESTORE` backup before applying changes.
* All accounts, products, contacts, and vouchers are restored.

### Step 5: Post-Restore Verification Audit
* Navigate to **System Monitoring** (`/maintenance`).
* Check the **System & Health Overview** tab:
  * **Accounting Health**: Must show `BALANCED` (Diff: `₹0.00`).
  * **Inventory Health**: Must show `CONSISTENT` (Zero negative stock).
  * **Backup Status**: Must reflect the restored snapshot number.
* Verify Day Book (`/accounting/day-book`) and Cash Book (`/accounting/cash-book`).

---

## 4. Backup Retention & Routine Schedule

| Backup Type | Frequency | Retention Duration | Destination |
| :--- | :--- | :--- | :--- |
| **Daily Closing Snapshot** | Every evening after closing | 7 Days | Local disk + external USB drive |
| **Weekly Master Snapshot** | Every Sunday evening | 4 Weeks | Secondary external drive / cloud folder |
| **Pre-Cutover / Pre-Update** | Before software/schema upgrades | Retained indefinitely | Permanent secure storage archive |

> [!WARNING]
> If a backup has not been taken for over 24 hours, the **System Monitoring Hub** will display a high-priority warning: `⚠ Backup is overdue (> 24 hours old)`. Always run an immediate backup when this appears.

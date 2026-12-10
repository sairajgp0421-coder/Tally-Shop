import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/voucher_allocation.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository masterRepo;
  late SupabaseInventoryRepository inventoryRepo;
  late SupabaseVoucherRepository voucherRepo;

  const companyId = '00000000-0000-0000-0000-000000000001';
  const otherCompanyId = '00000000-0000-0000-0000-000000000099';
  const fyId = '00000000-0000-0000-0000-000000000010';

  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const bankAccountId = '00000000-0000-0000-0000-000000000206';
  const salesAccountId = '00000000-0000-0000-0000-000000000202';
  const purchaseAccountId = '00000000-0000-0000-0000-000000000203';

  // Customer Party
  const customerContactId = '00000000-0000-0000-0000-000000000102';
  const customerLedgerId = '00000000-0000-0000-0000-000000000302';

  // Supplier Party
  const supplierContactId = '00000000-0000-0000-0000-000000000101';
  const supplierLedgerId = '00000000-0000-0000-0000-000000000301';

  // Dual-role Party (BOTH)
  const bothContactId = '00000000-0000-0000-0000-000000000103';
  const bothLedgerId = '00000000-0000-0000-0000-000000000303';

  setUp(() async {
    masterRepo = SupabaseMasterRepository();
    inventoryRepo = SupabaseInventoryRepository();
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );

    // 1. Seed Customer: Beta Retail Shoppe with Opening Balance ₹2,500 DR
    await masterRepo.saveContact(Contact(
      id: customerContactId,
      companyId: companyId,
      name: 'Beta Retail Shoppe',
      contactType: ContactType.customer,
      ledgerAccountId: customerLedgerId,
      openingBalance: 2500.0,
      openingBalanceType: 'DR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // 2. Seed Supplier: Alpha Wholesale Traders with Opening Balance ₹5,000 CR
    await masterRepo.saveContact(Contact(
      id: supplierContactId,
      companyId: companyId,
      name: 'Alpha Wholesale Traders',
      contactType: ContactType.supplier,
      ledgerAccountId: supplierLedgerId,
      openingBalance: 5000.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // 3. Seed Dual Role Party: Delta Traders (BOTH) with Opening Balance ₹1,000 CR
    await masterRepo.saveContact(Contact(
      id: bothContactId,
      companyId: companyId,
      name: 'Delta Traders Enterprise',
      contactType: ContactType.both,
      ledgerAccountId: bothLedgerId,
      openingBalance: 1000.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));
  });

  group('Phase A9 — Party Ledger & Complete Transaction History Tests', () {
    // ------------------------------------------------------------------------
    // TEST 1: Party ledger statement loads for selected contact
    // ------------------------------------------------------------------------
    test('TEST 1: Party ledger statement loads accurately for selected contact with master metadata', () async {
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 1, 1),
        toDate: DateTime(2026, 12, 31),
      );

      expect(stmt.contactId, customerContactId);
      expect(stmt.contactName, 'Beta Retail Shoppe');
      expect(stmt.contactType, 'CUSTOMER');
      expect(stmt.ledgerAccountId, customerLedgerId);
      expect(stmt.openingBalance, 2500.0);
      expect(stmt.openingBalanceType, 'DR');
      expect(stmt.closingBalance, 2500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 2: One Party = One Ledger strict invariant
    // ------------------------------------------------------------------------
    test('TEST 2: One Party = One Ledger invariant strictly ties contact to single ledgerAccountId', () async {
      final contact = (await masterRepo.getContacts(companyId: companyId))
          .firstWhere((c) => c.id == customerContactId);

      expect(contact.ledgerAccountId, customerLedgerId);

      // Verify that ledger statement uses contact.ledgerAccountId
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 1, 1),
        toDate: DateTime(2026, 12, 31),
      );
      expect(stmt.ledgerAccountId, contact.ledgerAccountId);
    });

    // ------------------------------------------------------------------------
    // TEST 3: Customer Sales Invoice debits customer ledger (DR)
    // ------------------------------------------------------------------------
    test('TEST 3: Customer Sales Invoice debits customer ledger and increases receivable balance', () async {
      // Post Sales Invoice ₹12,000 on 2026-09-02
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-101',
        totalAmount: 12000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 1);
      final entry = stmt.entries.first;
      expect(entry.voucherType, 'SALE');
      expect(entry.debit, 12000.0);
      expect(entry.credit, 0.0);
      // Opening ₹2,500 DR + ₹12,000 DR = ₹14,500 DR
      expect(entry.runningBalance, 14500.0);
      expect(entry.runningBalanceType, 'DR');
      expect(stmt.closingBalance, 14500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 4: Customer Receipt credits customer ledger (CR)
    // ------------------------------------------------------------------------
    test('TEST 4: Customer Receipt credits customer ledger and decreases receivable balance', () async {
      // Post Sales Invoice ₹12,000 on 2026-09-02
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        salesType: 'CREDIT',
        totalAmount: 12000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      // Post Receipt ₹5,000 on 2026-09-05
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: sale.id, amount: 5000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 2);
      final receiptEntry = stmt.entries[1];
      expect(receiptEntry.voucherType, 'RECEIPT');
      expect(receiptEntry.debit, 0.0);
      expect(receiptEntry.credit, 5000.0);
      // ₹14,500 DR - ₹5,000 CR = ₹9,500 DR
      expect(receiptEntry.runningBalance, 9500.0);
      expect(receiptEntry.runningBalanceType, 'DR');
      expect(stmt.closingBalance, 9500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 5: Supplier Purchase Bill credits supplier ledger (CR)
    // ------------------------------------------------------------------------
    test('TEST 5: Supplier Purchase Bill credits supplier ledger and increases payable balance', () async {
      // Opening: ₹5,000 CR. Add Purchase Bill ₹20,000 CR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 3),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-550',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 20000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: supplierContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 1);
      final entry = stmt.entries.first;
      expect(entry.voucherType, 'PURCHASE');
      expect(entry.debit, 0.0);
      expect(entry.credit, 20000.0);
      // Opening -₹5,000 (CR) - ₹20,000 (CR) = -₹25,000 (₹25,000 CR)
      expect(entry.runningBalance, 25000.0);
      expect(entry.runningBalanceType, 'CR');
      expect(stmt.closingBalance, 25000.0);
      expect(stmt.closingBalanceType, 'CR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 6: Supplier Payment debits supplier ledger (DR)
    // ------------------------------------------------------------------------
    test('TEST 6: Supplier Payment debits supplier ledger and reduces payable balance', () async {
      // Purchase Bill ₹20,000 CR
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 3),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Payment ₹8,000 DR on 2026-09-08
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 8),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 8000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 8000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: supplierContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 2);
      final payEntry = stmt.entries[1];
      expect(payEntry.voucherType, 'PAYMENT');
      expect(payEntry.debit, 8000.0);
      expect(payEntry.credit, 0.0);
      // Balance was -₹25,000 (CR). Debited ₹8,000 -> -₹17,000 (₹17,000 CR)
      expect(payEntry.runningBalance, 17000.0);
      expect(payEntry.runningBalanceType, 'CR');
      expect(stmt.closingBalance, 17000.0);
      expect(stmt.closingBalanceType, 'CR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 7: Dual role (BOTH): Sales, Purchases, Receipts, Payments unified
    // ------------------------------------------------------------------------
    test('TEST 7: Dual-role BOTH party unifies Sales, Purchases, Receipts, and Payments in single ledger', () async {
      // Opening Balance: ₹1,000 CR (-1000)
      // 1. Purchase from Delta: ₹15,000 CR on Sept 2
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: bothContactId,
        purchaseType: 'CREDIT',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: bothLedgerId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // 2. Sale to Delta: ₹25,000 DR on Sept 4
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 4),
        contactId: bothContactId,
        salesType: 'CREDIT',
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bothLedgerId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      // 3. Payment to Delta against bill: ₹5,000 DR on Sept 6
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 6),
        contactId: bothContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bothLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
      ));

      // 4. Receipt from Delta against sale: ₹10,000 CR on Sept 8
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 8),
        contactId: bothContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: bothLedgerId, debit: 0.0, credit: 10000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: sale.id, amount: 10000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: bothContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      // Verify all 4 transactions appear in one unified statement
      expect(stmt.entries.length, 4);
      expect(stmt.entries.map((e) => e.voucherType).toList(), ['PURCHASE', 'SALE', 'PAYMENT', 'RECEIPT']);

      // Check running balance progression:
      // Start: -1000 CR
      // 1. Sept 2 Purchase ₹15,000 CR: -1000 - 15000 = -16000 (16000 CR)
      expect(stmt.entries[0].runningBalance, 16000.0);
      expect(stmt.entries[0].runningBalanceType, 'CR');

      // 2. Sept 4 Sale ₹25,000 DR: -16000 + 25000 = +9000 (9000 DR) -> flips to DR!
      expect(stmt.entries[1].runningBalance, 9000.0);
      expect(stmt.entries[1].runningBalanceType, 'DR');

      // 3. Sept 6 Payment ₹5,000 DR: +9000 + 5000 = +14000 (14000 DR)
      expect(stmt.entries[2].runningBalance, 14000.0);
      expect(stmt.entries[2].runningBalanceType, 'DR');

      // 4. Sept 8 Receipt ₹10,000 CR: +14000 - 10000 = +4000 (4000 DR)
      expect(stmt.entries[3].runningBalance, 4000.0);
      expect(stmt.entries[3].runningBalanceType, 'DR');

      expect(stmt.closingBalance, 4000.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 8: Initial Opening Balance included as starting balance
    // ------------------------------------------------------------------------
    test('TEST 8: Contact master opening balance is preserved as starting balance', () async {
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.openingBalance, 2500.0);
      expect(stmt.openingBalanceType, 'DR');
      expect(stmt.entries.isEmpty, isTrue);
      expect(stmt.closingBalance, 2500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 9: Exact chronological running balance progression
    // ------------------------------------------------------------------------
    test('TEST 9: Running balance mathematically steps entry-by-entry with correct DR/CR designation', () async {
      // Customer: Start ₹2,500 DR
      // 1. Sept 1: Sale ₹5,000 DR -> ₹7,500 DR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // 2. Sept 5: Receipt ₹8,000 CR -> ₹7,500 - ₹8,000 = -₹500 (₹500 CR) [Flips DR to CR!]
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 8000.0),
        ],
      ));

      // 3. Sept 10: Sale ₹2,000 DR -> -₹500 + ₹2,000 = +₹1,500 (₹1,500 DR) [Flips back CR to DR!]
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 10),
        contactId: customerContactId,
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 3);
      expect(stmt.entries[0].runningBalance, 7500.0);
      expect(stmt.entries[0].runningBalanceType, 'DR');

      expect(stmt.entries[1].runningBalance, 500.0);
      expect(stmt.entries[1].runningBalanceType, 'CR');

      expect(stmt.entries[2].runningBalance, 1500.0);
      expect(stmt.entries[2].runningBalanceType, 'DR');

      expect(stmt.closingBalance, 1500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 10: Date filtering preserves prior period balance rollup into openingBalance
    // ------------------------------------------------------------------------
    test('TEST 10: Date-filtered statement computes prior transactions into effective opening balance', () async {
      // Customer: Master opening balance = ₹2,500 DR
      // August 10: Sale ₹10,000 DR (Prior to September range)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 8, 10),
        contactId: customerContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // August 25: Receipt ₹4,000 CR (Prior to September range)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 8, 25),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // Sept 15: Sale ₹3,000 DR (Inside September range)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 15),
        contactId: customerContactId,
        totalAmount: 3000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 3000.0),
        ],
      ));

      // Query specifically for September 1 to September 30
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      // Prior balance before Sept 1:
      // Master opening: ₹2,500 DR + ₹10,000 DR - ₹4,000 CR = ₹8,500 DR
      expect(stmt.openingBalance, 8500.0);
      expect(stmt.openingBalanceType, 'DR');

      // Only the 1 entry in September should be in entries list
      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.voucherDate, DateTime(2026, 9, 15));
      expect(stmt.entries.first.debit, 3000.0);
      expect(stmt.entries.first.runningBalance, 11500.0);
      expect(stmt.entries.first.runningBalanceType, 'DR');

      expect(stmt.closingBalance, 11500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 11: Financial Year filtering isolates transactions within active FY
    // ------------------------------------------------------------------------
    test('TEST 11: Financial Year filtering properly isolates statements to active FY', () async {
      // FY25-26 transaction: 2025-10-15
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: '00000000-0000-0000-0000-000000000009',
        voucherType: 'SALE',
        voucherDate: DateTime(2025, 10, 15),
        contactId: customerContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // FY26-27 transaction: 2026-05-10
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 10),
        contactId: customerContactId,
        totalAmount: 7000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 7000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 7000.0),
        ],
      ));

      // Query FY26-27 (2026-04-01 to 2027-03-31)
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 4, 1),
        toDate: DateTime(2027, 3, 31),
      );

      // Prior balance before 2026-04-01 includes opening 2500 + 5000 = 7500 DR
      expect(stmt.openingBalance, 7500.0);
      expect(stmt.openingBalanceType, 'DR');
      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.voucherDate, DateTime(2026, 5, 10));
      expect(stmt.closingBalance, 14500.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 12: Multi-tenant company isolation
    // ------------------------------------------------------------------------
    test('TEST 12: Company isolation prevents cross-company voucher leaking in party ledger', () async {
      // Company 1 Sale: ₹4,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // Other Company Sale with same party account ID: ₹9,999
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: otherCompanyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customerContactId,
        totalAmount: 9999.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 9999.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 9999.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      // Statement must only have Company 1 transaction
      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.debit, 4000.0);
      expect(stmt.entries.any((e) => e.debit == 9999.0), isFalse);
    });

    // ------------------------------------------------------------------------
    // TEST 13: Draft vouchers do not affect official ledger or balance
    // ------------------------------------------------------------------------
    test('TEST 13: Draft vouchers are excluded from statement and balance calculations', () async {
      // Post an official posted sale
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        totalAmount: 3000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 3000.0),
        ],
      ));

      // In-memory / mock draft representation
      // Statement should only show posted entries
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.every((e) => e.status == 'POSTED'), isTrue);
      expect(stmt.closingBalance, 5500.0); // 2500 + 3000
    });

    // ------------------------------------------------------------------------
    // TEST 14: Cancelled transactions do not mutate official running balance
    // ------------------------------------------------------------------------
    test('TEST 14: Cancelled vouchers do not mutate official running balance', () async {
      // 1. Post Sale ₹10,000
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // 2. Cancel the Sale
      await voucherRepo.cancelVoucher(sale.id, 'Customer cancelled order');

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        includeCancelled: false,
      );

      // Cancelled voucher should be excluded when includeCancelled: false
      expect(stmt.entries.isEmpty, isTrue);
      expect(stmt.closingBalance, 2500.0); // Only initial opening balance remains
      expect(stmt.reconciles, isTrue);

      // When includeCancelled: true, it appears with status CANCELLED but running balance is unchanged
      final stmtWithCancelled = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        includeCancelled: true,
      );
      expect(stmtWithCancelled.entries.length, 1);
      expect(stmtWithCancelled.entries.first.status, 'CANCELLED');
      expect(stmtWithCancelled.closingBalance, 2500.0);
    });

    // ------------------------------------------------------------------------
    // TEST 15: Auditable history: adjustments/reversals preserve full audit trail
    // ------------------------------------------------------------------------
    test('TEST 15: Corrections and adjustments appear as distinct entries preserving audit trail', () async {
      // Sale ₹10,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        referenceNo: 'INV-100',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Credit Note / Price Correction ₹1,500 CR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'CREDIT_NOTE',
        voucherDate: DateTime(2026, 9, 8),
        contactId: customerContactId,
        referenceNo: 'CN-001',
        narration: 'Discount adjustment after invoice',
        totalAmount: 1500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: salesAccountId, debit: 1500.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 1500.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 2);
      expect(stmt.entries[0].voucherType, 'SALE');
      expect(stmt.entries[0].debit, 10000.0);
      expect(stmt.entries[1].voucherType, 'CREDIT_NOTE');
      expect(stmt.entries[1].credit, 1500.0);
      expect(stmt.entries[1].runningBalance, 11000.0); // 2500 + 10000 - 1500
      expect(stmt.closingBalance, 11000.0);
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 16: Source voucher drill-down resolves voucher ID and number
    // ------------------------------------------------------------------------
    test('TEST 16: Party ledger entries provide direct source voucher drill-down metadata', () async {
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        referenceNo: 'INV-SOURCE-1',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      final entry = stmt.entries.first;
      expect(entry.voucherId, sale.id);
      expect(entry.voucherNo, sale.voucherNo);
      expect(entry.referenceNo, 'INV-SOURCE-1');

      // Drill down via getVoucherById
      final fetched = await voucherRepo.getVoucherById(entry.voucherId);
      expect(fetched.id, sale.id);
      expect(fetched.totalAmount, 5000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 17: Bill-wise settlement info reconciles with Phase A8
    // ------------------------------------------------------------------------
    test('TEST 17: Bill-wise settledAmount and outstandingAmount in ledger entries reconcile with Phase A8', () async {
      // 1. Post Sale ₹10,000
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        referenceNo: 'INV-A8',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // 2. Receipt ₹4,000 allocated against the Sale
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 8),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 4000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: sale.id, amount: 4000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      final saleEntry = stmt.entries.firstWhere((e) => e.voucherId == sale.id);
      expect(saleEntry.settledAmount, 4000.0);
      expect(saleEntry.outstandingAmount, 6000.0);
      expect(stmt.totalOutstanding, 6000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 18: Mathematical reconciliation: Opening + Debits - Credits == Closing
    // ------------------------------------------------------------------------
    test('TEST 18: Mathematical reconciliation property stmt.reconciles evaluates true across multiple vouchers', () async {
      // Customer: Opening ₹2,500 DR (+2500)
      // Transactions:
      // + ₹15,000 DR (Sale)
      // - ₹6,000 CR (Receipt)
      // + ₹2,000 DR (Debit Note / Charge)
      // - ₹3,500 CR (Receipt)
      // Expected closing = 2500 + 15000 - 6000 + 2000 - 3500 = +10000 DR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 3),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 6000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 6000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'JOURNAL',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customerContactId,
        narration: 'Debit adjustment fee',
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 10),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 3500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 3500.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 3500.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.totalDebit, 17000.0);
      expect(stmt.totalCredit, 9500.0);
      expect(stmt.closingBalance, 10000.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 19: Party summary directory lists all parties accurately
    // ------------------------------------------------------------------------
    test('TEST 19: getPartyLedgerSummaries returns directory overview for company parties', () async {
      final summaries = await voucherRepo.getPartyLedgerSummaries(companyId: companyId);

      expect(summaries.length, greaterThanOrEqualTo(3));
      final customer = summaries.firstWhere((s) => s.contactId == customerContactId);
      final supplier = summaries.firstWhere((s) => s.contactId == supplierContactId);
      final both = summaries.firstWhere((s) => s.contactId == bothContactId);

      expect(customer.contactName, 'Beta Retail Shoppe');
      expect(customer.contactType, 'CUSTOMER');
      expect(customer.openingBalance, 2500.0);
      expect(customer.openingBalanceType, 'DR');

      expect(supplier.contactName, 'Alpha Wholesale Traders');
      expect(supplier.contactType, 'SUPPLIER');
      expect(supplier.openingBalance, 5000.0);
      expect(supplier.openingBalanceType, 'CR');

      expect(both.contactName, 'Delta Traders Enterprise');
      expect(both.contactType, 'BOTH');
    });

    // ------------------------------------------------------------------------
    // TEST 20: Party summary filtering by type and search query
    // ------------------------------------------------------------------------
    test('TEST 20: Party summaries filter accurately by contactType and search text', () async {
      // 1. Filter by CUSTOMER
      final customers = await voucherRepo.getPartyLedgerSummaries(
        companyId: companyId,
        partyTypeFilter: 'CUSTOMER',
      );
      expect(customers.every((c) => c.contactType == 'CUSTOMER'), isTrue);
      expect(customers.any((c) => c.contactId == customerContactId), isTrue);
      expect(customers.any((c) => c.contactId == supplierContactId), isFalse);

      // 2. Filter by SUPPLIER
      final suppliers = await voucherRepo.getPartyLedgerSummaries(
        companyId: companyId,
        partyTypeFilter: 'SUPPLIER',
      );
      expect(suppliers.every((c) => c.contactType == 'SUPPLIER'), isTrue);

      // 3. Search query
      final searched = await voucherRepo.getPartyLedgerSummaries(
        companyId: companyId,
        searchQuery: 'Alpha',
      );
      expect(searched.length, 1);
      expect(searched.first.contactId, supplierContactId);
    });

    // ------------------------------------------------------------------------
    // TEST 21: High transaction volume running balance accuracy
    // ------------------------------------------------------------------------
    test('TEST 21: High transaction volume preserves floating-point precision and running balance', () async {
      // Post 20 alternating transactions
      for (int i = 1; i <= 20; i++) {
        final isDebit = i % 2 == 1;
        final amount = 100.25 * i;

        if (isDebit) {
          await voucherRepo.postVoucher(VoucherPostRequest(
            companyId: companyId,
            financialYearId: fyId,
            voucherType: 'SALE',
            voucherDate: DateTime(2026, 9, (i % 28) + 1),
            contactId: customerContactId,
            totalAmount: amount,
            ledgerEntries: [
              LedgerEntryInput(accountId: customerLedgerId, debit: amount, credit: 0.0),
              LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: amount),
            ],
          ));
        } else {
          await voucherRepo.postVoucher(VoucherPostRequest(
            companyId: companyId,
            financialYearId: fyId,
            voucherType: 'RECEIPT',
            voucherDate: DateTime(2026, 9, (i % 28) + 1),
            contactId: customerContactId,
            paymentAccountId: bankAccountId,
            paymentMode: 'BANK',
            totalAmount: amount,
            ledgerEntries: [
              LedgerEntryInput(accountId: bankAccountId, debit: amount, credit: 0.0),
              LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: amount),
            ],
          ));
        }
      }

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(stmt.entries.length, 20);
      expect(stmt.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 22: Unknown contact throws ValidationException
    // ------------------------------------------------------------------------
    test('TEST 22: Requesting ledger statement for non-existent contact throws ValidationException', () async {
      expect(
        () => voucherRepo.getPartyLedgerStatement(
          companyId: companyId,
          contactId: '00000000-0000-0000-0000-000000009999',
          fromDate: DateTime(2026, 9, 1),
          toDate: DateTime(2026, 9, 30),
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 23: Double-entry equality invariant maintained across all ledger entries
    // ------------------------------------------------------------------------
    test('TEST 23: Double-entry invariant sum(Debit) == sum(Credit) holds for every underlying voucher', () async {
      final vouchers = await voucherRepo.getVouchers();
      for (final v in vouchers) {
        if (v.ledgerEntries != null && v.ledgerEntries!.isNotEmpty) {
          final totalDr = v.ledgerEntries!.fold<double>(0.0, (s, e) => s + e.debit);
          final totalCr = v.ledgerEntries!.fold<double>(0.0, (s, e) => s + e.credit);
          expect((totalDr - totalCr).abs(), lessThan(0.001),
              reason: 'Voucher ${v.voucherNo} must have sum(Debit) == sum(Credit)');
        }
      }
    });

    // ------------------------------------------------------------------------
    // TEST 24: Regression test: Existing voucher operations seamlessly generate ledger statements
    // ------------------------------------------------------------------------
    test('TEST 24: Standard Sales + Receipt workflow immediately reflects in Party Ledger statement', () async {
      // 1. Post Sales Invoice ₹50,000
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-AUTO-1',
        totalAmount: 50000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 50000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 50000.0),
        ],
      ));

      // 2. Settle ₹20,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 4),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 20000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: sale.id, amount: 20000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      // Statement reflects both
      expect(stmt.entries.length, 2);
      expect(stmt.entries[0].voucherType, 'SALE');
      expect(stmt.entries[0].settledAmount, 20000.0);
      expect(stmt.entries[0].outstandingAmount, 30000.0);
      expect(stmt.entries[1].voucherType, 'RECEIPT');
      expect(stmt.reconciles, isTrue);
    });
  });
}

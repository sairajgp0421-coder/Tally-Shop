import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/party_ledger.dart';
import 'package:tally_shop/core/models/product.dart';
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

  const companyA = '00000000-0000-0000-0000-000000000001';
  const companyB = '00000000-0000-0000-0000-000000000002';
  const fyId = '00000000-0000-0000-0000-000000000010';

  const purchaseAccountId = '00000000-0000-0000-0000-000000000301';
  const salesAccountId = '00000000-0000-0000-0000-000000000302';
  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const bankAccountId = '00000000-0000-0000-0000-000000000202';

  setUp(() {
    masterRepo = SupabaseMasterRepository();
    SupabaseMasterRepository.clearMockVouchers();
    inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );
  });

  group('A9 — Party Ledger + Complete Transaction History Test Suite (All 24 Mandated Tests)', () {
    // =========================================================================
    // TEST 1: Create/select Party -> Correct Party Ledger opens
    // =========================================================================
    test('TEST 1: Create/select Party returns correct party ledger statement', () async {
      final now = DateTime.now();
      final party = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Anand Traders',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: party.id,
      );

      expect(stmt.contactId, party.id);
      expect(stmt.contactName, 'Anand Traders');
      expect(stmt.contactType, 'CUSTOMER');
      expect(stmt.ledgerAccountId, party.ledgerAccountId);
      expect(stmt.entries.isEmpty, true);
      expect(stmt.closingBalance, 0.0);
    });

    // =========================================================================
    // TEST 2: One Party = One Ledger
    // =========================================================================
    test('TEST 2: One Party = One Ledger invariant strictly maintained across multiple fetches', () async {
      final now = DateTime.now();
      final party = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Bharat Enterprises',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      expect(party.ledgerAccountId, isNotNull);

      final stmt1 = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: party.id);
      final stmt2 = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: party.id);

      expect(stmt1.ledgerAccountId, party.ledgerAccountId);
      expect(stmt2.ledgerAccountId, party.ledgerAccountId);
      expect(stmt1.ledgerAccountId, stmt2.ledgerAccountId);
    });

    // =========================================================================
    // TEST 3: Customer Sales Invoice -> Correct ledger entry and balance (Customer Dr)
    // =========================================================================
    test('TEST 3: Customer Sales Invoice debits customer ledger and increases receivable balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Deepak General Store',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries.length, 1);
      final entry = stmt.entries.first;
      expect(entry.debit, 15000.0);
      expect(entry.credit, 0.0);
      expect(entry.runningBalance, 15000.0);
      expect(entry.runningBalanceType, 'DR');
      expect(stmt.closingBalance, 15000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // =========================================================================
    // TEST 4: Customer Receipt -> Correct ledger entry and balance (Customer Cr)
    // =========================================================================
    test('TEST 4: Customer Receipt credits customer ledger and reduces balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Evergreen Kirana',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 8000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: inv.id, amount: 8000.0)],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 8000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries.length, 2);
      final recEntry = stmt.entries[1];
      expect(recEntry.debit, 0.0);
      expect(recEntry.credit, 8000.0);
      expect(recEntry.runningBalance, 12000.0);
      expect(recEntry.runningBalanceType, 'DR');
      expect(stmt.closingBalance, 12000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // =========================================================================
    // TEST 5: Supplier Purchase Bill -> Correct ledger entry and balance (Supplier Cr)
    // =========================================================================
    test('TEST 5: Supplier Purchase Bill credits supplier ledger and increases payable balance', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Fortune Rice Mills',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 25000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 25000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: supplier.id);
      expect(stmt.entries.length, 1);
      final entry = stmt.entries.first;
      expect(entry.debit, 0.0);
      expect(entry.credit, 25000.0);
      expect(entry.runningBalance, 25000.0);
      expect(entry.runningBalanceType, 'CR');
      expect(stmt.closingBalance, 25000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 6: Supplier Payment -> Correct ledger entry and balance (Supplier Dr)
    // =========================================================================
    test('TEST 6: Supplier Payment debits supplier ledger and reduces payable balance', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Goyal Agro Industries',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now.subtract(const Duration(days: 3)),
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 30000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 30000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 10000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: bill.id, amount: 10000.0)],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: supplier.id);
      expect(stmt.entries.length, 2);
      final payEntry = stmt.entries[1];
      expect(payEntry.debit, 10000.0);
      expect(payEntry.credit, 0.0);
      expect(payEntry.runningBalance, 20000.0);
      expect(payEntry.runningBalanceType, 'CR');
      expect(stmt.closingBalance, 20000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 7: Party classified as BOTH -> All 4 transaction types appear in same ledger
    // =========================================================================
    test('TEST 7: Party classified as BOTH shows Sales, Purchase, Receipt, and Payment in same ledger', () async {
      final now = DateTime.now();
      final partyBoth = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Hindustan Trading Corp',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Purchase Bill ₹40,000 (Cr)
      final pb = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now.subtract(const Duration(days: 4)),
        contactId: partyBoth.id,
        totalAmount: 40000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 40000.0, credit: 0.0),
          LedgerEntryInput(accountId: partyBoth.ledgerAccountId!, debit: 0.0, credit: 40000.0),
        ],
      ));

      // 2. Sales Invoice ₹15,000 (Dr)
      final si = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 3)),
        contactId: partyBoth.id,
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: partyBoth.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // 3. Payment ₹10,000 (Dr)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: partyBoth.id,
        totalAmount: 10000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: pb.id, amount: 10000.0)],
        ledgerEntries: [
          LedgerEntryInput(accountId: partyBoth.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // 4. Receipt ₹5,000 (Cr)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now.subtract(const Duration(days: 1)),
        contactId: partyBoth.id,
        totalAmount: 5000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: si.id, amount: 5000.0)],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: partyBoth.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: partyBoth.id);
      expect(stmt.entries.length, 4);

      // Verify sequence of running balances:
      // 1. Purchase Cr ₹40k -> Balance ₹40,000 CR (-40,000)
      expect(stmt.entries[0].voucherType, 'PURCHASE');
      expect(stmt.entries[0].runningBalance, 40000.0);
      expect(stmt.entries[0].runningBalanceType, 'CR');

      // 2. Sale Dr ₹15k -> Net -40k + 15k = -25k -> Balance ₹25,000 CR
      expect(stmt.entries[1].voucherType, 'SALE');
      expect(stmt.entries[1].runningBalance, 25000.0);
      expect(stmt.entries[1].runningBalanceType, 'CR');

      // 3. Payment Dr ₹10k -> Net -25k + 10k = -15k -> Balance ₹15,000 CR
      expect(stmt.entries[2].voucherType, 'PAYMENT');
      expect(stmt.entries[2].runningBalance, 15000.0);
      expect(stmt.entries[2].runningBalanceType, 'CR');

      // 4. Receipt Cr ₹5k -> Net -15k - 5k = -20k -> Balance ₹20,000 CR
      expect(stmt.entries[3].voucherType, 'RECEIPT');
      expect(stmt.entries[3].runningBalance, 20000.0);
      expect(stmt.entries[3].runningBalanceType, 'CR');

      expect(stmt.closingBalance, 20000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 8: Opening Balance -> Correct opening balance in ledger statement
    // =========================================================================
    test('TEST 8: Contact with master opening balance starts ledger at that opening balance', () async {
      final now = DateTime.now();
      final party = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Kailash & Sons',
        contactType: ContactType.customer,
        openingBalance: 12500.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: party.id);
      expect(stmt.openingBalance, 12500.0);
      expect(stmt.openingBalanceType, 'DR');
      expect(stmt.closingBalance, 12500.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // =========================================================================
    // TEST 9: Multiple transactions -> Correct chronological running balance
    // =========================================================================
    test('TEST 9: Running balance continuously tracks Op Bal + Dr - Cr correctly', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Laxmi Retail Hub',
        contactType: ContactType.customer,
        openingBalance: 5000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      // Day 1: Sale ₹10,000 -> Running: 15,000 DR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 3)),
        contactId: customer.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Day 2: Receipt ₹7,000 -> Running: 8,000 DR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: customer.id,
        totalAmount: 7000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 7000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 7000.0),
        ],
      ));

      // Day 3: Sale ₹4,000 -> Running: 12,000 DR
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 1)),
        contactId: customer.id,
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries[0].runningBalance, 15000.0);
      expect(stmt.entries[1].runningBalance, 8000.0);
      expect(stmt.entries[2].runningBalance, 12000.0);
      expect(stmt.closingBalance, 12000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // =========================================================================
    // TEST 10: Date filtering -> Starting balance correctly rolls in prior transactions
    // =========================================================================
    test('TEST 10: Date filter preserves prior transactions in opening balance instead of resetting to zero', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Modern Provision Store',
        contactType: ContactType.customer,
        openingBalance: 2000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      // Prior voucher 10 days ago: ₹10,000 Sale
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 10)),
        contactId: customer.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Period voucher 2 days ago: ₹4,000 Receipt
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: customer.id,
        totalAmount: 4000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 4000.0),
        ],
      ));

      // Query ledger from 5 days ago to today (Prior transaction is 10 days ago)
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
        fromDate: now.subtract(const Duration(days: 5)),
        toDate: now,
      );

      // Opening balance at start of selected window must be: 2,000 (Master) + 10,000 (Prior Sale) = 12,000 DR!
      expect(stmt.openingBalance, 12000.0);
      expect(stmt.openingBalanceType, 'DR');
      // Only period transaction (the ₹4,000 receipt) appears in entries
      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.voucherType, 'RECEIPT');
      expect(stmt.entries.first.runningBalance, 8000.0);
      expect(stmt.closingBalance, 8000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // =========================================================================
    // TEST 11: Financial-year filtering
    // =========================================================================
    test('TEST 11: Date range inside financial year limits transaction inclusion', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Navkar Supermarket',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Voucher in 2025
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2025, 5, 10),
        contactId: customer.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Voucher in 2026
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 6, 15),
        contactId: customer.id,
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 8000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 8000.0),
        ],
      ));

      // Query only for FY 2026
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
        fromDate: DateTime(2026, 1, 1),
        toDate: DateTime(2026, 12, 31),
      );

      expect(stmt.openingBalance, 5000.0); // 2025 transaction carried forward
      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.date, DateTime(2026, 6, 15));
      expect(stmt.closingBalance, 13000.0);
    });

    // =========================================================================
    // TEST 12: Business isolation -> No cross-business transactions
    // =========================================================================
    test('TEST 12: Business isolation prevents cross-business party ledger exposure', () async {
      final now = DateTime.now();
      final contactCompanyA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Party in Comp A',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: contactCompanyA.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: contactCompanyA.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Querying with Company B throws or returns not found
      expect(
        () => voucherRepo.getPartyLedgerStatement(companyId: companyB, contactId: contactCompanyA.id),
        throwsA(isA<ValidationException>()),
      );
    });

    // =========================================================================
    // TEST 13: Draft transaction -> Does not affect official ledger balance
    // =========================================================================
    test('TEST 13: Draft transactions are excluded from official ledger balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Omkar Stores',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Post Draft Sale of ₹20,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        status: 'DRAFT',
        contactId: customer.id,
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries.isEmpty, true);
      expect(stmt.closingBalance, 0.0);
    });

    // =========================================================================
    // TEST 14: Cancelled/reversed transaction -> Handled according to status rules
    // =========================================================================
    test('TEST 14: Cancelled vouchers are excluded by default and do not affect closing balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Pooja Traders',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Cancel the voucher
      await voucherRepo.cancelVoucher(sale.id, 'Wrong party selected');

      // Default ledger excludes cancelled
      final stmtDefault = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmtDefault.entries.isEmpty, true);
      expect(stmtDefault.closingBalance, 0.0);

      // If explicitly included for audit, it shows CANCELLED status but does NOT alter balance
      final stmtAudit = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
        includeCancelled: true,
      );
      expect(stmtAudit.entries.length, 1);
      expect(stmtAudit.entries.first.status, 'CANCELLED');
      expect(stmtAudit.closingBalance, 0.0);
    });

    // =========================================================================
    // TEST 15: Correction/reversal -> Historical accounting remains auditable
    // =========================================================================
    test('TEST 15: Reversal and replacement preserves full audit trail', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Quick Agro Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Initial Purchase Bill ₹10,000
      final initialBill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: supplier.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // 2. Cancel initial bill with reason
      await voucherRepo.cancelVoucher(initialBill.id, 'Rate corrected from 10000 to 12000');

      // 3. Post corrected bill ₹12,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 12000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 12000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
        includeCancelled: true,
      );

      expect(stmt.entries.length, 2);
      expect(stmt.entries[0].status, 'CANCELLED');
      expect(stmt.entries[1].status, 'POSTED');
      expect(stmt.closingBalance, 12000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 16: Source voucher navigation -> Ledger row links to original voucher ID
    // =========================================================================
    test('TEST 16: Ledger entries link back to exact source voucher ID and voucher number', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Royal Departmental Store',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 18000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 18000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 18000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries.first.voucherId, sale.id);
      expect(stmt.entries.first.voucherNo, sale.voucherNo);

      // Verify source voucher can be fetched via repo
      final fetched = await voucherRepo.getVoucherById(stmt.entries.first.voucherId);
      expect(fetched.id, sale.id);
    });

    // =========================================================================
    // TEST 17: A8 integration -> Bill-wise settlement and outstanding info in ledger entries
    // =========================================================================
    test('TEST 17: Ledger statement integrates with A8 bill-wise settlement amounts', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Shiv Shakti Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 1)),
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 25000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      // Partial settlement of ₹10,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 10000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: inv.id, amount: 10000.0)],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      final invEntry = stmt.entries.firstWhere((e) => e.voucherId == inv.id);

      // A8 integration verified inside ledger row:
      expect(invEntry.settledAmount, 10000.0);
      expect(invEntry.outstandingAmount, 15000.0);
      expect(stmt.totalOutstanding, 15000.0);
    });

    // =========================================================================
    // TEST 18: Party outstanding consistency
    // =========================================================================
    test('TEST 18: Party Ledger closing balance reconciles with bill-wise outstanding', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Tirupati Supermart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // 2 Invoices: ₹30,000 and ₹20,000
      final inv1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 30000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 30000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 1)),
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Receipt of ₹15,000 allocated to Inv 1
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 15000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: inv1.id, amount: 15000.0)],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.closingBalance, 35000.0);
      expect(stmt.closingBalanceType, 'DR');
      expect(stmt.totalOutstanding, 35000.0);
    });

    // =========================================================================
    // TEST 19: Pagination / Directory summary
    // =========================================================================
    test('TEST 19: Directory summaries provide complete party overview with balances', () async {
      final now = DateTime.now();
      final p1 = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Apex Traders',
        contactType: ContactType.customer,
        openingBalance: 4000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));
      final p2 = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Bajaj Supplier',
        contactType: ContactType.supplier,
        openingBalance: 6000.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final summaries = await voucherRepo.getPartyLedgerSummaries(companyId: companyA);
      final s1 = summaries.firstWhere((s) => s.contactId == p1.id);
      final s2 = summaries.firstWhere((s) => s.contactId == p2.id);

      expect(s1.openingBalance, 4000.0);
      expect(s1.openingBalanceType, 'DR');
      expect(s2.openingBalance, 6000.0);
      expect(s2.openingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 20: Search/filter
    // =========================================================================
    test('TEST 20: Filtering party ledger by voucher type returns only matching vouchers', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Universal Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: customer.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Filter only RECEIPT
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
        voucherTypeFilter: 'RECEIPT',
      );

      expect(stmt.entries.length, 1);
      expect(stmt.entries.first.voucherType, 'RECEIPT');
    });

    // =========================================================================
    // TEST 21: Large transaction history
    // =========================================================================
    test('TEST 21: High volume of sequential transactions calculates deterministic running balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Bulk Buyer Ltd',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Post 10 alternating sales and receipts
      double expectedBalance = 0.0;
      for (int i = 1; i <= 10; i++) {
        final isSale = i.isOdd;
        final amt = i * 1000.0;
        if (isSale) {
          expectedBalance += amt;
          await voucherRepo.postVoucher(VoucherPostRequest(
            companyId: companyA,
            financialYearId: fyId,
            voucherType: 'SALE',
            voucherDate: now.add(Duration(minutes: i)),
            contactId: customer.id,
            totalAmount: amt,
            ledgerEntries: [
              LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: amt, credit: 0.0),
              const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 0.0), // balanced via total
            ],
          ));
        } else {
          expectedBalance -= amt;
          await voucherRepo.postVoucher(VoucherPostRequest(
            companyId: companyA,
            financialYearId: fyId,
            voucherType: 'RECEIPT',
            voucherDate: now.add(Duration(minutes: i)),
            contactId: customer.id,
            totalAmount: amt,
            ledgerEntries: [
              LedgerEntryInput(accountId: bankAccountId, debit: amt, credit: 0.0),
              LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: amt),
            ],
          ));
        }
      }

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: customer.id);
      expect(stmt.entries.length, 10);
      expect(stmt.closingBalance, expectedBalance.abs());
      expect(stmt.reconciles, true);
    });

    // =========================================================================
    // TEST 22: RLS & Multi-tenant security
    // =========================================================================
    test('TEST 22: Company isolation prevents loading contacts from another company in summaries', () async {
      final now = DateTime.now();
      await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyB,
        name: 'Company B Isolated Party',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final summariesA = await voucherRepo.getPartyLedgerSummaries(companyId: companyA);
      final hasCrossCompany = summariesA.any((s) => s.contactName == 'Company B Isolated Party');
      expect(hasCrossCompany, false);
    });

    // =========================================================================
    // TEST 23: Debit/Credit reconciliation
    // =========================================================================
    test('TEST 23: Mathematical reconciliation check: Signed Op + Net Period Movement == Signed Closing', () async {
      final now = DateTime.now();
      final party = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Zenith Logistics',
        contactType: ContactType.supplier,
        openingBalance: 15000.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      // Purchase ₹30,000 (Cr)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now.subtract(const Duration(days: 2)),
        contactId: party.id,
        totalAmount: 30000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: party.ledgerAccountId!, debit: 0.0, credit: 30000.0),
        ],
      ));

      // Payment ₹20,000 (Dr)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: party.id,
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: party.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: party.id);
      expect(stmt.reconciles, true);
      expect(stmt.closingBalance, 25000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // =========================================================================
    // TEST 24: Existing A2–A8 regression
    // =========================================================================
    test('TEST 24: Existing A2-A8 operations remain completely intact alongside A9 ledger queries', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Regression Validation Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // A5 Purchase Bill
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // A7 Payment with A8 Allocation
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 4000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0)],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // Verify A8
      final outstanding = await voucherRepo.getBillWiseOutstanding(companyId: companyA, contactId: supplier.id);
      expect(outstanding.first.outstandingAmount, 6000.0);

      // Verify A9
      final ledger = await voucherRepo.getPartyLedgerStatement(companyId: companyA, contactId: supplier.id);
      expect(ledger.closingBalance, 6000.0);
      expect(ledger.closingBalanceType, 'CR');
      expect(ledger.reconciles, true);
    });
  });
}

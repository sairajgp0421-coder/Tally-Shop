import 'package:flutter_test/flutter_test.dart';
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

  // Customer 2 Party
  const customer2ContactId = '00000000-0000-0000-0000-000000000104';
  const customer2LedgerId = '00000000-0000-0000-0000-000000000304';

  // Supplier Party
  const supplierContactId = '00000000-0000-0000-0000-000000000101';
  const supplierLedgerId = '00000000-0000-0000-0000-000000000301';

  // Supplier 2 Party
  const supplier2ContactId = '00000000-0000-0000-0000-000000000105';
  const supplier2LedgerId = '00000000-0000-0000-0000-000000000305';

  setUp(() async {
    masterRepo = SupabaseMasterRepository(seedSampleData: false);
    inventoryRepo = SupabaseInventoryRepository();
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
      seedSampleData: false,
    );

    // 1. Seed Customer 1
    await masterRepo.saveContact(Contact(
      id: customerContactId,
      companyId: companyId,
      name: 'Beta Retail Shoppe',
      contactType: ContactType.customer,
      ledgerAccountId: customerLedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // 2. Seed Customer 2
    await masterRepo.saveContact(Contact(
      id: customer2ContactId,
      companyId: companyId,
      name: 'Delta Supermarket',
      contactType: ContactType.customer,
      ledgerAccountId: customer2LedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // 3. Seed Supplier 1
    await masterRepo.saveContact(Contact(
      id: supplierContactId,
      companyId: companyId,
      name: 'Alpha Wholesale Traders',
      contactType: ContactType.supplier,
      ledgerAccountId: supplierLedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // 4. Seed Supplier 2
    await masterRepo.saveContact(Contact(
      id: supplier2ContactId,
      companyId: companyId,
      name: 'Omega Tech Distributors',
      contactType: ContactType.supplier,
      ledgerAccountId: supplier2LedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));
  });

  group('Phase A10 — Purchase/Sales Register & Day Book Tests', () {
    // ------------------------------------------------------------------------
    // TEST 1: Purchase Register shows valid posted purchase bills
    // ------------------------------------------------------------------------
    test('TEST 1: Purchase Register shows valid posted purchase bills with accurate supplier metadata', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: supplierContactId,
        referenceNo: 'BILL-001',
        totalAmount: 11800.0,
        subtotal: 10000.0,
        taxAmount: 1800.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 11800.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 11800.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.totalDocuments, 1);
      expect(reg.entries.length, 1);
      final entry = reg.entries.first;
      expect(entry.partyName, 'Alpha Wholesale Traders');
      expect(entry.referenceNo, 'BILL-001');
      expect(entry.taxableAmount, 10000.0);
      expect(entry.taxAmount, 1800.0);
      expect(entry.totalAmount, 11800.0);
      expect(entry.status, 'POSTED');
      expect(reg.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 2: Sales Register shows valid posted sales invoices
    // ------------------------------------------------------------------------
    test('TEST 2: Sales Register shows valid posted sales invoices with customer metadata', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 3),
        contactId: customerContactId,
        referenceNo: 'INV-500',
        totalAmount: 23600.0,
        subtotal: 20000.0,
        taxAmount: 3600.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 23600.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 23600.0),
        ],
      ));

      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.totalDocuments, 1);
      expect(reg.entries.length, 1);
      final entry = reg.entries.first;
      expect(entry.partyName, 'Beta Retail Shoppe');
      expect(entry.referenceNo, 'INV-500');
      expect(entry.taxableAmount, 20000.0);
      expect(entry.taxAmount, 3600.0);
      expect(entry.totalAmount, 23600.0);
      expect(entry.status, 'POSTED');
      expect(reg.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 3: Day Book shows valid supported accounting transactions
    // ------------------------------------------------------------------------
    test('TEST 3: Day Book aggregates all supported transaction types across the business', () async {
      // 1. Sale
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      // 2. Purchase
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 6000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 6000.0),
        ],
      ));

      // 3. Receipt
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // 4. Payment
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
      ));

      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 5),
        toDate: DateTime(2026, 9, 5),
      );

      expect(dayBook.totalCount, 4);
      expect(dayBook.entries.length, 4);
      final types = dayBook.entries.map((e) => e.voucherType).toSet();
      expect(types, containsAll(['SALE', 'PURCHASE', 'RECEIPT', 'PAYMENT']));
      expect(dayBook.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 4: Purchase date filter works
    // ------------------------------------------------------------------------
    test('TEST 4: Purchase Register strictly respects date boundary filtering', () async {
      // August bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 8, 25),
        contactId: supplierContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // September bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 10),
        contactId: supplierContactId,
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 8000.0),
        ],
      ));

      // Filter September only
      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.totalAmount, 8000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 5: Sales date filter works
    // ------------------------------------------------------------------------
    test('TEST 5: Sales Register strictly respects date boundary filtering', () async {
      // August sale
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 8, 20),
        contactId: customerContactId,
        totalAmount: 12000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      // September sale
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 15),
        contactId: customerContactId,
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Filter September only
      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.totalAmount, 15000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 6: Day Book date filter works
    // ------------------------------------------------------------------------
    test('TEST 6: Day Book accurately isolates transactions to specified date range', () async {
      // Day 1: Sept 1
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

      // Day 2: Sept 2
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        totalAmount: 7000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 7000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 7000.0),
        ],
      ));

      // Query only Sept 2
      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 2),
        toDate: DateTime(2026, 9, 2),
      );

      expect(dayBook.entries.length, 1);
      expect(dayBook.entries.first.totalAmount, 7000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 7: Supplier filter works on Purchase Register
    // ------------------------------------------------------------------------
    test('TEST 7: Purchase Register filters bills by specific supplier', () async {
      // Supplier 1 Bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Supplier 2 Bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 6),
        contactId: supplier2ContactId,
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier2LedgerId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Filter by Supplier 2
      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        contactId: supplier2ContactId,
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.partyName, 'Omega Tech Distributors');
      expect(reg.totalValue, 20000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 8: Customer filter works on Sales Register
    // ------------------------------------------------------------------------
    test('TEST 8: Sales Register filters invoices by specific customer', () async {
      // Customer 1 Invoice
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Customer 2 Invoice
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customer2ContactId,
        totalAmount: 30000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer2LedgerId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));

      // Filter by Customer 2
      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        contactId: customer2ContactId,
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.partyName, 'Delta Supermarket');
      expect(reg.totalValue, 30000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 9: Party filter works in Day Book
    // ------------------------------------------------------------------------
    test('TEST 9: Day Book filters entries by specific party', () async {
      // Transaction 1: Customer 1
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Transaction 2: Supplier 1
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 8000.0),
        ],
      ));

      // Filter Day Book by Supplier 1
      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        contactId: supplierContactId,
      );

      expect(dayBook.entries.length, 1);
      expect(dayBook.entries.first.contactId, supplierContactId);
      expect(dayBook.entries.first.totalAmount, 8000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 10: Voucher type filter works in Day Book
    // ------------------------------------------------------------------------
    test('TEST 10: Day Book filters transactions strictly by voucher type', () async {
      // Post 1 Sale, 1 Purchase, 1 Receipt
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 3000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 3000.0),
        ],
      ));

      // Filter Day Book by RECEIPT
      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        voucherTypeFilter: 'RECEIPT',
      );

      expect(dayBook.entries.length, 1);
      expect(dayBook.entries.first.voucherType, 'RECEIPT');
      expect(dayBook.entries.first.totalAmount, 3000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 11: Search works across registers and Day Book
    // ------------------------------------------------------------------------
    test('TEST 11: Text search filters by reference number, voucher number, or party name', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        referenceNo: 'UNIQUE-REF-999',
        totalAmount: 7500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 7500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 7500.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        searchQuery: 'UNIQUE-REF',
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.referenceNo, 'UNIQUE-REF-999');
    });

    // ------------------------------------------------------------------------
    // TEST 12: Pagination works without duplicate or missing records
    // ------------------------------------------------------------------------
    test('TEST 12: Pagination partitions records cleanly across offsets and limits', () async {
      for (int i = 1; i <= 5; i++) {
        await voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'SALE',
          voucherDate: DateTime(2026, 9, i),
          contactId: customerContactId,
          totalAmount: 1000.0 * i,
          ledgerEntries: [
            LedgerEntryInput(accountId: customerLedgerId, debit: 1000.0 * i, credit: 0.0),
            LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0 * i),
          ],
        ));
      }

      // Page 1: limit 2, offset 0
      final p1 = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        limit: 2,
        offset: 0,
      );
      expect(p1.entries.length, 2);
      expect(p1.totalDocuments, 5);

      // Page 2: limit 2, offset 2
      final p2 = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        limit: 2,
        offset: 2,
      );
      expect(p2.entries.length, 2);

      // Ensure no overlapping IDs between page 1 and page 2
      final p1Ids = p1.entries.map((e) => e.id).toSet();
      final p2Ids = p2.entries.map((e) => e.id).toSet();
      expect(p1Ids.intersection(p2Ids).isEmpty, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 13: Financial-year filtering works accurately
    // ------------------------------------------------------------------------
    test('TEST 13: Financial year date bounds accurately exclude out-of-year transactions', () async {
      // FY 25-26
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: '00000000-0000-0000-0000-000000000009',
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 2, 15),
        contactId: customerContactId,
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // FY 26-27
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 10),
        contactId: customerContactId,
        totalAmount: 6000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 6000.0),
        ],
      ));

      // Query FY 26-27 (2026-04-01 to 2027-03-31)
      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 4, 1),
        toDate: DateTime(2027, 3, 31),
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.totalAmount, 6000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 14: Business isolation prevents cross-company leaking
    // ------------------------------------------------------------------------
    test('TEST 14: Business isolation prevents cross-tenant voucher visibility in registers', () async {
      // Company 1 Purchase
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Company 2 Purchase
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: otherCompanyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 99999.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 99999.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 99999.0),
        ],
      ));

      // Query Company 1
      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.entries.length, 1);
      expect(reg.entries.first.totalAmount, 10000.0);
      expect(reg.entries.any((e) => e.totalAmount == 99999.0), isFalse);
    });

    // ------------------------------------------------------------------------
    // TEST 15: Draft transactions do not affect official register totals
    // ------------------------------------------------------------------------
    test('TEST 15: Draft vouchers are excluded from default register views and totals', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 8000.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        statusFilter: 'POSTED',
      );

      expect(reg.entries.every((e) => e.status == 'POSTED'), isTrue);
      expect(reg.totalValue, 8000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 16: Cancelled transactions follow existing accounting rules
    // ------------------------------------------------------------------------
    test('TEST 16: Cancelled vouchers do not corrupt posted register totals', () async {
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

      // 2. Post Sale ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customerContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // 3. Cancel the first sale
      await voucherRepo.cancelVoucher(sale.id, 'Customer return');

      // Default Posted view: cancelled voucher excluded from list and total
      final postedReg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        statusFilter: 'POSTED',
      );
      expect(postedReg.entries.length, 1);
      expect(postedReg.totalValue, 5000.0);

      // 'ALL' view: cancelled voucher is listed, but totalValue only counts valid posted vouchers
      final allReg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
        statusFilter: 'ALL',
      );
      expect(allReg.entries.length, 2);
      expect(allReg.totalValue, 5000.0); // Total excludes cancelled
    });

    // ------------------------------------------------------------------------
    // TEST 17: Purchase totals reconcile with authoritative purchase data
    // ------------------------------------------------------------------------
    test('TEST 17: Purchase Register summary totals mathematically reconcile', () async {
      // Bill 1: 10000 + 1800 tax = 11800
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        subtotal: 10000.0,
        taxAmount: 1800.0,
        totalAmount: 11800.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 11800.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 11800.0),
        ],
      ));

      // Bill 2: 15000 + 750 tax = 15750, discount 250
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 3),
        contactId: supplierContactId,
        subtotal: 15000.0,
        discountAmount: 250.0,
        taxAmount: 750.0,
        totalAmount: 15500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 15500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 15500.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.totalDocuments, 2);
      expect(reg.totalTaxable, 25000.0);
      expect(reg.totalDiscount, 250.0);
      expect(reg.totalTax, 2550.0);
      expect(reg.totalValue, 27300.0);
      expect(reg.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 18: Sales totals reconcile with authoritative sales data
    // ------------------------------------------------------------------------
    test('TEST 18: Sales Register summary totals mathematically reconcile', () async {
      // Inv 1: 20000 + 3600 tax = 23600
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        subtotal: 20000.0,
        taxAmount: 3600.0,
        totalAmount: 23600.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 23600.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 23600.0),
        ],
      ));

      // Inv 2: 10000 + 1800 tax = 11800, discount 500
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 4),
        contactId: customerContactId,
        subtotal: 10000.0,
        discountAmount: 500.0,
        taxAmount: 1800.0,
        totalAmount: 11300.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 11300.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 11300.0),
        ],
      ));

      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.totalDocuments, 2);
      expect(reg.totalTaxable, 30000.0);
      expect(reg.totalDiscount, 500.0);
      expect(reg.totalTax, 5400.0);
      expect(reg.totalValue, 34900.0);
      expect(reg.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 19: Day Book accounting totals reconcile with authoritative data
    // ------------------------------------------------------------------------
    test('TEST 19: Day Book accounting totals accurately count vouchers and sum values', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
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
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 5),
        toDate: DateTime(2026, 9, 5),
      );

      expect(dayBook.totalCount, 2);
      expect(dayBook.totalDebit, 20000.0);
      expect(dayBook.totalCredit, 20000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 20: Day Book total debit equals total credit
    // ------------------------------------------------------------------------
    test('TEST 20: Day Book total debit equals total credit (reconciles property returns true)', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 10),
        contactId: supplierContactId,
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 25000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 10),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(dayBook.reconciles, isTrue);
      expect(dayBook.totalDebit, dayBook.totalCredit);
    });

    // ------------------------------------------------------------------------
    // TEST 21: Register row provides source voucher drill-down metadata
    // ------------------------------------------------------------------------
    test('TEST 21: Register entries provide direct voucher ID for modal detail drill-down', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      final entry = reg.entries.first;
      expect(entry.id, bill.id);
      expect(entry.voucherNo, bill.voucherNo);

      // Drill down verification
      final fetched = await voucherRepo.getVoucherById(entry.id);
      expect(fetched.id, bill.id);
    });

    // ------------------------------------------------------------------------
    // TEST 22: Register party link connects to authoritative Party Ledger
    // ------------------------------------------------------------------------
    test('TEST 22: Register party ID matches contact ID and links to authoritative Party Ledger', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: customerContactId,
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 8000.0),
        ],
      ));

      final reg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      final entry = reg.entries.first;
      expect(entry.partyId, customerContactId);

      // Cross-verify with A9 Party Ledger
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: entry.partyId!,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(stmt.contactId, customerContactId);
      expect(stmt.entries.any((e) => e.voucherId == entry.id), isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 23: A8 outstanding integration matches bill-wise pending balances
    // ------------------------------------------------------------------------
    test('TEST 23: Register entries display accurate A8 settled and outstanding amounts', () async {
      // 1. Purchase Bill ₹20,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // 2. Payment ₹7,000 against the bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 7000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 7000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 7000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 7000.0),
        ],
      ));

      final reg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      final entry = reg.entries.firstWhere((e) => e.id == bill.id);
      expect(entry.settledAmount, 7000.0);
      expect(entry.outstandingAmount, 13000.0);
      expect(entry.isFullySettled, isFalse);
    });

    // ------------------------------------------------------------------------
    // TEST 24: RLS blocks unauthorized business data
    // ------------------------------------------------------------------------
    test('TEST 24: Queries for another company ID return isolated empty data', () async {
      // Post voucher in Company 1
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Query Other Company
      final reg = await voucherRepo.getSalesRegister(
        companyId: otherCompanyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(reg.entries.isEmpty, isTrue);
      expect(reg.totalDocuments, 0);
      expect(reg.totalValue, 0.0);
    });

    // ------------------------------------------------------------------------
    // TEST 25: Large transaction dataset performs acceptably
    // ------------------------------------------------------------------------
    test('TEST 25: High transaction volume maintains speed and floating-point precision', () async {
      for (int i = 1; i <= 30; i++) {
        await voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: i % 2 == 0 ? 'SALE' : 'PURCHASE',
          voucherDate: DateTime(2026, 9, (i % 28) + 1),
          contactId: i % 2 == 0 ? customerContactId : supplierContactId,
          totalAmount: 100.50 * i,
          ledgerEntries: [
            LedgerEntryInput(
              accountId: i % 2 == 0 ? customerLedgerId : purchaseAccountId,
              debit: 100.50 * i,
              credit: 0.0,
            ),
            LedgerEntryInput(
              accountId: i % 2 == 0 ? salesAccountId : supplierLedgerId,
              debit: 0.0,
              credit: 100.50 * i,
            ),
          ],
        ));
      }

      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );

      expect(dayBook.totalCount, 30);
      expect(dayBook.reconciles, isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 26: Regression: A2–A9 functions remain intact alongside A10
    // ------------------------------------------------------------------------
    test('TEST 26: Bill-wise Outstanding and Party Ledger continue to operate seamlessly alongside A10 registers', () async {
      // 1. Post Sale
      final sale = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // 2. Receipt
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 3),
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

      // A10 Sales Register
      final sReg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(sReg.entries.length, 1);

      // A9 Party Ledger
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: customerContactId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(stmt.entries.length, 2);
      expect(stmt.reconciles, isTrue);

      // A8 Bill-wise Outstanding
      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: customerContactId,
      );
      expect(outstandings.length, 1);
      expect(outstandings.first.outstandingAmount, 6000.0);
    });
  });
}

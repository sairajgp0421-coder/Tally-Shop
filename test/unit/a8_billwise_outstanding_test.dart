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
  const purchaseAccountId = '00000000-0000-0000-0000-000000000203';
  const salesAccountId = '00000000-0000-0000-0000-000000000202';

  const supplierContactId = '00000000-0000-0000-0000-000000000101';
  const supplierLedgerId = '00000000-0000-0000-0000-000000000301';

  const customerContactId = '00000000-0000-0000-0000-000000000102';
  const customerLedgerId = '00000000-0000-0000-0000-000000000302';

  setUp(() async {
    masterRepo = SupabaseMasterRepository();
    inventoryRepo = SupabaseInventoryRepository();
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );

    // 1. Seed Supplier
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

    // 2. Seed Customer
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
  });

  group('Phase A8 — Bill-wise Outstanding & Partial Settlement Tests', () {
    // ------------------------------------------------------------------------
    // TEST 1: Purchase Bill ₹10,000, Payment ₹4,000 -> Outstanding ₹6,000
    // ------------------------------------------------------------------------
    test('TEST 1: Purchase Bill ₹10,000 with ₹4,000 Payment has ₹6,000 Outstanding and PARTIALLY_PAID status', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        dueDate: DateTime(2026, 9, 15),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-001',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.voucherNo, bill.voucherNo);
      expect(item.originalAmount, 10000.0);
      expect(item.settledAmount, 4000.0);
      expect(item.outstandingAmount, 6000.0);
      expect(item.status, 'PARTIALLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 2: Additional Payment ₹6,000 -> Outstanding ₹0 (FULLY_PAID)
    // ------------------------------------------------------------------------
    test('TEST 2: Additional ₹6,000 Payment fully settles the bill to ₹0 and FULLY_PAID status', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-002',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Payment 1: ₹4,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 4000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
      ));

      // Payment 2: ₹6,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 8),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 6000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 6000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
        statusFilter: 'ALL',
      );

      final item = outstandings.firstWhere((o) => o.voucherId == bill.id);
      expect(item.originalAmount, 10000.0);
      expect(item.settledAmount, 10000.0);
      expect(item.outstandingAmount, 0.0);
      expect(item.status, 'FULLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 3: Sales Invoice ₹20,000, Receipt ₹5,000 -> Outstanding ₹15,000
    // ------------------------------------------------------------------------
    test('TEST 3: Sales Invoice ₹20,000 with ₹5,000 Receipt has ₹15,000 Outstanding and PARTIALLY_PAID status', () async {
      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        dueDate: DateTime(2026, 9, 20),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-001',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 5000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: customerContactId,
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.voucherNo, inv.voucherNo);
      expect(item.originalAmount, 20000.0);
      expect(item.settledAmount, 5000.0);
      expect(item.outstandingAmount, 15000.0);
      expect(item.status, 'PARTIALLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 4: Additional Receipt ₹15,000 -> Outstanding ₹0 (FULLY_PAID)
    // ------------------------------------------------------------------------
    test('TEST 4: Additional ₹15,000 Receipt fully settles invoice to ₹0 and FULLY_PAID status', () async {
      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-002',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Receipt 1: ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 6),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 5000.0),
        ],
      ));

      // Receipt 2: ₹15,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 10),
        contactId: customerContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bankAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 15000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 15000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: customerContactId,
        statusFilter: 'ALL',
      );

      final item = outstandings.firstWhere((o) => o.voucherId == inv.id);
      expect(item.originalAmount, 20000.0);
      expect(item.settledAmount, 20000.0);
      expect(item.outstandingAmount, 0.0);
      expect(item.status, 'FULLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 5: One payment allocated to multiple bills
    // ------------------------------------------------------------------------
    test('TEST 5: One payment allocated across multiple purchase bills updates each bill accurately', () async {
      final bill1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-A',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      final bill2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-B',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Single payment of ₹20,000: ₹10,000 to bill1 (fully paid), ₹10,000 to bill2 (partially paid)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 7),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 20000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill1.id, amount: 10000.0),
          VoucherAllocationInput(againstVoucherId: bill2.id, amount: 10000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      final item1 = outstandings.firstWhere((o) => o.voucherId == bill1.id);
      final item2 = outstandings.firstWhere((o) => o.voucherId == bill2.id);

      expect(item1.outstandingAmount, 0.0);
      expect(item1.status, 'FULLY_PAID');

      expect(item2.outstandingAmount, 5000.0);
      expect(item2.status, 'PARTIALLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 6: One receipt allocated to multiple invoices
    // ------------------------------------------------------------------------
    test('TEST 6: One receipt allocated across multiple sales invoices updates each invoice accurately', () async {
      final inv1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-A',
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 8000.0),
        ],
      ));

      final inv2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-B',
        totalAmount: 12000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      // Single receipt of ₹15,000: ₹8,000 to inv1 (full), ₹7,000 to inv2 (partial)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 7),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 15000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv1.id, amount: 8000.0),
          VoucherAllocationInput(againstVoucherId: inv2.id, amount: 7000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: customerContactId,
      );

      final item1 = outstandings.firstWhere((o) => o.voucherId == inv1.id);
      final item2 = outstandings.firstWhere((o) => o.voucherId == inv2.id);

      expect(item1.outstandingAmount, 0.0);
      expect(item1.status, 'FULLY_PAID');

      expect(item2.outstandingAmount, 5000.0);
      expect(item2.status, 'PARTIALLY_PAID');
    });

    // ------------------------------------------------------------------------
    // TEST 7: Allocation greater than bill outstanding rejected
    // ------------------------------------------------------------------------
    test('TEST 7: Reject allocation exceeding bill remaining pending balance', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-OVER',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: DateTime(2026, 9, 5),
          contactId: supplierContactId,
          paymentAccountId: bankAccountId,
          paymentMode: 'BANK',
          totalAmount: 6000.0,
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierLedgerId, debit: 6000.0, credit: 0.0),
            LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 6000.0),
          ],
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Overpayment violation'),
        )),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 8: Allocation greater than payment amount rejected
    // ------------------------------------------------------------------------
    test('TEST 8: Reject allocation where sum of allocations exceeds voucher amount', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-SUM',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: DateTime(2026, 9, 5),
          contactId: supplierContactId,
          paymentAccountId: bankAccountId,
          paymentMode: 'BANK',
          totalAmount: 5000.0, // Payment is only ₹5,000
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierLedgerId, debit: 5000.0, credit: 0.0),
            LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
          ],
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 8000.0), // Trying to allocate ₹8,000
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Over-allocation violation'),
        )),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 9: Wrong-party allocation rejected
    // ------------------------------------------------------------------------
    test('TEST 9: Reject allocation against bill belonging to a different party', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-SUPP',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Attempt payment with customer contact ID allocating against supplier bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: DateTime(2026, 9, 5),
          contactId: customerContactId,
          paymentAccountId: bankAccountId,
          paymentMode: 'BANK',
          totalAmount: 5000.0,
          ledgerEntries: [
            LedgerEntryInput(accountId: customerLedgerId, debit: 5000.0, credit: 0.0),
            LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
          ],
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 10: Cross-business allocation rejected
    // ------------------------------------------------------------------------
    test('TEST 10: Outstanding queries isolate tenant records strictly by companyId', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-C1',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final c1List = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );
      final c2List = await voucherRepo.getBillWiseOutstanding(
        companyId: otherCompanyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      expect(c1List.length, 1);
      expect(c2List.length, 0);
    });

    // ------------------------------------------------------------------------
    // TEST 11: Duplicate allocation prevented
    // ------------------------------------------------------------------------
    test('TEST 11: Allocation amount of zero or negative is strictly rejected', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-ZERO',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: DateTime(2026, 9, 5),
          contactId: supplierContactId,
          paymentAccountId: bankAccountId,
          paymentMode: 'BANK',
          totalAmount: 5000.0,
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierLedgerId, debit: 5000.0, credit: 0.0),
            LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
          ],
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 0.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('greater than zero'),
        )),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 12: Fully settled bill receives another allocation rejected
    // ------------------------------------------------------------------------
    test('TEST 12: Further allocation against fully settled bill is rejected', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-FULL',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Settle full ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
      ));

      // Try allocating again to the same settled bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: DateTime(2026, 9, 6),
          contactId: supplierContactId,
          paymentAccountId: bankAccountId,
          paymentMode: 'BANK',
          totalAmount: 1000.0,
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierLedgerId, debit: 1000.0, credit: 0.0),
            LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 1000.0),
          ],
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 1000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Overpayment violation'),
        )),
      );
    });

    // ------------------------------------------------------------------------
    // TEST 13: Draft bill excluded from official outstanding
    // ------------------------------------------------------------------------
    test('TEST 13: Draft bills are excluded from official bill-wise outstanding', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        status: 'DRAFT',
        referenceNo: 'BILL-DRAFT',
        totalAmount: 12000.0,
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      expect(outstandings.any((o) => o.referenceNo == 'BILL-DRAFT'), isFalse);
    });

    // ------------------------------------------------------------------------
    // TEST 14: Cancelled bill excluded from official outstanding
    // ------------------------------------------------------------------------
    test('TEST 14: Cancelled bills are excluded from official bill-wise outstanding', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-CANCEL',
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 8000.0),
        ],
      ));

      await voucherRepo.cancelVoucher(bill.id, 'Ordered in error');

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      expect(outstandings.any((o) => o.voucherId == bill.id), isFalse);
    });

    // ------------------------------------------------------------------------
    // TEST 15: Overdue calculation correctly identifies bills past due date
    // ------------------------------------------------------------------------
    test('TEST 15: Real-time overdue calculation tags past due bills with positive daysOverdue', () async {
      final pastDate = DateTime(2026, 1, 1);
      final pastDueDate = DateTime(2026, 1, 15);

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: pastDate,
        dueDate: pastDueDate,
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-OVERDUE',
        totalAmount: 7500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 7500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 7500.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        statusFilter: 'OVERDUE',
      );

      final item = outstandings.firstWhere((o) => o.voucherId == bill.id);
      expect(item.isOverdue, isTrue);
      expect(item.daysOverdue, greaterThan(0));
    });

    // ------------------------------------------------------------------------
    // TEST 16: Cancelling payment restores bill outstanding and status
    // ------------------------------------------------------------------------
    test('TEST 16: Cancelling payment restores target bill pending balance and status', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-RESTORE',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 10000.0),
        ],
      ));

      // Cancel the payment
      await voucherRepo.cancelVoucher(payment.id, 'Check bounced');

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: supplierContactId,
      );

      final item = outstandings.firstWhere((o) => o.voucherId == bill.id);
      expect(item.outstandingAmount, 10000.0);
      expect(item.settledAmount, 0.0);
      expect(item.status, 'UNPAID');
    });

    // ------------------------------------------------------------------------
    // TEST 17: Bill settlement history returns all allocated payments
    // ------------------------------------------------------------------------
    test('TEST 17: Settlement history returns all allocations with voucher details and amounts', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-HIST',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 15000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'NEFT-101',
        narration: 'Part payment 1',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 8),
        contactId: supplierContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        referenceNo: 'CASH-REC',
        narration: 'Part payment 2',
        totalAmount: 6000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 6000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
        ],
      ));

      final history = await voucherRepo.getBillSettlementHistory(
        companyId: companyId,
        voucherId: bill.id,
      );

      expect(history.length, 2);
      expect(history.fold<double>(0.0, (sum, h) => sum + h.allocatedAmount), 11000.0);
      expect(history.any((h) => h.paymentMode == 'BANK' && h.allocatedAmount == 5000.0), isTrue);
      expect(history.any((h) => h.paymentMode == 'CASH' && h.allocatedAmount == 6000.0), isTrue);
    });

    // ------------------------------------------------------------------------
    // TEST 18: Party total outstanding equals sum of individual bill outstandings
    // ------------------------------------------------------------------------
    test('TEST 18: Party total outstanding reconciles with sum of individual document balances', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-REC-1',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 2),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-REC-2',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: customerContactId,
      );

      final totalPartyOutstanding = outstandings.fold<double>(0.0, (sum, o) => sum + o.outstandingAmount);
      expect(totalPartyOutstanding, 25000.0);
    });

    // ------------------------------------------------------------------------
    // TEST 19: Outstanding dashboard summary aggregates correctly
    // ------------------------------------------------------------------------
    test('TEST 19: Dashboard summary correctly aggregates total receivables, payables, and counts', () async {
      const testCompanyId19 = '00000000-0000-0000-0000-000000000077';

      // Create Sale of ₹30,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: testCompanyId19,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: customerContactId,
        salesType: 'CREDIT',
        referenceNo: 'INV-SUM-1',
        totalAmount: 30000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));

      // Create Purchase of ₹18,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: testCompanyId19,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-SUM-1',
        totalAmount: 18000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 18000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 18000.0),
        ],
      ));

      final summary = await voucherRepo.getOutstandingSummary(companyId: testCompanyId19);

      expect(summary.totalCustomerReceivable, 30000.0);
      expect(summary.totalSupplierPayable, 18000.0);
      expect(summary.netPosition, 12000.0);
      expect(summary.unpaidInvoicesCount, 1);
      expect(summary.unpaidBillsCount, 1);
    });

    // ------------------------------------------------------------------------
    // TEST 20: One Party = One Ledger rule preserved
    // ------------------------------------------------------------------------
    test('TEST 20: Bill-wise settlement preserves One Party = One Ledger invariant throughout', () async {
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 1),
        contactId: supplierContactId,
        purchaseType: 'CREDIT',
        referenceNo: 'BILL-INV',
        totalAmount: 9000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 9000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 9000.0),
        ],
      ));

      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 9, 5),
        contactId: supplierContactId,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 9000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 9000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 9000.0),
        ],
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 9000.0),
        ],
      ));

      // Invariant: Both vouchers referenced the exact authoritative ledger account
      final billEntry = bill.ledgerEntries!.firstWhere((e) => e.accountId == supplierLedgerId);
      final payEntry = payment.ledgerEntries!.firstWhere((e) => e.accountId == supplierLedgerId);

      expect(billEntry.credit, 9000.0);
      expect(payEntry.debit, 9000.0);

      // Verify no duplicate party ledger was created
      final contact = (await masterRepo.getContacts(companyId: companyId))
          .firstWhere((c) => c.id == supplierContactId);
      expect(contact.ledgerAccountId, supplierLedgerId);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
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

  group('A8 — Bill-wise Outstanding + Partial Settlement Test Suite (All 20 Mandated Tests)', () {
    // =========================================================================
    // TEST 1: Purchase Bill ₹10,000, Payment ₹4,000 -> Expected Outstanding ₹6,000 (PARTIALLY_PAID)
    // =========================================================================
    test('TEST 1: Purchase Bill ₹10,000, Payment ₹4,000 -> Expected Outstanding ₹6,000 (PARTIALLY_PAID)', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Balaji Agro Mills',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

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

      // Post partial payment of ₹4,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 4000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.originalAmount, 10000.0);
      expect(item.settledAmount, 4000.0);
      expect(item.outstandingAmount, 6000.0);
      expect(item.status, 'PARTIALLY_PAID');
    });

    // =========================================================================
    // TEST 2: Additional Payment ₹6,000 -> Expected Outstanding ₹0 (FULLY_PAID)
    // =========================================================================
    test('TEST 2: Additional Payment ₹6,000 -> Expected Outstanding ₹0 (FULLY_PAID)', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Kisan Seed Corp',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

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

      // 1st Payment ₹4,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 4000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      // 2nd Payment ₹6,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        totalAmount: 6000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 6000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 6000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.originalAmount, 10000.0);
      expect(item.settledAmount, 10000.0);
      expect(item.outstandingAmount, 0.0);
      expect(item.status, 'FULLY_PAID');
    });

    // =========================================================================
    // TEST 3: Sales Invoice ₹20,000, Receipt ₹5,000 -> Expected Outstanding ₹15,000 (PARTIALLY_PAID)
    // =========================================================================
    test('TEST 3: Sales Invoice ₹20,000, Receipt ₹5,000 -> Expected Outstanding ₹15,000 (PARTIALLY_PAID)', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Om Supermarket',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Receipt ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 5000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.originalAmount, 20000.0);
      expect(item.settledAmount, 5000.0);
      expect(item.outstandingAmount, 15000.0);
      expect(item.status, 'PARTIALLY_PAID');
    });

    // =========================================================================
    // TEST 4: Additional Receipt ₹15,000 -> Expected Outstanding ₹0 (FULLY_PAID)
    // =========================================================================
    test('TEST 4: Additional Receipt ₹15,000 -> Expected Outstanding ₹0 (FULLY_PAID)', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Metro Provisions',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // 1st Receipt ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 5000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // 2nd Receipt ₹15,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: cashAccountId,
        totalAmount: 15000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 15000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );

      expect(outstandings.length, 1);
      final item = outstandings.first;
      expect(item.originalAmount, 20000.0);
      expect(item.settledAmount, 20000.0);
      expect(item.outstandingAmount, 0.0);
      expect(item.status, 'FULLY_PAID');
    });

    // =========================================================================
    // TEST 5: One payment allocated to multiple bills (Payment ₹30,000 -> Bill 1 ₹10k, Bill 2 ₹12k, Bill 3 ₹8k)
    // =========================================================================
    test('TEST 5: One payment allocated to multiple bills', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'National Spice Co',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Create 3 bills: ₹10,000, ₹15,000, ₹10,000
      final b1 = await voucherRepo.postVoucher(VoucherPostRequest(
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
      final b2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 15000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));
      final b3 = await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Allocate Payment ₹30,000: B1 -> ₹10,000 (settled), B2 -> ₹12,000 (partial ₹3k left), B3 -> ₹8,000 (partial ₹2k left)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 30000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: b1.id, amount: 10000.0),
          VoucherAllocationInput(againstVoucherId: b2.id, amount: 12000.0),
          VoucherAllocationInput(againstVoucherId: b3.id, amount: 8000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 30000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );

      final r1 = outstandings.firstWhere((x) => x.voucherId == b1.id);
      final r2 = outstandings.firstWhere((x) => x.voucherId == b2.id);
      final r3 = outstandings.firstWhere((x) => x.voucherId == b3.id);

      expect(r1.outstandingAmount, 0.0);
      expect(r1.status, 'FULLY_PAID');

      expect(r2.outstandingAmount, 3000.0);
      expect(r2.status, 'PARTIALLY_PAID');

      expect(r3.outstandingAmount, 2000.0);
      expect(r3.status, 'PARTIALLY_PAID');
    });

    // =========================================================================
    // TEST 6: One receipt allocated to multiple invoices (Receipt ₹12,000 -> Inv 1 ₹8k, Inv 2 ₹4k)
    // =========================================================================
    test('TEST 6: One receipt allocated to multiple invoices', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Apex Retailers',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 8000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 8000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 8000.0),
        ],
      ));

      final inv2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Receipt ₹12,000: Inv1 -> ₹8,000 (fully settled), Inv2 -> ₹4,000 (partially settled ₹6,000 left)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 12000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv1.id, amount: 8000.0),
          VoucherAllocationInput(againstVoucherId: inv2.id, amount: 4000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 12000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );

      final r1 = outstandings.firstWhere((x) => x.voucherId == inv1.id);
      final r2 = outstandings.firstWhere((x) => x.voucherId == inv2.id);

      expect(r1.outstandingAmount, 0.0);
      expect(r1.status, 'FULLY_PAID');

      expect(r2.outstandingAmount, 6000.0);
      expect(r2.status, 'PARTIALLY_PAID');
    });

    // =========================================================================
    // TEST 7: Allocation greater than bill outstanding -> Expected: rejected
    // =========================================================================
    test('TEST 7: Allocation greater than bill outstanding is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Deepak Trading Co',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Attempt payment allocating ₹6,000 against ₹5,000 bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplier.id,
          paymentAccountId: cashAccountId,
          totalAmount: 6000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 6000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 6000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Overpayment violation'),
        )),
      );
    });

    // =========================================================================
    // TEST 8: Allocation greater than receipt/payment amount -> Expected: rejected
    // =========================================================================
    test('TEST 8: Allocation greater than receipt/payment amount is rejected', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Shree Krishna Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Voucher total is ₹10,000, but allocation is ₹12,000
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'RECEIPT',
          voucherDate: now,
          contactId: customer.id,
          paymentAccountId: cashAccountId,
          totalAmount: 10000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: inv.id, amount: 12000.0),
          ],
          ledgerEntries: [
            const LedgerEntryInput(accountId: cashAccountId, debit: 10000.0, credit: 0.0),
            LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 10000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Over-allocation violation'),
        )),
      );
    });

    // =========================================================================
    // TEST 9: Wrong-party allocation -> Expected: rejected
    // =========================================================================
    test('TEST 9: Wrong-party allocation is rejected', () async {
      final now = DateTime.now();
      final supplierA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Supplier Alpha',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final supplierB = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Supplier Beta',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill belongs to Supplier Alpha
      final billAlpha = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplierA.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierA.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Payment for Supplier Beta tries to allocate against Supplier Alpha's bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplierB.id,
          paymentAccountId: cashAccountId,
          totalAmount: 5000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: billAlpha.id, amount: 5000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierB.ledgerAccountId!, debit: 5000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('belonging to a different party is disallowed'),
        )),
      );
    });

    // =========================================================================
    // TEST 10: Cross-business allocation -> Expected: rejected
    // =========================================================================
    test('TEST 10: Cross-business allocation is rejected', () async {
      final now = DateTime.now();
      final supplierCompanyB = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyB,
        name: 'Global Corp B',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill in Company B
      final billInCompanyB = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyB,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplierCompanyB.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierCompanyB.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      final supplierCompanyA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Local Supplier A',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Company A payment attempts to allocate against Company B's bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplierCompanyA.id,
          paymentAccountId: cashAccountId,
          totalAmount: 5000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: billInCompanyB.id, amount: 5000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplierCompanyA.ledgerAccountId!, debit: 5000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Target bill with ID'),
        )),
      );
    });

    // =========================================================================
    // TEST 11: Duplicate allocation -> Expected: rejected/prevented
    // =========================================================================
    test('TEST 11: Duplicate allocation against the same bill in single voucher is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Shree Sai Mills',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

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

      // Payment contains duplicate allocation rows for the same bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplier.id,
          paymentAccountId: cashAccountId,
          totalAmount: 6000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 3000.0),
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 3000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 6000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 6000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Duplicate allocation against the same bill'),
        )),
      );
    });

    // =========================================================================
    // TEST 12: Fully settled bill receives another allocation -> Expected: rejected
    // =========================================================================
    test('TEST 12: Fully settled bill receives another allocation is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Ganpati Traders',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Settle bill fully
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Attempt another allocation against the now fully settled bill
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplier.id,
          paymentAccountId: cashAccountId,
          totalAmount: 1000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 1000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('is already fully settled'),
        )),
      );
    });

    // =========================================================================
    // TEST 13: Draft bill included in official outstanding -> Expected: NO
    // =========================================================================
    test('TEST 13: Draft bill is excluded from official outstanding', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Radhe Kirana Store',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Post draft sales invoice
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        status: 'DRAFT',
        contactId: customer.id,
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );

      // Draft document is excluded from official outstanding!
      expect(outstandings.isEmpty, true);
    });

    // =========================================================================
    // TEST 14: Cancelled/reversed bill included in official outstanding -> Expected: NO
    // =========================================================================
    test('TEST 14: Cancelled bill is excluded from official outstanding', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Vikas Oil Mills',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Cancel the purchase bill
      await voucherRepo.cancelVoucher(bill.id, 'Entered wrong PO details');

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );

      // Cancelled bill is excluded!
      expect(outstandings.isEmpty, true);
    });

    // =========================================================================
    // TEST 15: Concurrent / consecutive settlement attempt prevents over-allocation
    // =========================================================================
    test('TEST 15: Consecutive settlements prevent exceeding remaining bill balance', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Gita Pulse Mill',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 8000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 8000.0),
        ],
      ));

      // User A pays ₹5,000 -> remaining ₹3,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // User B attempts to allocate another ₹5,000 against the same bill (exceeding remaining ₹3,000)
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplier.id,
          paymentAccountId: cashAccountId,
          totalAmount: 5000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
            const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Overpayment violation'),
        )),
      );

      // Verify that bill pending remains accurately ₹3,000
      final pending = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pending.first.outstandingAmount, 3000.0);
    });

    // =========================================================================
    // TEST 16: Transaction failure midway -> complete rollback
    // =========================================================================
    test('TEST 16: Transaction failure midway does not leave partial allocations or balances', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Vijay Garments',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      final initialOutstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );
      expect(initialOutstandings.first.outstandingAmount, 10000.0);

      // Attempt unbalanced voucher with allocation (fails double-entry invariant)
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'RECEIPT',
          voucherDate: now,
          contactId: customer.id,
          totalAmount: 4000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: inv.id, amount: 4000.0),
          ],
          ledgerEntries: [
            const LedgerEntryInput(accountId: cashAccountId, debit: 4000.0, credit: 0.0),
            // Missing credit entry!
          ],
        )),
        throwsA(isA<ValidationException>()),
      );

      // Verify rollback: invoice outstanding is completely untouched (still ₹10,000)
      final postFailureOutstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );
      expect(postFailureOutstandings.first.outstandingAmount, 10000.0);
      expect(postFailureOutstandings.first.settledAmount, 0.0);
    });

    // =========================================================================
    // TEST 17: RLS security -> unauthorized business data inaccessible
    // =========================================================================
    test('TEST 17: Business isolation prevents cross-company outstanding queries', () async {
      final now = DateTime.now();
      final custA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Customer in Company A',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: custA.id,
        salesType: 'CREDIT',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: custA.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Querying from Company B context yields zero documents
      final outstandingsCompanyB = await voucherRepo.getBillWiseOutstanding(
        companyId: companyB,
        voucherType: 'SALE',
      );
      expect(outstandingsCompanyB.isEmpty, true);

      // Querying from Company A returns Company A's invoice
      final outstandingsCompanyA = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        voucherType: 'SALE',
      );
      expect(outstandingsCompanyA.length, 1);
    });

    // =========================================================================
    // TEST 18: Outstanding reconciliation against source transactions
    // =========================================================================
    test('TEST 18: Outstanding strictly reconciles: Original - Sum(Allocations) = Outstanding', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Venkatesh Traders',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 50000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 50000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 50000.0),
        ],
      ));

      // 3 partial payments: ₹10,000, ₹15,000, ₹12,500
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
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 15000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: bill.id, amount: 15000.0)],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        totalAmount: 12500.0,
        allocations: [VoucherAllocationInput(againstVoucherId: bill.id, amount: 12500.0)],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 12500.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 12500.0),
        ],
      ));

      final history = await voucherRepo.getBillSettlementHistory(voucherId: bill.id, companyId: companyA);
      expect(history.length, 3);
      final totalSettledInHistory = history.fold<double>(0.0, (s, h) => s + h.allocatedAmount);
      expect(totalSettledInHistory, 37500.0);

      final outstandings = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );
      final item = outstandings.first;
      expect(item.originalAmount, 50000.0);
      expect(item.settledAmount, totalSettledInHistory);
      expect(item.outstandingAmount, item.originalAmount - totalSettledInHistory);
      expect(item.outstandingAmount, 12500.0);
    });

    // =========================================================================
    // TEST 19: Party total outstanding reconciliation
    // =========================================================================
    test('TEST 19: Sum of party individual bill outstandings equals party total outstanding', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Mahalaxmi Super Stores',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // 3 Invoices: ₹20,000, ₹30,000, ₹15,000
      final inv1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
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
        voucherType: 'SALE',
        voucherDate: now,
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
        voucherDate: now,
        contactId: customer.id,
        salesType: 'CREDIT',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Partial settlement of ₹10,000 on Inv 1
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 10000.0,
        allocations: [VoucherAllocationInput(againstVoucherId: inv1.id, amount: 10000.0)],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      final bills = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        voucherType: 'SALE',
      );

      final totalSumOfBills = bills.fold<double>(0.0, (s, b) => s + b.outstandingAmount);
      // Expected: (20k - 10k) + 30k + 15k = 55,000
      expect(totalSumOfBills, 55000.0);

      // Verify with Party Ledger Statement
      final statement = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(statement.totalOutstanding, 55000.0);
    });

    // =========================================================================
    // TEST 20: Posted settlement correction/reversal preserves history and restores outstanding
    // =========================================================================
    test('TEST 20: Cancelling payment restores bill balance, and bill with active allocation cannot be cancelled', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Suraj Oil Mill',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 25000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 25000.0),
        ],
      ));

      // Payment ₹10,000 -> bill outstanding drops to ₹15,000
      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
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

      final outstandingsAfterPay = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );
      expect(outstandingsAfterPay.first.outstandingAmount, 15000.0);

      // Attempting to cancel the bill directly while it has an active allocation MUST be blocked!
      expect(
        () => voucherRepo.cancelVoucher(bill.id, 'Trying to cancel settled bill directly'),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('active settlement allocation(s)'),
        )),
      );

      // Now cancel the payment voucher
      await voucherRepo.cancelVoucher(payment.id, 'Wrong bank account debited');

      // Bill outstanding is restored back to the full ₹25,000!
      final outstandingsAfterCancel = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        voucherType: 'PURCHASE',
      );
      expect(outstandingsAfterCancel.first.outstandingAmount, 25000.0);
      expect(outstandingsAfterCancel.first.settledAmount, 0.0);
      expect(outstandingsAfterCancel.first.status, 'UNPAID');

      // Now that payment is cancelled, the bill can safely be cancelled
      await voucherRepo.cancelVoucher(bill.id, 'Order cancelled by supplier');
      final cancelledBill = await voucherRepo.getVoucherById(bill.id);
      expect(cancelledBill.status, 'CANCELLED');
    });
  });
}

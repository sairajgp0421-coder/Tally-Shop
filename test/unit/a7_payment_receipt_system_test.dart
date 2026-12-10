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

  group('A7 — Payment + Receipt Test Suite (All 41 Scenarios)', () {
    // =========================================================================
    // I. PAYMENT TESTS (1 - 10)
    // =========================================================================

    test('1. Supplier payment debits supplier ledger and reduces supplier payable', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Goyal Rice Mills',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Post initial purchase bill of ₹10,000
      final purchaseVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'BILL-101',
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Post Payment of ₹4,000
      final paymentReq = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'NEFT-001',
        totalAmount: 4000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: purchaseVoucher.id, amount: 4000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
      );

      final payment = await voucherRepo.postVoucher(paymentReq);
      expect(payment.id, isNotEmpty);
      expect(payment.status, 'POSTED');

      // Verify supplier payable reduced to ₹6,000
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(stmt.closingBalance, 6000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    test('2. Both-party entity is valid for receiving payments as a supplier', () async {
      final now = DateTime.now();
      final dualParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Metro Wholesale (Both)',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: dualParty.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 2500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: dualParty.ledgerAccountId!, debit: 2500.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.status, 'POSTED');
    });

    test('3. Cash payment credits Cash account and debits Supplier', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Local Packaging Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 1500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1500.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.paymentMode, 'CASH');
      expect(v.paymentAccountId, cashAccountId);
    });

    test('4. Bank payment credits Bank account and debits Supplier', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Oil Refineries Ltd',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'RTGS-999',
        totalAmount: 18000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 18000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 18000.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.paymentMode, 'BANK');
      expect(v.totalAmount, 18000.0);
    });

    test('5. Partial payment reduces bill outstanding by exact paid amount', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Flour Mills Co',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'BILL-50K',
        totalAmount: 50000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 50000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 50000.0),
        ],
      ));

      // Partial payment ₹20,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 20000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 20000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      final outstanding = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(outstanding.first.outstandingAmount, 30000.0);
      expect(outstanding.first.status, 'PARTIALLY_PAID');
    });

    test('6. Full payment completely settles purchase bill to zero outstanding', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Spice Importers',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'BILL-25K',
        totalAmount: 25000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 25000.0),
        ],
      ));

      // Full payment ₹25,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 25000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 25000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 25000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      final outstanding = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: supplier.id,
        statusFilter: 'ALL',
      );
      expect(outstanding.first.outstandingAmount, 0.0);
      expect(outstanding.first.status, 'FULLY_PAID');
    });

    test('7. Advance payment without bill allocation records party debit successfully', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Advance Supplier Co',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Advance payment ₹10,000 with NO allocations
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        referenceNo: 'ADV-PAY-01',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 10000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.status, 'POSTED');

      // Party balance is in Debit (we gave advance)
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(stmt.closingBalance, 10000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    test('8. Pure Customer cannot be selected for supplier payment', () async {
      final now = DateTime.now();
      final pureCustomer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Retail Customer Only',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: pureCustomer.id,
        totalAmount: 500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: pureCustomer.ledgerAccountId!, debit: 500.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 500.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('cannot be used in a PAYMENT transaction'),
        )),
      );
    });

    test('9. Payment with zero or negative amount is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Test Supplier Zero',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: -100.0, // Invalid!
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: -100.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: -100.0),
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));
    });

    test('10. Bill allocation links payment voucher to purchase bill record', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Grain Traders',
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

      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 12000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 12000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 12000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      final history = await voucherRepo.getBillSettlementHistory(voucherId: bill.id);
      expect(history.length, 1);
      expect(history.first.settlementVoucherId, payment.id);
      expect(history.first.allocatedAmount, 12000.0);
    });

    // =========================================================================
    // II. RECEIPT TESTS (11 - 20)
    // =========================================================================

    test('11. Customer receipt credits customer ledger and reduces customer receivable', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Shree Krishna Kirana',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Post initial sale of ₹20,000
      final saleVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-201',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 20000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Post Receipt of ₹8,000
      final receipt = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'UPI-REC-01',
        totalAmount: 8000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: saleVoucher.id, amount: 8000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 8000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 8000.0),
        ],
      ));

      expect(receipt.status, 'POSTED');

      // Customer receivable reduced to ₹12,000
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.closingBalance, 12000.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    test('12. Both-party entity is valid for customer receipts', () async {
      final now = DateTime.now();
      final dualParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Dual Enterprise (Both)',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: dualParty.id,
        paymentAccountId: cashAccountId,
        totalAmount: 3500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 3500.0, credit: 0.0),
          LedgerEntryInput(accountId: dualParty.ledgerAccountId!, debit: 0.0, credit: 3500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.status, 'POSTED');
    });

    test('13. Cash receipt debits Cash and credits Customer', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Spot Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 1200.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1200.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 1200.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.paymentMode, 'CASH');
      expect(v.paymentAccountId, cashAccountId);
    });

    test('14. Bank receipt debits Bank and credits Customer', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Digital Buyer Store',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'IMPS-4433',
        totalAmount: 6400.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 6400.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 6400.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.paymentMode, 'BANK');
      expect(v.totalAmount, 6400.0);
    });

    test('15. Partial receipt reduces invoice outstanding by exact collected amount', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Modern Provision Stores',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final invoice = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-40K',
        totalAmount: 40000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 40000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 40000.0),
        ],
      ));

      // Partial receipt ₹15,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 15000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: invoice.id, amount: 15000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      final bills = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(bills.first.outstandingAmount, 25000.0);
      expect(bills.first.status, 'PARTIALLY_PAID');
    });

    test('16. Full receipt completely settles sales invoice to zero outstanding', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Quick Pay Retail',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final invoice = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-15K',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Full receipt ₹15,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 15000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: invoice.id, amount: 15000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      final bills = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
        statusFilter: 'ALL',
      );
      expect(bills.first.outstandingAmount, 0.0);
      expect(bills.first.status, 'FULLY_PAID');
    });

    test('17. Advance receipt without invoice allocation records party credit successfully', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Advance Customer Co',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Advance receipt ₹15,000 with NO allocations
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        referenceNo: 'ADV-REC-01',
        totalAmount: 15000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.status, 'POSTED');

      // Party balance is in Credit (customer gave us advance)
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.closingBalance, 15000.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    test('18. Pure Supplier cannot be selected for customer receipt', () async {
      final now = DateTime.now();
      final pureSupplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Pure Vendor Only',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: pureSupplier.id,
        totalAmount: 500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 500.0, credit: 0.0),
          LedgerEntryInput(accountId: pureSupplier.ledgerAccountId!, debit: 0.0, credit: 500.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('cannot be used in a RECEIPT transaction'),
        )),
      );
    });

    test('19. Receipt with zero or negative amount is rejected', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Test Customer Zero',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 0.0, // Invalid!
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 0.0),
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));
    });

    test('20. Invoice allocation links receipt voucher to sales invoice record', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Wholesale Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final invoice = await voucherRepo.postVoucher(VoucherPostRequest(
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

      final receipt = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 18000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: invoice.id, amount: 18000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 18000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 18000.0),
        ],
      ));

      final history = await voucherRepo.getBillSettlementHistory(voucherId: invoice.id);
      expect(history.length, 1);
      expect(history.first.settlementVoucherId, receipt.id);
      expect(history.first.allocatedAmount, 18000.0);
    });

    // =========================================================================
    // III. ACCOUNTING & INTEGRITY TESTS (21 - 26)
    // =========================================================================

    test('21. Unbalanced payment or receipt entry (Debit != Credit) is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Supplier Unbalanced',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 800.0), // Unbalanced!
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));
    });

    test('22. Supplier ledger reflects debit transaction reducing payable in running balance', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Balance Test Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Purchase ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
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

      // Payment ₹2,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 2000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(stmt.entries.length, 2);
      expect(stmt.totalCredit, 5000.0);
      expect(stmt.totalDebit, 2000.0);
      expect(stmt.closingBalance, 3000.0);
    });

    test('23. Customer ledger reflects credit transaction reducing receivable in running balance', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Balance Test Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Sale ₹7,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 7000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 7000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 7000.0),
        ],
      ));

      // Receipt ₹3,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 3000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 3000.0),
        ],
      ));

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.entries.length, 2);
      expect(stmt.totalDebit, 7000.0);
      expect(stmt.totalCredit, 3000.0);
      expect(stmt.closingBalance, 4000.0);
    });

    test('24. Cash account ledger tracks outward credit and inward debit accurately', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Cash Move Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Cash Move Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Cash payment ₹1,000 (Cr Cash)
      final payVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));

      // Cash receipt ₹2,500 (Dr Cash)
      final recVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 2500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 2500.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 2500.0),
        ],
      ));

      expect(payVoucher.ledgerEntries?.any((e) => e.accountId == cashAccountId && e.credit == 1000.0), isTrue);
      expect(recVoucher.ledgerEntries?.any((e) => e.accountId == cashAccountId && e.debit == 2500.0), isTrue);
    });

    test('25. Bank account ledger tracks electronic disbursements and collections', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Bank Move Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      expect(payment.ledgerEntries?.firstWhere((e) => e.accountId == bankAccountId).credit, 5000.0);
    });

    test('26. Double-entry post produces exactly 2 balanced ledger entries without duplicates', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Journal Check Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final rec = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 3000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 3000.0),
        ],
      ));

      expect(rec.ledgerEntries?.length, 2);
      final drSum = rec.ledgerEntries!.fold<double>(0.0, (s, e) => s + e.debit);
      final crSum = rec.ledgerEntries!.fold<double>(0.0, (s, e) => s + e.credit);
      expect(drSum, 3000.0);
      expect(crSum, 3000.0);
    });

    // =========================================================================
    // IV. ALLOCATION & OVERPAYMENT BOUNDS TESTS (27 - 33)
    // =========================================================================

    test('27. Payment allocation against purchase bill correctly links and updates outstanding', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Alloc Supplier',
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

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 4000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      final bills = await voucherRepo.getPendingBillsForParty(companyA, supplier.id, 'PURCHASE');
      expect(bills.first.pendingAmount, 6000.0);
    });

    test('28. Receipt allocation against sales invoice correctly links and updates outstanding', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Alloc Customer',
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
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 5000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      final pending = await voucherRepo.getPendingBillsForParty(companyA, customer.id, 'SALE');
      expect(pending.first.pendingAmount, 10000.0);
    });

    test('29. Partial allocation records settled portion without removing pending bill', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Part Alloc Supplier',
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

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 3000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 3000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 3000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 3000.0),
        ],
      ));

      final pending = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pending.length, 1);
      expect(pending.first.pendingAmount, 5000.0);
    });

    test('30. Full allocation settles bill completely and removes it from pending list', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Full Alloc Supplier',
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
        totalAmount: 6000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 6000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 6000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 6000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 6000.0),
        ],
      ));

      final pending = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pending.isEmpty, isTrue, reason: 'Fully settled bills must not appear in UNPAID pending list');
    });

    test('31. Multiple bill settlement allocates across multiple pending invoices', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Multi Bill Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill 1: ₹10,000
      final b1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'BILL-1',
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Bill 2: ₹15,000
      final b2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        referenceNo: 'BILL-2',
        contactId: supplier.id,
        totalAmount: 15000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Single payment of ₹25,000 settling both bills
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 25000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: b1.id, amount: 10000.0),
          VoucherAllocationInput(againstVoucherId: b2.id, amount: 15000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 25000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      final pending = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pending.isEmpty, isTrue);
    });

    test('32. Allocation against bill belonging to a different party is strictly blocked', () async {
      final now = DateTime.now();
      final supplierA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Supplier A',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final supplierB = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Supplier B',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill belongs to Supplier A
      final billA = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplierA.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierA.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Attempt payment for Supplier B allocating against Bill A
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplierB.id,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: billA.id, amount: 5000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierB.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('belonging to a different party is disallowed'),
        )),
      );
    });

    test('33. Overpayment exceeding bill outstanding balance is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Overpay Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill is ₹10,000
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

      // Attempt to allocate ₹12,000 against a ₹10,000 bill
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 12000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 12000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 12000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 12000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Overpayment violation'),
        )),
      );
    });

    // =========================================================================
    // V. SECURITY & MULTI-TENANCY (34 - 36)
    // =========================================================================

    test('34. Business isolation blocks payment to supplier belonging to foreign company', () async {
      final now = DateTime.now();
      final foreignSupplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyB, // Company B
        name: 'Foreign Co Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA, // Posting in Company A
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: foreignSupplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: foreignSupplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('belongs to another company'),
        )),
      );
    });

    test('35. RLS ensures payments and receipts are isolated by company_id', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Co A Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final pA = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 2000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
      ));

      final listA = await voucherRepo.getVouchers();
      expect(listA.any((v) => v.id == pA.id && v.companyId == companyA), isTrue);
    });

    test('36. Role permissions reject supplier-only party in customer receipt', () async {
      final now = DateTime.now();
      final supp = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Role Test Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      expect(supp.isEligibleForTransaction('RECEIPT'), isFalse);
    });

    // =========================================================================
    // VI. FAILURE SCENARIOS & ATOMIC ROLLBACK (37 - 41)
    // =========================================================================

    test('37. Accounting entry failure rolls back voucher creation cleanly', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Rollback Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final vouchersBefore = (await voucherRepo.getVouchers()).length;

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 4000.0), // Unbalanced!
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));
      final vouchersAfter = (await voucherRepo.getVouchers()).length;
      expect(vouchersAfter, vouchersBefore, reason: 'Failed transaction must not leave orphaned voucher');
    });

    test('38. Allocation sum exceeding total payment amount aborts transaction', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Over-alloc Supplier',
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

      // Payment amount ₹5,000 but allocating ₹8,000!
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 8000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Over-allocation violation'),
        )),
      );
    });

    test('39. Duplicate payment voucher number aborts transaction atomically', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Dup Voucher Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req1 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherNo: 'PAY-DUP-01',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );
      await voucherRepo.postVoucher(req1);

      // Attempt duplicate voucher number
      final req2 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherNo: 'PAY-DUP-01',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(() => voucherRepo.postVoucher(req2), throwsA(isA<ValidationException>()));
    });

    test('40. Draft payment voucher does not reduce supplier payable until posted', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Draft Payment Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill ₹10,000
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

      // Draft payment of ₹4,000
      final draft = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        status: 'DRAFT',
        contactId: supplier.id,
        totalAmount: 4000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 4000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 4000.0),
        ],
      ));

      expect(draft.status, 'DRAFT');

      // Bill remains 10,000 pending (draft does not settle bill)
      final pending = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pending.first.pendingAmount, 10000.0);

      // Promote to POSTED
      await voucherRepo.postDraftVoucher(draft.id);
      final pendingAfter = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pendingAfter.first.pendingAmount, 6000.0);
    });

    test('41. Cancelling posted payment frees bill allocation and restores supplier payable', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Cancel Payment Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill ₹20,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 20000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Payment ₹5,000
      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final pendingAfterPay = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pendingAfterPay.first.pendingAmount, 15000.0);

      // Cancel Payment
      await voucherRepo.cancelVoucher(payment.id, 'Wrong supplier account paid');

      final cancelledV = await voucherRepo.getVoucherById(payment.id);
      expect(cancelledV.status, 'CANCELLED');

      // Allocation freed! Bill is back to 20,000 pending
      final pendingAfterCancel = await voucherRepo.getPendingBillsForParty(companyA, supplier.id);
      expect(pendingAfterCancel.first.pendingAmount, 20000.0);
    });
  });
}

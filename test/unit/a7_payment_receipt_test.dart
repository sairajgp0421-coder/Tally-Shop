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
  const finYearId = '00000000-0000-0000-0000-000000000010';
  const cashAccountId = '00000000-0000-0000-0000-000000000101'; // Cash in Hand
  const bankAccountId = '00000000-0000-0000-0000-000000000102'; // HDFC Bank Account
  const purchaseAccountId = '00000000-0000-0000-0000-000000000201'; // Purchase A/c
  const salesAccountId = '00000000-0000-0000-0000-000000000202'; // Sales A/c

  setUp(() {
    masterRepo = SupabaseMasterRepository();
    inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
    voucherRepo = SupabaseVoucherRepository(
      masterRepository: masterRepo,
      inventoryRepository: inventoryRepo,
    );
  });

  group('A7 — Payment Voucher Accounting & Role Behavior', () {
    // -------------------------------------------------------------------------
    // TEST 1: Cash Payment to Supplier (Dr Supplier, Cr Cash)
    // -------------------------------------------------------------------------
    test('TEST 1: Cash Payment records Dr Supplier Payable and Cr Cash Account with equal double-entry', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Evergreen Spices Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final supplierLedgerId = supplier.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        referenceNo: 'CASH-PAY-01',
        narration: 'Cash paid to supplier for balance settlement',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: supplierLedgerId,
            debit: 5000.0,
            credit: 0.0,
            narration: 'Dr Supplier Payable',
          ),
          const LedgerEntryInput(
            accountId: cashAccountId,
            debit: 0.0,
            credit: 5000.0,
            narration: 'Cr Cash in Hand',
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.id, isNotEmpty);
      expect(voucher.voucherType, 'PAYMENT');
      expect(voucher.voucherNo.startsWith('PAY-'), isTrue);
      expect(voucher.status, 'POSTED');
      expect(voucher.paymentMode, 'CASH');
      expect(voucher.paymentAccountId, cashAccountId);
      expect(voucher.totalAmount, 5000.0);
      expect(voucher.isBalanced, isTrue);
      expect(voucher.totalDebit, 5000.0);
      expect(voucher.totalCredit, 5000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 2: Bank Payment to Supplier (Dr Supplier, Cr Bank)
    // -------------------------------------------------------------------------
    test('TEST 2: Bank Payment records Dr Supplier Payable and Cr Bank Account', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Krishna Dairy & Agro Supplies',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final supplierLedgerId = supplier.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'NEFT-883921',
        narration: 'NEFT settlement to supplier',
        totalAmount: 18500.0,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: supplierLedgerId,
            debit: 18500.0,
            credit: 0.0,
          ),
          const LedgerEntryInput(
            accountId: bankAccountId,
            debit: 0.0,
            credit: 18500.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.voucherType, 'PAYMENT');
      expect(voucher.paymentMode, 'BANK');
      expect(voucher.totalAmount, 18500.0);
      expect(voucher.isBalanced, isTrue);
    });

    // -------------------------------------------------------------------------
    // TEST 3: Both-Party Payment
    // -------------------------------------------------------------------------
    test('TEST 3: Payment to a BOTH-role party is allowed and posts cleanly', () async {
      final now = DateTime(2026, 9, 7);
      final bothParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Apex Wholesale & Retailers',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      final ledgerId = bothParty.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: bothParty.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'RTGS-99001',
        totalAmount: 12000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: ledgerId, debit: 12000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 12000.0),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);
      expect(voucher.status, 'POSTED');
      expect(voucher.totalAmount, 12000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 4: Role rejection: Payment to a CUSTOMER-only party rejected
    // -------------------------------------------------------------------------
    test('TEST 4: Reject Payment to a CUSTOMER-only party with ValidationException', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Pure Retail Customer Store',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 2000.0, credit: 0.0),
          const LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(postReq),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('A7 — Receipt Voucher Accounting & Role Behavior', () {
    // -------------------------------------------------------------------------
    // TEST 5: Cash Receipt from Customer (Dr Cash, Cr Customer)
    // -------------------------------------------------------------------------
    test('TEST 5: Cash Receipt records Dr Cash Account and Cr Customer Receivable with equal double-entry', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Anand Grocers & Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final customerLedgerId = customer.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        referenceNo: 'REC-CASH-101',
        narration: 'Cash received from customer counter settlement',
        totalAmount: 7500.0,
        ledgerEntries: [
          const LedgerEntryInput(
            accountId: cashAccountId,
            debit: 7500.0,
            credit: 0.0,
            narration: 'Dr Cash in Hand',
          ),
          LedgerEntryInput(
            accountId: customerLedgerId,
            debit: 0.0,
            credit: 7500.0,
            narration: 'Cr Customer Receivable',
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.voucherType, 'RECEIPT');
      expect(voucher.voucherNo.startsWith('REC-'), isTrue);
      expect(voucher.status, 'POSTED');
      expect(voucher.paymentMode, 'CASH');
      expect(voucher.paymentAccountId, cashAccountId);
      expect(voucher.totalAmount, 7500.0);
      expect(voucher.isBalanced, isTrue);
    });

    // -------------------------------------------------------------------------
    // TEST 6: Bank Receipt from Customer (Dr Bank, Cr Customer)
    // -------------------------------------------------------------------------
    test('TEST 6: Bank Receipt records Dr Bank Account and Cr Customer Receivable', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Balaji Supermarket Chain',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final customerLedgerId = customer.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'UPI-REF-554433',
        narration: 'UPI bank transfer received',
        totalAmount: 14200.0,
        ledgerEntries: [
          const LedgerEntryInput(
            accountId: bankAccountId,
            debit: 14200.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: customerLedgerId,
            debit: 0.0,
            credit: 14200.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.voucherType, 'RECEIPT');
      expect(voucher.paymentMode, 'BANK');
      expect(voucher.totalAmount, 14200.0);
      expect(voucher.isBalanced, isTrue);
    });

    // -------------------------------------------------------------------------
    // TEST 7: Both-Party Receipt
    // -------------------------------------------------------------------------
    test('TEST 7: Receipt from a BOTH-role party is allowed and posts cleanly', () async {
      final now = DateTime(2026, 9, 7);
      final bothParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Metro Mega Traders',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      final ledgerId = bothParty.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: bothParty.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        referenceNo: 'NEFT-BOTH-01',
        totalAmount: 9000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 9000.0, credit: 0.0),
          LedgerEntryInput(accountId: ledgerId, debit: 0.0, credit: 9000.0),
        ],
      );

      final voucher = await voucherRepo.postVoucher(postReq);
      expect(voucher.status, 'POSTED');
      expect(voucher.totalAmount, 9000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 8: Role rejection: Receipt from a SUPPLIER-only party rejected
    // -------------------------------------------------------------------------
    test('TEST 8: Reject Receipt from a SUPPLIER-only party with ValidationException', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Pure Supplier Entity',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 3000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 3000.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(postReq),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('A7 — Bill-Wise Allocation & Pending Balance Foundations', () {
    // -------------------------------------------------------------------------
    // TEST 9: Payment against Purchase Bill reduces pending balance
    // -------------------------------------------------------------------------
    test('TEST 9: Partial payment against a purchase bill correctly reduces pending balance', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Rathi Mills Ltd',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Post a Purchase Bill of ₹20,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'BILL-RM-101',
        totalAmount: 20000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Verify pending bill shows ₹20,000 pending
      var pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.length, 1);
      expect(pending.first.voucherId, bill.id);
      expect(pending.first.pendingAmount, 20000.0);

      // 2. Post a Partial Payment of ₹6,000 allocated to this bill
      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        paymentMode: 'BANK',
        totalAmount: 6000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 6000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 6000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 6000.0),
        ],
      ));

      expect(payment.allocations?.length, 1);
      expect(payment.allocations!.first.amount, 6000.0);

      // 3. Verify pending balance is now ₹14,000
      pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.length, 1);
      expect(pending.first.allocatedAmount, 6000.0);
      expect(pending.first.pendingAmount, 14000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 10: Full Payment settles Purchase Bill completely
    // -------------------------------------------------------------------------
    test('TEST 10: Full payment settles purchase bill so it no longer appears in pending list', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Shree Cement Agency',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Purchase Bill = ₹15,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'BILL-SCA-01',
        totalAmount: 15000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Pay full ₹15,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 15000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 15000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 15000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Bill should be completely settled (no longer pending)
      final pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.isEmpty, isTrue);
    });

    // -------------------------------------------------------------------------
    // TEST 11: Receipt against Sales Invoice reduces pending balance
    // -------------------------------------------------------------------------
    test('TEST 11: Receipt against a sales invoice reduces customer receivable pending balance', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Vikas Retail Depot',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Post Sales Invoice of ₹25,000
      final invoice = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-VRD-99',
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 25000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      var pending = await voucherRepo.getPendingBillsForParty(companyId, customer.id, 'SALE');
      expect(pending.length, 1);
      expect(pending.first.pendingAmount, 25000.0);

      // 2. Post Receipt of ₹10,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: customer.id,
        paymentAccountId: bankAccountId,
        totalAmount: 10000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: invoice.id, amount: 10000.0),
        ],
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      pending = await voucherRepo.getPendingBillsForParty(companyId, customer.id, 'SALE');
      expect(pending.length, 1);
      expect(pending.first.allocatedAmount, 10000.0);
      expect(pending.first.pendingAmount, 15000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 12: Multiple Bill Allocation in a single payment
    // -------------------------------------------------------------------------
    test('TEST 12: Payment allocated across multiple bills settles both accurately', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Multi-Bill Wholesale Vendor',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill 1: ₹10,000
      final b1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'BILL-01',
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Bill 2: ₹15,000
      final b2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'BILL-02',
        totalAmount: 15000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 15000.0),
        ],
      ));

      // Single Payment of ₹25,000 allocated across Bill 1 (₹10,000) and Bill 2 (₹15,000)
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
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

      final pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.isEmpty, isTrue);
    });

    // -------------------------------------------------------------------------
    // TEST 13: Overpayment Protection
    // -------------------------------------------------------------------------
    test('TEST 13: Attempting to allocate more than bill pending balance throws ValidationException', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Strict Vendor Entity',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Bill of ₹10,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 10000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Already paid ₹8,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 8000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 8000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 8000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 8000.0),
        ],
      ));

      // New payment attempting to allocate ₹5,000 (when only ₹2,000 is pending) -> MUST BE REJECTED!
      expect(
        () async => await voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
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
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 14: Over-Allocation Protection (Sum of allocations > payment amount)
    // -------------------------------------------------------------------------
    test('TEST 14: Over-allocation where sum of allocations exceeds voucher amount is rejected', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Vendor X',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 50000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 50000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 50000.0),
        ],
      ));

      // Voucher total is ₹10,000, but attempting to allocate ₹15,000
      expect(
        () async => await voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          contactId: supplier.id,
          paymentAccountId: bankAccountId,
          totalAmount: 10000.0,
          allocations: [
            VoucherAllocationInput(againstVoucherId: bill.id, amount: 15000.0),
          ],
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 10000.0, credit: 0.0),
            const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 10000.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 15: Cancellation of Payment Restores Purchase Bill Pending Amount
    // -------------------------------------------------------------------------
    test('TEST 15: Cancelling a payment restores the outstanding balance on the purchase bill', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Raw Materials Corp',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Bill = ₹30,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 30000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 30000.0),
        ],
      ));

      // 2. Payment of ₹30,000 settles the bill
      final payment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        totalAmount: 30000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 30000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 30000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));

      var pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.isEmpty, isTrue); // Fully settled

      // 3. Cancel the Payment voucher (e.g. cheque bounced / reversed)
      await voucherRepo.cancelVoucher(payment.id, 'Cheque bounced by bank');

      // 4. Pending bills must now show the purchase bill restored with ₹30,000 pending!
      pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.length, 1);
      expect(pending.first.voucherId, bill.id);
      expect(pending.first.pendingAmount, 30000.0);
    });

    // -------------------------------------------------------------------------
    // TEST 16: Draft Payment Isolation
    // -------------------------------------------------------------------------
    test('TEST 16: Draft payment does not mutate pending balance until posted', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Draft Testing Vendor',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      // Purchase bill = ₹5,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 5000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
      ));

      // Create a DRAFT payment
      final draftPayment = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: supplier.id,
        paymentAccountId: bankAccountId,
        status: 'DRAFT',
        totalAmount: 5000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 5000.0),
        ],
        ledgerEntries: const [],
      ));

      expect(draftPayment.status, 'DRAFT');

      // Pending bill must still show full ₹5,000 pending because draft does not mutate accounts
      var pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.first.pendingAmount, 5000.0);

      // Post the draft voucher
      await voucherRepo.postDraftVoucher(
        draftPayment.id,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5000.0),
        ],
      );

      // Now pending balance must be 0
      pending = await voucherRepo.getPendingBillsForParty(companyId, supplier.id, 'PURCHASE');
      expect(pending.isEmpty, isTrue);
    });
  });
}

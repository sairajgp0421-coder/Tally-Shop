import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/constants/voucher_types.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  group('Double-Entry Integrity & Voucher Validation Tests', () {
    const companyId = '00000000-0000-0000-0000-000000000001';
    const fyId = '00000000-0000-0000-0000-000000000010';

    test('Balanced voucher with equal Debit and Credit passes validation', () {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 9, 5),
        totalAmount: 5000.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'cash-acc', debit: 5000.00, credit: 0.0),
          LedgerEntryInput(accountId: 'debtor-acc', debit: 0.0, credit: 5000.00),
        ],
      );

      expect(request.isBalanced, isTrue);
      expect(request.difference, lessThan(0.01));
      expect(() => request.validate(), returnsNormally);
    });

    test('Unbalanced voucher strictly throws ArgumentError', () {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'EXPENSE',
        voucherDate: DateTime(2026, 9, 5),
        totalAmount: 1200.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'rent-acc', debit: 1200.00, credit: 0.0),
          LedgerEntryInput(accountId: 'cash-acc', debit: 0.0, credit: 1000.00), // ₹200 imbalance!
        ],
      );

      expect(request.isBalanced, isFalse);
      expect(request.difference, closeTo(200.00, 0.01));
      expect(() => request.validate(), throwsA(isA<ArgumentError>()));
    });

    test('Voucher with fewer than 2 ledger entries is rejected', () {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'JOURNAL',
        voucherDate: DateTime(2026, 9, 5),
        totalAmount: 500.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'acc-1', debit: 500.00, credit: 0.0),
        ],
      );

      expect(() => request.validate(), throwsA(isA<ArgumentError>()));
    });

    test('Voucher with zero total amount is rejected', () {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'CONTRA',
        voucherDate: DateTime(2026, 9, 5),
        totalAmount: 0.0,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'acc-1', debit: 0.0, credit: 0.0),
          LedgerEntryInput(accountId: 'acc-2', debit: 0.0, credit: 0.0),
        ],
      );

      expect(() => request.validate(), throwsA(isA<ArgumentError>()));
    });
  });

  group('Central Accounting Repository Posting Engine Tests', () {
    late SupabaseVoucherRepository repository;
    const companyId = '00000000-0000-0000-0000-000000000001';
    const fyId = '00000000-0000-0000-0000-000000000010';

    setUp(() {
      repository = SupabaseVoucherRepository();
    });

    test('Initial sample vouchers load with balanced double entries', () async {
      final vouchers = await repository.getVouchers();
      expect(vouchers, isNotEmpty);

      for (final voucher in vouchers) {
        expect(voucher.isBalanced, isTrue);
        expect((voucher.totalDebit - voucher.totalCredit).abs(), lessThan(0.01));
      }
    });

    test('Sequential numbering generates sequential codes per type', () async {
      final nextSale = await repository.getNextVoucherNumber(VoucherType.sale);
      expect(nextSale, matches(r'^SAL-\d{6}$'));

      final nextPur = await repository.getNextVoucherNumber(VoucherType.purchase);
      expect(nextPur, matches(r'^PUR-\d{6}$'));

      final nextRec = await repository.getNextVoucherNumber(VoucherType.receipt);
      expect(nextRec, matches(r'^REC-\d{6}$'));

      final nextExp = await repository.getNextVoucherNumber(VoucherType.expense);
      expect(nextExp, matches(r'^EXP-\d{6}$'));
    });

    test('Posting Sales voucher creates balanced ledger entries and stock reduction', () async {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: 'cust-101',
        referenceNo: 'INV-2001',
        narration: 'Test Cash Sale with GST',
        totalAmount: 1180.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'cash-acc', debit: 1180.00, credit: 0.0),
          LedgerEntryInput(accountId: 'sales-acc', debit: 0.0, credit: 1000.00),
          LedgerEntryInput(accountId: 'cgst-acc', debit: 0.0, credit: 90.00),
          LedgerEntryInput(accountId: 'sgst-acc', debit: 0.0, credit: 90.00),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-101',
            quantity: 2.0,
            unitRate: 500.00,
            discountAmount: 0.0,
            taxAmount: 180.00,
            totalAmount: 1180.00,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-101',
            movementType: 'SALE',
            quantity: -2.0, // Stock out
            unitRate: 500.00,
            totalValue: 1000.00,
          ),
        ],
      );

      final posted = await repository.postVoucher(request);

      expect(posted.id, isNotEmpty);
      expect(posted.voucherNo, startsWith('SAL-'));
      expect(posted.status, equals('POSTED'));
      expect(posted.totalAmount, equals(1180.00));
      expect(posted.isBalanced, isTrue);
      expect(posted.ledgerEntries?.length, equals(4));

      // Check stock movement is negative (outflow)
      expect(posted.inventoryMovements?.length, equals(1));
      expect(posted.inventoryMovements!.first.quantity, equals(-2.0));
      expect(posted.inventoryMovements!.first.movementType, equals('SALE'));
    });

    test('Posting Purchase voucher creates positive inventory movement (Stock IN)', () async {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 9, 5),
        contactId: 'supp-101',
        referenceNo: 'BILL-4001',
        narration: 'Test Purchase Stock In',
        totalAmount: 5900.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'purchase-acc', debit: 5000.00, credit: 0.0),
          LedgerEntryInput(accountId: 'input-cgst', debit: 450.00, credit: 0.0),
          LedgerEntryInput(accountId: 'input-sgst', debit: 450.00, credit: 0.0),
          LedgerEntryInput(accountId: 'supplier-acc', debit: 0.0, credit: 5900.00),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-102',
            quantity: 10.0,
            unitRate: 500.00,
            discountAmount: 0.0,
            taxAmount: 900.00,
            totalAmount: 5900.00,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-102',
            movementType: 'PURCHASE',
            quantity: 10.0, // Stock in
            unitRate: 500.00,
            totalValue: 5000.00,
          ),
        ],
      );

      final posted = await repository.postVoucher(request);

      expect(posted.status, equals('POSTED'));
      expect(posted.isBalanced, isTrue);
      expect(posted.inventoryMovements?.first.quantity, equals(10.0));
      expect(posted.inventoryMovements?.first.movementType, equals('PURCHASE'));
    });

    test('Posting Contra voucher records internal transfer without inventory movements', () async {
      final request = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'CONTRA',
        voucherDate: DateTime(2026, 9, 5),
        narration: 'Cash deposited into HDFC Bank',
        totalAmount: 15000.00,
        ledgerEntries: const [
          LedgerEntryInput(accountId: 'bank-acc', debit: 15000.00, credit: 0.0),
          LedgerEntryInput(accountId: 'cash-acc', debit: 0.0, credit: 15000.00),
        ],
      );

      final posted = await repository.postVoucher(request);

      expect(posted.voucherNo, startsWith('CTR-'));
      expect(posted.isBalanced, isTrue);
      expect(posted.inventoryMovements, isEmpty);
    });

    test('Cancelling voucher marks status as CANCELLED with audit reason', () async {
      final vouchers = await repository.getVouchers();
      final targetVoucher = vouchers.first;

      await repository.cancelVoucher(targetVoucher.id, 'Entered duplicate bill by mistake');

      final updated = await repository.getVoucherById(targetVoucher.id);
      expect(updated.status, equals('CANCELLED'));
      expect(updated.narration, contains('CANCELLED: Entered duplicate bill by mistake'));
    });
  });
}

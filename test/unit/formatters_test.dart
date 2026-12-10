import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/constants/voucher_constants.dart';
import 'package:tally_shop/core/utils/currency_utils.dart';
import 'package:tally_shop/core/utils/date_utils.dart';
import 'package:tally_shop/core/utils/validators.dart';

void main() {
  group('CurrencyUtils Tests', () {
    test('formatCurrency(1500) formats INR amounts with ₹ symbol', () {
      final formatted = formatCurrency(1500.0);
      expect(formatted, contains('₹'));
      expect(formatted, contains('1,500.00'));
    });

    test('formats lakhs correctly in Indian number format', () {
      final formatted = CurrencyUtils.format(125000.0);
      expect(formatted, contains('1,25,000.00'));
    });

    test('parses formatted strings back to double', () {
      final parsed = CurrencyUtils.parse('₹ 1,25,000.50');
      expect(parsed, 125000.50);
    });
  });

  group('AppDateUtils Tests', () {
    test('formats dates into standard dd-MM-yyyy', () {
      final date = DateTime(2026, 9, 5);
      expect(AppDateUtils.format(date), '05-09-2026');
    });

    test('calculates correct Indian fiscal year (Apr-Mar)', () {
      // September 2026 -> FY 2026-27
      expect(AppDateUtils.getFinancialYear(DateTime(2026, 9, 5)), 'FY 2026-27');

      // March 2027 -> still FY 2026-27
      expect(AppDateUtils.getFinancialYear(DateTime(2027, 3, 31)), 'FY 2026-27');

      // April 2027 -> FY 2027-28
      expect(AppDateUtils.getFinancialYear(DateTime(2027, 4, 1)), 'FY 2027-28');
    });
  });

  group('Validators Tests', () {
    test('validates 15-digit Indian GSTIN format correctly', () {
      expect(Validators.gstin('27AAAAA0000A1Z5'), isNull); // Valid Maharashtra GSTIN
      expect(Validators.gstin('INVALID_GSTIN'), isNotNull); // Invalid
    });

    test('validates positive numeric amounts', () {
      expect(Validators.positiveAmount('100.50'), isNull);
      expect(Validators.positiveAmount('-50'), isNotNull);
      expect(Validators.positiveAmount('abc'), isNotNull);
      expect(Validators.positiveAmount('0'), isNotNull);
    });

    test('validates 10-digit mobile numbers', () {
      expect(Validators.phone('9876543210'), isNull);
      expect(Validators.phone('12345'), isNotNull);
    });
  });

  group('Voucher Architecture Tests', () {
    test('voucher prefixes conform to double-entry standards', () {
      expect(VoucherConstants.getPrefix(VoucherKind.sale), 'SAL');
      expect(VoucherConstants.getPrefix(VoucherKind.purchase), 'PUR');
      expect(VoucherConstants.getPrefix(VoucherKind.receipt), 'REC');
      expect(VoucherConstants.getPrefix(VoucherKind.payment), 'PAY');
      expect(VoucherConstants.getPrefix(VoucherKind.expense), 'EXP');
      expect(VoucherConstants.getPrefix(VoucherKind.contra), 'CTR');
      expect(VoucherConstants.getPrefix(VoucherKind.journal), 'JRN');
      expect(VoucherConstants.getPrefix(VoucherKind.creditNote), 'CRN');
      expect(VoucherConstants.getPrefix(VoucherKind.debitNote), 'DBN');
      expect(VoucherConstants.getPrefix(VoucherKind.stockAdjustment), 'STK');
    });

    test('voucher keyboard shortcuts conform to standard accounting mappings', () {
      expect(VoucherConstants.getShortcut(VoucherKind.contra), 'F4');
      expect(VoucherConstants.getShortcut(VoucherKind.payment), 'F5');
      expect(VoucherConstants.getShortcut(VoucherKind.receipt), 'F6');
      expect(VoucherConstants.getShortcut(VoucherKind.journal), 'F7');
      expect(VoucherConstants.getShortcut(VoucherKind.sale), 'F8');
      expect(VoucherConstants.getShortcut(VoucherKind.purchase), 'F9');
      expect(VoucherConstants.getShortcut(VoucherKind.expense), 'F10');
    });
  });
}

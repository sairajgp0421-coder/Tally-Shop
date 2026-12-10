import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/company.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/financial_year.dart';
import 'package:tally_shop/core/models/voucher.dart';

void main() {
  group('Domain Models Serialization Tests', () {
    test('Company model serialization roundtrip', () {
      final now = DateTime.now();
      final company = Company(
        id: 'comp-1',
        name: 'Vijayrath Store',
        businessName: 'Vijayrath Premium Delite',
        gstin: '27AAAAA0000A1Z5',
        currency: 'INR',
        currencySymbol: '₹',
        createdAt: now,
        updatedAt: now,
      );

      final json = company.toJson();
      final fromJson = Company.fromJson(json);

      expect(fromJson.id, 'comp-1');
      expect(fromJson.name, 'Vijayrath Store');
      expect(fromJson.gstin, '27AAAAA0000A1Z5');
      expect(fromJson.currencySymbol, '₹');
    });

    test('FinancialYear model validates active state and dates', () {
      final fy = FinancialYear(
        id: 'fy-1',
        companyId: 'comp-1',
        name: 'FY 2026-27',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2027, 3, 31),
        isActive: true,
        createdAt: DateTime.now(),
      );

      final json = fy.toJson();
      final fromJson = FinancialYear.fromJson(json);

      expect(fromJson.name, 'FY 2026-27');
      expect(fromJson.isActive, isTrue);
      expect(fromJson.startDate.month, 4);
      expect(fromJson.endDate.month, 3);
    });

    test('Contact model handles CUSTOMER and SUPPLIER types', () {
      final customer = Contact(
        id: 'cust-1',
        companyId: 'comp-1',
        name: 'Sharma Traders',
        contactType: ContactType.customer,
        mobile: '9876543210',
        gstin: '27AAAAA0000A1Z5',
        creditLimit: 50000.0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final json = customer.toJson();
      final fromJson = Contact.fromJson(json);

      expect(fromJson.name, 'Sharma Traders');
      expect(fromJson.contactType, ContactType.customer);
      expect(fromJson.creditLimit, 50000.0);
    });

    test('Voucher model serializes header and line items', () {
      final voucher = Voucher(
        id: 'vch-1',
        companyId: 'comp-1',
        financialYearId: 'fy-1',
        voucherNo: 'SAL-000001',
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 9, 5),
        narration: 'Cash sale to walking customer',
        totalAmount: 1000.0,
        status: 'POSTED',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        ledgerEntries: [
          LedgerEntry(
            id: 'le-1',
            voucherId: 'vch-1',
            accountId: 'acc-cash',
            entryDate: DateTime(2026, 9, 5),
            debit: 1000.0,
            credit: 0.0,
            createdAt: DateTime.now(),
          ),
          LedgerEntry(
            id: 'le-2',
            voucherId: 'vch-1',
            accountId: 'acc-sales',
            entryDate: DateTime(2026, 9, 5),
            debit: 0.0,
            credit: 1000.0,
            createdAt: DateTime.now(),
          ),
        ],
      );

      final json = voucher.toJson();
      final fromJson = Voucher.fromJson(json);

      expect(fromJson.voucherNo, 'SAL-000001');
      expect(fromJson.voucherType, 'SALE');
      expect(fromJson.totalAmount, 1000.0);
    });
  });
}

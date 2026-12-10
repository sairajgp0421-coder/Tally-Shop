import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tally_shop/core/models/financial_year.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/settings/data/company_repository.dart';
import 'package:tally_shop/features/settings/providers/business_context_provider.dart';

void main() {
  group('A2 — Business Identity & Profile Tests', () {
    late ICompanyRepository companyRepo;

    setUp(() {
      companyRepo = SupabaseCompanyRepository();
    });

    test('Loads authoritative default company profile', () async {
      final company = await companyRepo.getCompanyProfile();

      expect(company.id, equals('00000000-0000-0000-0000-000000000001'));
      expect(company.name, equals('Sainath Namkeen & Bakery'));
      expect(company.displayName, contains('Sainath'));
      expect(company.resolvedLegalName, equals('Sainath Namkeen & Bakery Private Limited'));
      expect(company.currency, equals('INR'));
      expect(company.currencySymbol, equals('₹'));
      expect(company.status, equals('ACTIVE'));
    });

    test('Updates company profile with legal name, PAN, and full address', () async {
      final initial = await companyRepo.getCompanyProfile();

      final updated = initial.copyWith(
        legalName: 'Vijayrath Premium Delite Private Limited',
        tradeName: 'Vijayrath Namkeen & Sweets',
        gstin: '23AABCU9603R1ZM',
        pan: 'AABCU9603R',
        city: 'Indore',
        state: 'Madhya Pradesh',
        pincode: '452010',
        phone: '+91 98930 11223',
        email: 'billing@vijayrath.com',
      );

      final result = await companyRepo.updateCompanyProfile(updated);

      expect(result.legalName, equals('Vijayrath Premium Delite Private Limited'));
      expect(result.tradeName, equals('Vijayrath Namkeen & Sweets'));
      expect(result.displayName, equals('Vijayrath Namkeen & Sweets'));
      expect(result.resolvedLegalName, equals('Vijayrath Premium Delite Private Limited'));
      expect(result.pan, equals('AABCU9603R'));
      expect(result.city, equals('Indore'));
      expect(result.pincode, equals('452010'));

      // Verify retrieval returns the newly updated profile
      final retrieved = await companyRepo.getCompanyProfile();
      expect(retrieved.pan, equals('AABCU9603R'));
      expect(retrieved.displayName, equals('Vijayrath Namkeen & Sweets'));
    });
  });

  group('A2 — Financial Year Lifecycle & Single-Active Invariant Tests', () {
    late ICompanyRepository companyRepo;

    setUp(() {
      companyRepo = SupabaseCompanyRepository();
    });

    test('Retrieves active financial year (FY 2026-27)', () async {
      final activeFy = await companyRepo.getActiveFinancialYear();

      expect(activeFy.id, equals('00000000-0000-0000-0000-000000000010'));
      expect(activeFy.name, equals('FY 2026-27'));
      expect(activeFy.isActive, isTrue);
      expect(activeFy.cycleString, contains('01-Apr-2026 to 31-Mar-2027'));
    });

    test('Validates transaction date within financial year boundaries', () async {
      final activeFy = await companyRepo.getActiveFinancialYear();

      expect(activeFy.containsDate(DateTime(2026, 4, 1)), isTrue);
      expect(activeFy.containsDate(DateTime(2026, 10, 15)), isTrue);
      expect(activeFy.containsDate(DateTime(2027, 3, 31)), isTrue);

      // Outside FY 2026-27
      expect(activeFy.containsDate(DateTime(2026, 3, 31)), isFalse);
      expect(activeFy.containsDate(DateTime(2027, 4, 1)), isFalse);
    });

    test('Enforces period lock date protection', () async {
      final fyList = await companyRepo.getFinancialYears();
      final fy25 = fyList.firstWhere((f) => f.name == 'FY 2025-26');

      expect(fy25.isLocked, isTrue);
      expect(fy25.lockDate, equals(DateTime(2026, 3, 31)));
      expect(fy25.isDateLocked(DateTime(2026, 1, 15)), isTrue);
      expect(fy25.isDateLocked(DateTime(2026, 3, 31)), isTrue);
      expect(fy25.isDateLocked(DateTime(2026, 4, 1)), isFalse);
    });

    test('Creates new financial year and preserves single active invariant', () async {
      final newFy = FinancialYear(
        id: 'fy-2027-28-test',
        companyId: '00000000-0000-0000-0000-000000000001',
        name: 'FY 2027-28',
        startDate: DateTime(2027, 4, 1),
        endDate: DateTime(2028, 3, 31),
        isActive: true, // Mark active
        createdAt: DateTime.now(),
      );

      final created = await companyRepo.createFinancialYear(newFy);
      expect(created.name, equals('FY 2027-28'));
      expect(created.isActive, isTrue);

      // Verify that previously active FY 2026-27 was automatically deactivated
      final allYears = await companyRepo.getFinancialYears();
      final previousFy = allYears.firstWhere((f) => f.name == 'FY 2026-27');
      expect(previousFy.isActive, isFalse);

      final activeYears = allYears.where((f) => f.isActive).toList();
      expect(activeYears.length, equals(1));
      expect(activeYears.first.name, equals('FY 2027-28'));
    });

    test('Atomically switches active financial year back', () async {
      const companyId = '00000000-0000-0000-0000-000000000001';
      const targetFyId = '00000000-0000-0000-0000-000000000010'; // FY 2026-27

      await companyRepo.setActiveFinancialYear(companyId, targetFyId);

      final currentActive = await companyRepo.getActiveFinancialYear();
      expect(currentActive.id, equals(targetFyId));
      expect(currentActive.name, equals('FY 2026-27'));

      final allYears = await companyRepo.getFinancialYears();
      final activeCount = allYears.where((f) => f.isActive).length;
      expect(activeCount, equals(1));
    });
  });

  group('A2 — Business Context Riverpod State Integration Tests', () {
    late ICompanyRepository companyRepo;

    setUp(() {
      companyRepo = SupabaseCompanyRepository();
    });

    test('Riverpod container loads active company and financial year dynamically', () async {
      final container = ProviderContainer(
        overrides: [
          companyRepositoryProvider.overrideWithValue(companyRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(activeCompanyProvider.notifier).loadCompany();
      final company = container.read(activeCompanyProvider).value!;
      expect(company.id, equals('00000000-0000-0000-0000-000000000001'));
      expect(company.name, equals('Sainath Namkeen & Bakery'));

      await container.read(activeFinancialYearProvider.notifier).loadActiveYear();
      final fy = container.read(activeFinancialYearProvider).value!;
      expect(fy.id, equals('00000000-0000-0000-0000-000000000010'));
      expect(fy.name, equals('FY 2026-27'));

      final fyList = await container.read(financialYearsListProvider.future);
      expect(fyList.length, greaterThanOrEqualTo(2));
      expect(fyList.any((f) => f.isActive), isTrue);
    });

    test('Dynamic company and financial year bindings in VoucherPostRequest', () async {
      final container = ProviderContainer(
        overrides: [
          companyRepositoryProvider.overrideWithValue(companyRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(activeCompanyProvider.notifier).loadCompany();
      await container.read(activeFinancialYearProvider.notifier).loadActiveYear();

      final company = container.read(activeCompanyProvider).value!;
      final fy = container.read(activeFinancialYearProvider).value!;

      // Construct a transaction request dynamically without hardcoded IDs
      final postRequest = VoucherPostRequest(
        companyId: company.id,
        financialYearId: fy.id,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 10),
        totalAmount: 1000.00,
        ledgerEntries: [
          LedgerEntryInput(accountId: 'acc-cash', debit: 1000.00, credit: 0.0),
          LedgerEntryInput(accountId: 'acc-sales', debit: 0.0, credit: 1000.00),
        ],
      );

      expect(postRequest.companyId, equals(company.id));
      expect(postRequest.financialYearId, equals(fy.id));
      expect(postRequest.totalAmount, equals(1000.00));
      expect(() => postRequest.validate(), returnsNormally);
    });
  });
}

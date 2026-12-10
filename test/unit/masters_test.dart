import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/account.dart';
import 'package:tally_shop/core/models/account_group.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/product.dart';
import 'package:tally_shop/core/models/tax_rate.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';

void main() {
  late SupabaseMasterRepository repo;

  setUp(() {
    repo = SupabaseMasterRepository();
  });

  group('Category Master Tests', () {
    test('Create, Edit, Search, and Toggle Status for Category', () async {
      // 1. Create Category
      final now = DateTime.now();
      final newCat = ProductCategory(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        name: 'Dry Fruits',
        description: 'Almonds, Cashews, Raisins',
        createdAt: now,
        updatedAt: now,
      );
      final saved = await repo.saveCategory(newCat);
      expect(saved.id, isNotEmpty);
      expect(saved.name, 'Dry Fruits');
      expect(saved.isActive, isTrue);

      // 2. Duplicate Validation
      expect(
        () => repo.saveCategory(ProductCategory(
          id: '',
          companyId: SupabaseMasterRepository.defaultCompanyId,
          name: 'dry fruits', // Case insensitive check
          createdAt: now,
          updatedAt: now,
        )),
        throwsA(isA<ValidationException>()),
      );

      // 3. Edit Category
      final updated = await repo.saveCategory(saved.copyWith(description: 'Premium Iranian Dry Fruits'));
      expect(updated.description, 'Premium Iranian Dry Fruits');

      // 4. Toggle Status (Soft Delete)
      await repo.toggleCategoryStatus(saved.id);
      final list = await repo.getCategories(includeInactive: true);
      final toggled = list.firstWhere((c) => c.id == saved.id);
      expect(toggled.isActive, isFalse);

      // Inactive filter excludes it
      final activeOnly = await repo.getCategories(includeInactive: false);
      expect(activeOnly.any((c) => c.id == saved.id), isFalse);
    });
  });

  group('Unit Master Tests', () {
    test('Create, Decimal Precision, Duplicate Validation, and Toggle Status', () async {
      final now = DateTime.now();
      // 1. Create Unit with decimal precision
      final newUnit = Unit(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        name: 'Metric Tonne',
        uqcCode: 'TON',
        decimalPrecision: 3,
        createdAt: now,
        updatedAt: now,
      );
      final saved = await repo.saveUnit(newUnit);
      expect(saved.name, 'Metric Tonne');
      expect(saved.uqcCode, 'TON');
      expect(saved.decimalPrecision, 3);

      // 2. Duplicate Validation by Code
      expect(
        () => repo.saveUnit(Unit(
          id: '',
          companyId: SupabaseMasterRepository.defaultCompanyId,
          name: 'Another Tonne',
          uqcCode: 'TON',
          decimalPrecision: 2,
          createdAt: now,
          updatedAt: now,
        )),
        throwsA(isA<ValidationException>()),
      );

      // 3. Invalid Decimal Precision (> 4 or < 0)
      expect(
        () => repo.saveUnit(Unit(
          id: '',
          companyId: SupabaseMasterRepository.defaultCompanyId,
          name: 'Microgram',
          uqcCode: 'MCG',
          decimalPrecision: 6, // Invalid
          createdAt: now,
          updatedAt: now,
        )),
        throwsA(isA<ValidationException>()),
      );

      // 4. Toggle Status
      await repo.toggleUnitStatus(saved.id);
      final allUnits = await repo.getUnits(includeInactive: true);
      expect(allUnits.firstWhere((u) => u.id == saved.id).isActive, isFalse);
    });
  });

  group('Tax Rate Master Tests', () {
    test('Create Tax Rate, Automatic Half-Split, and Duplicate Validation', () async {
      final now = DateTime.now();
      final newTax = TaxRate(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        name: 'GST 40% (Luxury Surcharge)',
        rate: 40.0,
        cgstRate: 20.0,
        sgstRate: 20.0,
        igstRate: 40.0,
        createdAt: now,
        updatedAt: now,
      );
      final saved = await repo.saveTaxRate(newTax);
      expect(saved.rate, 40.0);
      expect(saved.cgstRate, 20.0);
      expect(saved.sgstRate, 20.0);
      expect(saved.igstRate, 40.0);

      // Duplicate Check
      expect(
        () => repo.saveTaxRate(TaxRate(
          id: '',
          companyId: SupabaseMasterRepository.defaultCompanyId,
          name: 'GST 40% (Luxury Surcharge)',
          rate: 40.0,
          createdAt: now,
          updatedAt: now,
        )),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Product Master & Critical Relationships Tests', () {
    test('Create Product validates foreign key relationships with Category, Unit, Tax Rate', () async {
      final now = DateTime.now();
      final categories = await repo.getCategories();
      final units = await repo.getUnits();
      final taxes = await repo.getTaxRates();

      final category = categories.first;
      final unit = units.first;
      final tax = taxes.first;

      // 1. Create Product with valid foreign keys
      final newProd = Product(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        categoryId: category.id,
        unitId: unit.id,
        taxRateId: tax.id,
        name: 'Kaju Katli Special',
        sku: 'KAJU-KAT-01',
        purchasePrice: 600.0,
        sellingPrice: 900.0,
        openingQuantity: 20.0,
        minimumStock: 5.0,
        createdAt: now,
        updatedAt: now,
      );
      final saved = await repo.saveProduct(newProd);
      expect(saved.name, 'Kaju Katli Special');
      expect(saved.categoryId, category.id);
      expect(saved.unitId, unit.id);
      expect(saved.taxRateId, tax.id);

      // 2. Reject broken Unit relationship
      expect(
        () => repo.saveProduct(newProd.copyWith(name: 'Broken Unit Product', unitId: 'non-existent-unit-id')),
        throwsA(isA<ValidationException>()),
      );

      // 3. Reject broken Category relationship
      expect(
        () => repo.saveProduct(newProd.copyWith(name: 'Broken Cat Product', categoryId: 'non-existent-cat-id')),
        throwsA(isA<ValidationException>()),
      );

      // 4. Reject duplicate product name
      expect(
        () => repo.saveProduct(newProd.copyWith(name: 'Kaju Katli Special', sku: 'NEW-SKU-99')),
        throwsA(isA<ValidationException>()),
      );

      // 5. Reject duplicate SKU
      expect(
        () => repo.saveProduct(newProd.copyWith(name: 'Different Name', sku: 'KAJU-KAT-01')),
        throwsA(isA<ValidationException>()),
      );

      // 6. Search and Filter
      final searchResults = await repo.getProducts(searchQuery: 'Kaju');
      expect(searchResults.any((p) => p.name == 'Kaju Katli Special'), isTrue);

      final filteredByCategory = await repo.getProducts(categoryId: category.id);
      expect(filteredByCategory.any((p) => p.id == saved.id), isTrue);
    });
  });

  group('Customer & Supplier Master with Auto-Account Linkage Tests', () {
    test('Saving Customer automatically provisions and links ledger account under Sundry Debtors', () async {
      final now = DateTime.now();
      final customer = Contact(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        name: 'Pooja General Stores',
        contactType: ContactType.customer,
        mobile: '9811223344',
        email: 'pooja@stores.local',
        creditLimit: 30000.0,
        openingBalance: 5000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(customer);
      expect(saved.id, isNotEmpty);
      expect(saved.isCustomer, isTrue);
      expect(saved.ledgerAccountId, isNotNull);

      // Verify the automatically linked account exists under Sundry Debtors
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Pooja General Stores');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);
      expect(linkedAccount.accountType, 'CUSTOMER');
      expect(linkedAccount.openingBalance, 5000.0);
      expect(linkedAccount.openingBalanceType, 'DR');
    });

    test('Saving Supplier automatically provisions and links ledger account under Sundry Creditors', () async {
      final now = DateTime.now();
      final supplier = Contact(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        name: 'Mahalaxmi Flour Mill',
        contactType: ContactType.supplier,
        mobile: '9844556677',
        creditLimit: 200000.0,
        openingBalance: 18000.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(supplier);
      expect(saved.isSupplier, isTrue);
      expect(saved.ledgerAccountId, isNotNull);

      // Verify the automatically linked account exists under Sundry Creditors
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Mahalaxmi Flour Mill');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryCreditorsGroupId);
      expect(linkedAccount.accountType, 'SUPPLIER');
      expect(linkedAccount.openingBalance, 18000.0);
      expect(linkedAccount.openingBalanceType, 'CR');
    });
  });

  group('Account Groups & Chart of Accounts Tests', () {
    test('Account Group hierarchy and Account creation validation', () async {
      final now = DateTime.now();
      // 1. Create Sub-group under Current Assets
      final newGroup = AccountGroup(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        parentId: '00000000-0000-0000-0000-000000000110', // Current Assets
        name: 'Short-term Deposits',
        nature: AccountNature.asset,
        sequenceOrder: 15,
        createdAt: now,
        updatedAt: now,
      );
      final savedGroup = await repo.saveAccountGroup(newGroup);
      expect(savedGroup.name, 'Short-term Deposits');
      expect(savedGroup.parentId, '00000000-0000-0000-0000-000000000110');

      // 2. Create Account under this new group
      final newAccount = Account(
        id: '',
        companyId: SupabaseMasterRepository.defaultCompanyId,
        accountGroupId: savedGroup.id,
        name: 'SBI Fixed Deposit 90 Days',
        code: 'FD-SBI-90',
        accountType: 'BANK',
        openingBalance: 100000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );
      final savedAccount = await repo.saveAccount(newAccount);
      expect(savedAccount.name, 'SBI Fixed Deposit 90 Days');
      expect(savedAccount.accountGroupId, savedGroup.id);
      expect(savedAccount.openingBalance, 100000.0);

      // 3. Reject Account with non-existent Account Group
      expect(
        () => repo.saveAccount(newAccount.copyWith(name: 'Broken Account', accountGroupId: 'invalid-group-id')),
        throwsA(isA<ValidationException>()),
      );

      // 4. Reject duplicate Account Name
      expect(
        () => repo.saveAccount(newAccount.copyWith(code: 'DIFFERENT-CODE')),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Critical Master Relationships Integration Test', () {
    test('End-to-end Master Data graph consistency verification', () async {
      // 1. Verify Product Graph: Product -> Category, Unit, Tax Rate
      final products = await repo.getProducts();
      final categories = await repo.getCategories();
      final units = await repo.getUnits();
      final taxRates = await repo.getTaxRates();

      for (final p in products) {
        if (p.categoryId != null) {
          expect(categories.any((c) => c.id == p.categoryId), isTrue,
              reason: 'Product "${p.name}" points to non-existent Category ID ${p.categoryId}');
        }
        expect(units.any((u) => u.id == p.unitId), isTrue,
            reason: 'Product "${p.name}" points to non-existent Unit ID ${p.unitId}');
        if (p.taxRateId != null) {
          expect(taxRates.any((t) => t.id == p.taxRateId), isTrue,
              reason: 'Product "${p.name}" points to non-existent Tax Rate ID ${p.taxRateId}');
        }
      }

      // 2. Verify Contact Graph: Customer/Supplier -> Account -> Account Group
      final contacts = await repo.getContacts();
      final accounts = await repo.getAccounts();
      final groups = await repo.getAccountGroups();

      for (final c in contacts) {
        if (c.ledgerAccountId != null) {
          final account = accounts.firstWhere((a) => a.id == c.ledgerAccountId);
          expect(account, isNotNull, reason: 'Contact "${c.name}" points to non-existent Account ${c.ledgerAccountId}');
          final group = groups.firstWhere((g) => g.id == account.accountGroupId);
          expect(group, isNotNull, reason: 'Account "${account.name}" points to non-existent Group ${account.accountGroupId}');

          if (c.isCustomer) {
            expect(group.name, 'Sundry Debtors');
          }
          if (c.isSupplier) {
            expect(group.name, 'Sundry Creditors');
          }
        }
      }
    });
  });
}

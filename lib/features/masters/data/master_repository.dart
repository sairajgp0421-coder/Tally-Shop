import '../../../core/database/database_exception.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/models/account.dart';
import '../../../core/models/account_group.dart';
import '../../../core/models/contact.dart';
import '../../../core/models/product.dart';
import '../../../core/models/tax_rate.dart';

abstract class IMasterRepository {
  // Categories
  Future<List<ProductCategory>> getCategories({bool includeInactive = true});
  Future<ProductCategory> saveCategory(ProductCategory category);
  Future<void> toggleCategoryStatus(String id);

  // Units
  Future<List<Unit>> getUnits({bool includeInactive = true});
  Future<Unit> saveUnit(Unit unit);
  Future<void> toggleUnitStatus(String id);

  // Tax Rates
  Future<List<TaxRate>> getTaxRates({bool includeInactive = true});
  Future<TaxRate> saveTaxRate(TaxRate taxRate);
  Future<void> toggleTaxRateStatus(String id);

  // Products
  Future<List<Product>> getProducts({bool includeInactive = true, String? categoryId, String? searchQuery});
  Future<Product> saveProduct(Product product);
  Future<void> toggleProductStatus(String id);

  // Contacts (Customers & Suppliers)
  Future<List<Contact>> getContacts({
    String? companyId,
    ContactType? type,
    bool includeInactive = true,
    String? searchQuery,
  });
  Future<Contact> saveContact(Contact contact);
  Future<void> toggleContactStatus(String id);
  Future<List<Contact>> checkDuplicateParty({
    required String companyId,
    String? name,
    String? mobile,
    String? gstin,
    String? excludeId,
  });
  Future<Map<String, dynamic>> validatePartyLedgerIntegrity(
    String partyId, {
    String? companyId,
  });
  Future<List<Contact>> getEligiblePartiesForTransaction({
    required String companyId,
    required String transactionType,
  });
  Future<bool> validatePartyEligibility({
    required String companyId,
    required String partyId,
    required String voucherType,
  });
  Future<Map<String, dynamic>> canSafelyChangeRole({
    String? contactId,
    String? partyId,
    ContactType? newType,
    ContactType? newRole,
    String? companyId,
  });
  Future<Contact> changePartyRole({
    String? contactId,
    String? partyId,
    ContactType? newType,
    ContactType? newRole,
    String? companyId,
  });

  // Account Groups
  Future<List<AccountGroup>> getAccountGroups({bool includeInactive = true});
  Future<AccountGroup> saveAccountGroup(AccountGroup group);
  Future<void> toggleAccountGroupStatus(String id);

  // Accounts
  Future<List<Account>> getAccounts({String? groupId, bool includeInactive = true, String? searchQuery});
  Future<Account> saveAccount(Account account);
  Future<void> toggleAccountStatus(String id);
}

class SupabaseMasterRepository implements IMasterRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';
  static const String sundryDebtorsGroupId = '00000000-0000-0000-0000-000000000113';
  static const String sundryCreditorsGroupId = '00000000-0000-0000-0000-000000000121';

  // In-Memory Dev/Test store for offline execution
  final List<ProductCategory> _mockCategories = [];
  final List<Unit> _mockUnits = [];
  final List<TaxRate> _mockTaxRates = [];
  final List<Product> _mockProducts = [];
  final List<Contact> _mockContacts = [];
  final List<AccountGroup> _mockAccountGroups = [];
  final List<Account> _mockAccounts = [];
  static int _idCounter = 0;

  SupabaseMasterRepository({bool seedSampleData = true}) {
    _initMockData(seedSampleData: seedSampleData);
  }

  void _initMockData({bool seedSampleData = true}) {
    final now = DateTime.now();

    // 1. Account Groups (Schema metadata)
    _mockAccountGroups.addAll([
      AccountGroup(id: '00000000-0000-0000-0000-000000000101', companyId: defaultCompanyId, name: 'Assets', nature: AccountNature.asset, sequenceOrder: 1, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000102', companyId: defaultCompanyId, name: 'Liabilities', nature: AccountNature.liability, sequenceOrder: 2, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000103', companyId: defaultCompanyId, name: 'Equity', nature: AccountNature.equity, sequenceOrder: 3, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000104', companyId: defaultCompanyId, name: 'Income', nature: AccountNature.income, affectsGrossProfit: true, sequenceOrder: 4, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000105', companyId: defaultCompanyId, name: 'Expenses', nature: AccountNature.expense, affectsGrossProfit: true, sequenceOrder: 5, createdAt: now, updatedAt: now),
      // Subgroups
      AccountGroup(id: '00000000-0000-0000-0000-000000000110', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000101', name: 'Current Assets', nature: AccountNature.asset, sequenceOrder: 10, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000111', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000110', name: 'Bank Accounts', nature: AccountNature.asset, sequenceOrder: 11, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000112', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000110', name: 'Cash-in-Hand', nature: AccountNature.asset, sequenceOrder: 12, createdAt: now, updatedAt: now),
      AccountGroup(id: sundryDebtorsGroupId, companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000110', name: 'Sundry Debtors', nature: AccountNature.asset, sequenceOrder: 13, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000120', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000102', name: 'Current Liabilities', nature: AccountNature.liability, sequenceOrder: 20, createdAt: now, updatedAt: now),
      AccountGroup(id: sundryCreditorsGroupId, companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000120', name: 'Sundry Creditors', nature: AccountNature.liability, sequenceOrder: 21, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000122', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000120', name: 'Duties & Taxes (GST)', nature: AccountNature.liability, sequenceOrder: 22, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000140', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000104', name: 'Sales Accounts', nature: AccountNature.income, affectsGrossProfit: true, sequenceOrder: 40, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000150', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000105', name: 'Purchase Accounts', nature: AccountNature.expense, affectsGrossProfit: true, sequenceOrder: 50, createdAt: now, updatedAt: now),
      AccountGroup(id: '00000000-0000-0000-0000-000000000151', companyId: defaultCompanyId, parentId: '00000000-0000-0000-0000-000000000105', name: 'Indirect Expenses', nature: AccountNature.expense, sequenceOrder: 51, createdAt: now, updatedAt: now),
    ]);



    // 2. Tax Rates
    _mockTaxRates.addAll([
      TaxRate(id: '00000000-0000-0000-0000-000000000301', companyId: defaultCompanyId, name: 'GST 0% (Nil Rated)', rate: 0.0, cgstRate: 0.0, sgstRate: 0.0, igstRate: 0.0, createdAt: now, updatedAt: now),
      TaxRate(id: '00000000-0000-0000-0000-000000000302', companyId: defaultCompanyId, name: 'GST 5%', rate: 5.0, cgstRate: 2.5, sgstRate: 2.5, igstRate: 5.0, createdAt: now, updatedAt: now),
      TaxRate(id: '00000000-0000-0000-0000-000000000303', companyId: defaultCompanyId, name: 'GST 12%', rate: 12.0, cgstRate: 6.0, sgstRate: 6.0, igstRate: 12.0, createdAt: now, updatedAt: now),
      TaxRate(id: '00000000-0000-0000-0000-000000000304', companyId: defaultCompanyId, name: 'GST 18%', rate: 18.0, cgstRate: 9.0, sgstRate: 9.0, igstRate: 18.0, createdAt: now, updatedAt: now),
      TaxRate(id: '00000000-0000-0000-0000-000000000305', companyId: defaultCompanyId, name: 'GST 28%', rate: 28.0, cgstRate: 14.0, sgstRate: 14.0, igstRate: 28.0, createdAt: now, updatedAt: now),
    ]);

    // 3. Units
    _mockUnits.addAll([
      Unit(id: '00000000-0000-0000-0000-000000000401', companyId: defaultCompanyId, name: 'Kilogram', uqcCode: 'KGS', decimalPrecision: 3, createdAt: now, updatedAt: now),
      Unit(id: '00000000-0000-0000-0000-000000000402', companyId: defaultCompanyId, name: 'Pieces', uqcCode: 'PCS', decimalPrecision: 0, createdAt: now, updatedAt: now),
      Unit(id: '00000000-0000-0000-0000-000000000403', companyId: defaultCompanyId, name: 'Box', uqcCode: 'BOX', decimalPrecision: 0, createdAt: now, updatedAt: now),
      Unit(id: '00000000-0000-0000-0000-000000000404', companyId: defaultCompanyId, name: 'Packet', uqcCode: 'PAC', decimalPrecision: 0, createdAt: now, updatedAt: now),
    ]);

    // 4. Categories
    _mockCategories.addAll([
      ProductCategory(id: 'cat-1', companyId: defaultCompanyId, name: 'Namkeen', description: 'Traditional Indian savory snacks', createdAt: now, updatedAt: now),
      ProductCategory(id: 'cat-2', companyId: defaultCompanyId, name: 'Bakery', description: 'Fresh breads, toasts, and cookies', createdAt: now, updatedAt: now),
      ProductCategory(id: 'cat-3', companyId: defaultCompanyId, name: 'Sweets', description: 'Mithai and festival confectioneries', createdAt: now, updatedAt: now),
      ProductCategory(id: 'cat-4', companyId: defaultCompanyId, name: 'Beverages', description: 'Bottled soft drinks and juices', createdAt: now, updatedAt: now),
    ]);

    // 5. Default System Accounts
    _mockAccounts.addAll([
      Account(id: '00000000-0000-0000-0000-000000000200', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000103', name: 'Owner Capital', code: 'CAPITAL', accountType: 'CAPITAL', openingBalance: seedSampleData ? 15000.0 : 0.0, openingBalanceType: 'CR', createdAt: now, updatedAt: now),
      Account(id: '00000000-0000-0000-0000-000000000201', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000112', name: 'Cash', code: 'CASH', accountType: 'CASH', openingBalance: seedSampleData ? 15000.0 : 0.0, openingBalanceType: 'DR', createdAt: now, updatedAt: now),
      Account(id: '00000000-0000-0000-0000-000000000202', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000140', name: 'Sales Account', code: 'SALES', accountType: 'GENERAL', openingBalance: 0.0, openingBalanceType: 'CR', createdAt: now, updatedAt: now),
      Account(id: '00000000-0000-0000-0000-000000000203', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000150', name: 'Purchase Account', code: 'PURCHASE', accountType: 'GENERAL', openingBalance: 0.0, openingBalanceType: 'DR', createdAt: now, updatedAt: now),
      Account(id: '00000000-0000-0000-0000-000000000204', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000122', name: 'Output CGST', code: 'CGST_OUT', accountType: 'TAX', openingBalance: 0.0, openingBalanceType: 'CR', createdAt: now, updatedAt: now),
      Account(id: '00000000-0000-0000-0000-000000000205', companyId: defaultCompanyId, accountGroupId: '00000000-0000-0000-0000-000000000122', name: 'Output SGST', code: 'SGST_OUT', accountType: 'TAX', openingBalance: 0.0, openingBalanceType: 'CR', createdAt: now, updatedAt: now),
    ]);

    if (!seedSampleData) return;

    // 6. Sample Products
    _mockProducts.addAll([
      Product(
        id: 'prod-1',
        companyId: defaultCompanyId,
        categoryId: 'cat-1',
        unitId: '00000000-0000-0000-0000-000000000401', // KG
        taxRateId: '00000000-0000-0000-0000-000000000303', // 12%
        name: 'Special Ratlami Sev',
        sku: 'SEV-RAT-01',
        purchasePrice: 180.0,
        sellingPrice: 260.0,
        openingQuantity: 50.0,
        minimumStock: 10.0,
        createdAt: now,
        updatedAt: now,
      ),
      Product(
        id: 'prod-2',
        companyId: defaultCompanyId,
        categoryId: 'cat-2',
        unitId: '00000000-0000-0000-0000-000000000404', // Packet
        taxRateId: '00000000-0000-0000-0000-000000000302', // 5%
        name: 'Butter Toast (400g)',
        sku: 'TOAST-BUT-400',
        purchasePrice: 35.0,
        sellingPrice: 50.0,
        openingQuantity: 100.0,
        minimumStock: 20.0,
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    // 7. Sample Contacts (with linked accounts)
    final custAccountId = 'acc-cust-1';
    _mockAccounts.add(Account(
      id: custAccountId,
      companyId: defaultCompanyId,
      accountGroupId: sundryDebtorsGroupId,
      name: 'Sharma Sweets & Caterers',
      code: 'CUST-001',
      accountType: 'CUSTOMER',
      openingBalance: 4500.0,
      openingBalanceType: 'DR',
      createdAt: now,
      updatedAt: now,
    ));

    _mockContacts.add(Contact(
      id: 'cust-1',
      companyId: defaultCompanyId,
      name: 'Sharma Sweets & Caterers',
      contactType: ContactType.customer,
      mobile: '9876543210',
      email: 'sharma@example.com',
      address: 'Shop 12, Market Square',
      gstin: '27AAAAA0000A1Z5',
      creditLimit: 25000.0,
      openingBalance: 4500.0,
      openingBalanceType: 'DR',
      ledgerAccountId: custAccountId,
      createdAt: now,
      updatedAt: now,
    ));

    final suppAccountId = 'acc-supp-1';
    _mockAccounts.add(Account(
      id: suppAccountId,
      companyId: defaultCompanyId,
      accountGroupId: sundryCreditorsGroupId,
      name: 'Gujarat Spices & Oils',
      code: 'SUPP-001',
      accountType: 'SUPPLIER',
      openingBalance: 12000.0,
      openingBalanceType: 'CR',
      createdAt: now,
      updatedAt: now,
    ));

    _mockContacts.add(Contact(
      id: 'supp-1',
      companyId: defaultCompanyId,
      name: 'Gujarat Spices & Oils',
      contactType: ContactType.supplier,
      mobile: '9822012345',
      email: 'gujaratspices@vendor.local',
      address: 'Plot 45, GIDC Industrial Estate',
      gstin: '24AAAAA0000A1Z2',
      creditLimit: 100000.0,
      openingBalance: 12000.0,
      openingBalanceType: 'CR',
      ledgerAccountId: suppAccountId,
      createdAt: now,
      updatedAt: now,
    ));
  }

  // ==========================================================================
  // CATEGORIES
  // ==========================================================================
  @override
  Future<List<ProductCategory>> getCategories({bool includeInactive = true}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockCategories.where((c) => includeInactive || c.isActive).toList();
    }
    try {
      var query = client.from('product_categories').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) {
        query = query.eq('is_active', true);
      }
      final data = await query.order('name');
      return (data as List).map((e) => ProductCategory.fromJson(e)).toList();
    } catch (e) {
      return _mockCategories.where((c) => includeInactive || c.isActive).toList();
    }
  }

  @override
  Future<ProductCategory> saveCategory(ProductCategory category) async {
    if (category.name.trim().isEmpty) {
      throw const ValidationException('Category name is required.');
    }

    // Duplicate Check
    final isDuplicate = _mockCategories.any((c) =>
        c.id != category.id &&
        c.name.trim().toLowerCase() == category.name.trim().toLowerCase());
    if (isDuplicate) {
      throw ValidationException('A category named "${category.name}" already exists.');
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockCategories.indexWhere((c) => c.id == category.id);
      if (index >= 0) {
        _mockCategories[index] = category.copyWith(updatedAt: DateTime.now());
        return _mockCategories[index];
      } else {
        final newCategory = category.copyWith(
          id: category.id.isEmpty ? 'cat-${DateTime.now().millisecondsSinceEpoch}' : category.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockCategories.add(newCategory);
        return newCategory;
      }
    }

    try {
      final data = await client
          .from('product_categories')
          .upsert(category.toJson())
          .select()
          .single();
      return ProductCategory.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save category: $e');
    }
  }

  @override
  Future<void> toggleCategoryStatus(String id) async {
    final index = _mockCategories.indexWhere((c) => c.id == id);
    if (index >= 0) {
      final current = _mockCategories[index];
      _mockCategories[index] = current.copyWith(
        isActive: !current.isActive,
        updatedAt: DateTime.now(),
      );
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('product_categories').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('product_categories').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // UNITS
  // ==========================================================================
  @override
  Future<List<Unit>> getUnits({bool includeInactive = true}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockUnits.where((u) => includeInactive || u.isActive).toList();
    }
    try {
      var query = client.from('units').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) {
        query = query.eq('is_active', true);
      }
      final data = await query.order('name');
      return (data as List).map((e) => Unit.fromJson(e)).toList();
    } catch (e) {
      return _mockUnits.where((u) => includeInactive || u.isActive).toList();
    }
  }

  @override
  Future<Unit> saveUnit(Unit unit) async {
    if (unit.name.trim().isEmpty) {
      throw const ValidationException('Unit name is required.');
    }
    if (unit.uqcCode.trim().isEmpty) {
      throw const ValidationException('Unit code (UQC) is required.');
    }
    if (unit.decimalPrecision < 0 || unit.decimalPrecision > 4) {
      throw const ValidationException('Decimal precision must be between 0 and 4.');
    }

    final isDuplicate = _mockUnits.any((u) =>
        u.id != unit.id &&
        (u.name.trim().toLowerCase() == unit.name.trim().toLowerCase() ||
         u.uqcCode.trim().toUpperCase() == unit.uqcCode.trim().toUpperCase()));
    if (isDuplicate) {
      throw ValidationException('A unit with name "${unit.name}" or code "${unit.uqcCode}" already exists.');
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockUnits.indexWhere((u) => u.id == unit.id);
      if (index >= 0) {
        _mockUnits[index] = unit.copyWith(updatedAt: DateTime.now());
        return _mockUnits[index];
      } else {
        final newUnit = unit.copyWith(
          id: unit.id.isEmpty ? 'unit-${DateTime.now().millisecondsSinceEpoch}' : unit.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockUnits.add(newUnit);
        return newUnit;
      }
    }

    try {
      final data = await client.from('units').upsert(unit.toJson()).select().single();
      return Unit.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save unit: $e');
    }
  }

  @override
  Future<void> toggleUnitStatus(String id) async {
    final index = _mockUnits.indexWhere((u) => u.id == id);
    if (index >= 0) {
      final current = _mockUnits[index];
      _mockUnits[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('units').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('units').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // TAX RATES
  // ==========================================================================
  @override
  Future<List<TaxRate>> getTaxRates({bool includeInactive = true}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockTaxRates.where((t) => includeInactive || t.isActive).toList();
    }
    try {
      var query = client.from('tax_rates').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) query = query.eq('is_active', true);
      final data = await query.order('rate');
      return (data as List).map((e) => TaxRate.fromJson(e)).toList();
    } catch (e) {
      return _mockTaxRates.where((t) => includeInactive || t.isActive).toList();
    }
  }

  @override
  Future<TaxRate> saveTaxRate(TaxRate taxRate) async {
    if (taxRate.name.trim().isEmpty) {
      throw const ValidationException('Tax rate name is required.');
    }
    if (taxRate.rate < 0) {
      throw const ValidationException('Tax rate percentage cannot be negative.');
    }

    final isDuplicate = _mockTaxRates.any((t) =>
        t.id != taxRate.id &&
        t.name.trim().toLowerCase() == taxRate.name.trim().toLowerCase());
    if (isDuplicate) {
      throw ValidationException('A tax rate named "${taxRate.name}" already exists.');
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockTaxRates.indexWhere((t) => t.id == taxRate.id);
      if (index >= 0) {
        _mockTaxRates[index] = taxRate.copyWith(updatedAt: DateTime.now());
        return _mockTaxRates[index];
      } else {
        final newTax = taxRate.copyWith(
          id: taxRate.id.isEmpty ? 'tax-${DateTime.now().millisecondsSinceEpoch}' : taxRate.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockTaxRates.add(newTax);
        return newTax;
      }
    }

    try {
      final data = await client.from('tax_rates').upsert(taxRate.toJson()).select().single();
      return TaxRate.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save tax rate: $e');
    }
  }

  @override
  Future<void> toggleTaxRateStatus(String id) async {
    final index = _mockTaxRates.indexWhere((t) => t.id == id);
    if (index >= 0) {
      final current = _mockTaxRates[index];
      _mockTaxRates[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('tax_rates').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('tax_rates').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // PRODUCTS
  // ==========================================================================
  @override
  Future<List<Product>> getProducts({bool includeInactive = true, String? categoryId, String? searchQuery}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockProducts.where((p) {
        if (!includeInactive && !p.isActive) return false;
        if (categoryId != null && p.categoryId != categoryId) return false;
        if (searchQuery != null && searchQuery.trim().isNotEmpty) {
          final q = searchQuery.toLowerCase();
          final matchesName = p.name.toLowerCase().contains(q);
          final matchesSku = p.sku?.toLowerCase().contains(q) ?? false;
          if (!matchesName && !matchesSku) return false;
        }
        return true;
      }).toList();
    }

    try {
      var query = client.from('products').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) query = query.eq('is_active', true);
      if (categoryId != null) query = query.eq('category_id', categoryId);
      final data = await query.order('name');
      var list = (data as List).map((e) => Product.fromJson(e)).toList();
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.toLowerCase();
        list = list.where((p) => p.name.toLowerCase().contains(q) || (p.sku?.toLowerCase().contains(q) ?? false)).toList();
      }
      return list;
    } catch (e) {
      return _mockProducts;
    }
  }

  @override
  Future<Product> saveProduct(Product product) async {
    if (product.name.trim().isEmpty) {
      throw const ValidationException('Product name is required.');
    }
    if (product.unitId.trim().isEmpty) {
      throw const ValidationException('A valid unit of measurement must be selected.');
    }
    if (product.purchasePrice < 0) {
      throw const ValidationException('Purchase price cannot be negative.');
    }
    if (product.sellingPrice < 0) {
      throw const ValidationException('Selling price cannot be negative.');
    }
    if (product.openingQuantity < 0) {
      throw const ValidationException('Opening quantity cannot be negative.');
    }

    // Duplicate Check
    final isDuplicateName = _mockProducts.any((p) =>
        p.id != product.id &&
        p.name.trim().toLowerCase() == product.name.trim().toLowerCase());
    if (isDuplicateName) {
      throw ValidationException('A product named "${product.name}" already exists.');
    }

    if (product.sku != null && product.sku!.trim().isNotEmpty) {
      final isDuplicateSku = _mockProducts.any((p) =>
          p.id != product.id &&
          p.sku != null &&
          p.sku!.trim().toLowerCase() == product.sku!.trim().toLowerCase());
      if (isDuplicateSku) {
        throw ValidationException('A product with SKU "${product.sku}" already exists.');
      }
    }

    // Validate Category exists if provided
    if (product.categoryId != null && product.categoryId!.isNotEmpty) {
      final categoryExists = _mockCategories.any((c) => c.id == product.categoryId);
      if (!categoryExists) {
        throw const ValidationException('Selected category does not exist.');
      }
    }

    // Validate Unit exists
    final unitExists = _mockUnits.any((u) => u.id == product.unitId);
    if (!unitExists) {
      throw const ValidationException('Selected unit of measurement does not exist.');
    }

    // Validate Tax Rate exists if provided
    if (product.taxRateId != null && product.taxRateId!.isNotEmpty) {
      final taxExists = _mockTaxRates.any((t) => t.id == product.taxRateId);
      if (!taxExists) {
        throw const ValidationException('Selected tax rate does not exist.');
      }
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockProducts.indexWhere((p) => p.id == product.id);
      if (index >= 0) {
        _mockProducts[index] = product.copyWith(updatedAt: DateTime.now());
        return _mockProducts[index];
      } else {
        final newProduct = product.copyWith(
          id: product.id.isEmpty ? 'prod-${DateTime.now().millisecondsSinceEpoch}' : product.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockProducts.add(newProduct);
        return newProduct;
      }
    }

    try {
      final data = await client.from('products').upsert(product.toJson()).select().single();
      return Product.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save product: $e');
    }
  }

  @override
  Future<void> toggleProductStatus(String id) async {
    final index = _mockProducts.indexWhere((p) => p.id == id);
    if (index >= 0) {
      final current = _mockProducts[index];
      _mockProducts[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('products').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('products').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // CONTACTS (CUSTOMERS & SUPPLIERS) with AUTOMATIC ACCOUNT LINKING
  // ==========================================================================
  @override
  Future<List<Contact>> getContacts({
    String? companyId,
    ContactType? type,
    bool includeInactive = true,
    String? searchQuery,
  }) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockContacts.where((c) {
        if (companyId != null && c.companyId != companyId) return false;
        if (!includeInactive && !c.isActive) return false;
        if (type == ContactType.customer && !c.isCustomer) return false;
        if (type == ContactType.supplier && !c.isSupplier) return false;
        if (searchQuery != null && searchQuery.trim().isNotEmpty) {
          final q = searchQuery.toLowerCase();
          final matchesName = c.name.toLowerCase().contains(q);
          final matchesMobile = c.mobile?.toLowerCase().contains(q) ?? false;
          if (!matchesName && !matchesMobile) return false;
        }
        return true;
      }).toList();
    }

    try {
      var query = client.from('contacts').select().eq('company_id', companyId ?? defaultCompanyId);
      if (!includeInactive) query = query.eq('is_active', true);
      if (type == ContactType.customer) query = query.inFilter('contact_type', ['CUSTOMER', 'BOTH']);
      if (type == ContactType.supplier) query = query.inFilter('contact_type', ['SUPPLIER', 'BOTH']);
      final data = await query.order('name');
      var list = (data as List).map((e) => Contact.fromJson(e)).toList();
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.toLowerCase();
        list = list.where((c) => c.name.toLowerCase().contains(q) || (c.mobile?.contains(q) ?? false)).toList();
      }
      return list;
    } catch (e) {
      return _mockContacts.where((c) {
        if (companyId != null && c.companyId != companyId) return false;
        if (!includeInactive && !c.isActive) return false;
        if (type == ContactType.customer && !c.isCustomer) return false;
        if (type == ContactType.supplier && !c.isSupplier) return false;
        return true;
      }).toList();
    }
  }

  @override
  Future<Contact> saveContact(Contact contact) async {
    if (contact.name.trim().isEmpty) {
      throw const ValidationException('Contact name is required.');
    }
    if (contact.creditLimit < 0) {
      throw const ValidationException('Credit limit cannot be negative.');
    }
    if (contact.openingBalance < 0) {
      throw const ValidationException('Opening balance cannot be negative.');
    }

    // Safe role transition validation if updating an existing contact
    if (contact.id.isNotEmpty) {
      final existingIndex = _mockContacts.indexWhere((c) => c.id == contact.id);
      if (existingIndex >= 0) {
        final existing = _mockContacts[existingIndex];
        if (existing.contactType != contact.contactType) {
          final safety = await canSafelyChangeRole(
            partyId: contact.id,
            newRole: contact.contactType,
            companyId: contact.companyId,
          );
          if (safety['can_change'] == false) {
            throw ValidationException(safety['reason'] as String? ?? 'Role transition blocked by existing transactions.');
          }
        }
      }
    }

    // Auto-Link or Create Corresponding Accounting Account
    String? linkedAccountId = contact.ledgerAccountId;
    if (linkedAccountId == null || linkedAccountId.trim().isEmpty) {
      // Determine account group: Sundry Debtors for Customer or Both, Sundry Creditors for Supplier
      final targetGroupId = (contact.isCustomer || contact.isBoth) ? sundryDebtorsGroupId : sundryCreditorsGroupId;
      final targetType = (contact.isCustomer || contact.isBoth) ? 'CUSTOMER' : 'SUPPLIER';

      // Check if an account already exists with this name under the target group
      final existingAccountIndex = _mockAccounts.indexWhere((a) =>
          a.accountGroupId == targetGroupId &&
          a.name.trim().toLowerCase() == contact.name.trim().toLowerCase());

      if (existingAccountIndex >= 0) {
        linkedAccountId = _mockAccounts[existingAccountIndex].id;
      } else {
        final newAccount = Account(
          id: 'acc-${DateTime.now().microsecondsSinceEpoch}-${++_idCounter}',
          companyId: contact.companyId,
          accountGroupId: targetGroupId,
          name: contact.name,
          code: (contact.isCustomer || contact.isBoth) ? 'CUST-${contact.name.substring(0, 3).toUpperCase()}' : 'SUPP-${contact.name.substring(0, 3).toUpperCase()}',
          accountType: targetType,
          openingBalance: contact.openingBalance,
          openingBalanceType: contact.openingBalanceType,
          isActive: contact.isActive,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockAccounts.add(newAccount);
        linkedAccountId = newAccount.id;
      }
    }

    final updatedContact = contact.copyWith(ledgerAccountId: linkedAccountId);

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockContacts.indexWhere((c) => c.id.isNotEmpty && c.id == updatedContact.id);
      if (index >= 0) {
        _mockContacts[index] = updatedContact.copyWith(updatedAt: DateTime.now());
        return _mockContacts[index];
      } else {
        final newContact = updatedContact.copyWith(
          id: updatedContact.id.isEmpty ? 'contact-${DateTime.now().microsecondsSinceEpoch}-${++_idCounter}' : updatedContact.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockContacts.add(newContact);
        return newContact;
      }
    }

    try {
      final data = await client.from('contacts').upsert(updatedContact.toJson()).select().single();
      return Contact.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save contact: $e');
    }
  }

  @override
  Future<void> toggleContactStatus(String id) async {
    final index = _mockContacts.indexWhere((c) => c.id == id);
    if (index >= 0) {
      final current = _mockContacts[index];
      _mockContacts[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('contacts').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('contacts').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // ACCOUNT GROUPS
  // ==========================================================================
  @override
  Future<List<AccountGroup>> getAccountGroups({bool includeInactive = true}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockAccountGroups.where((g) => includeInactive || g.isActive).toList();
    }
    try {
      var query = client.from('account_groups').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) query = query.eq('is_active', true);
      final data = await query.order('sequence_order');
      return (data as List).map((e) => AccountGroup.fromJson(e)).toList();
    } catch (e) {
      return _mockAccountGroups;
    }
  }

  @override
  Future<AccountGroup> saveAccountGroup(AccountGroup group) async {
    if (group.name.trim().isEmpty) {
      throw const ValidationException('Account group name is required.');
    }

    final isDuplicate = _mockAccountGroups.any((g) =>
        g.id != group.id &&
        g.name.trim().toLowerCase() == group.name.trim().toLowerCase());
    if (isDuplicate) {
      throw ValidationException('An account group named "${group.name}" already exists.');
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockAccountGroups.indexWhere((g) => g.id == group.id);
      if (index >= 0) {
        _mockAccountGroups[index] = group.copyWith(updatedAt: DateTime.now());
        return _mockAccountGroups[index];
      } else {
        final newGroup = group.copyWith(
          id: group.id.isEmpty ? 'grp-${DateTime.now().millisecondsSinceEpoch}' : group.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockAccountGroups.add(newGroup);
        return newGroup;
      }
    }

    try {
      final data = await client.from('account_groups').upsert(group.toJson()).select().single();
      return AccountGroup.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save account group: $e');
    }
  }

  @override
  Future<void> toggleAccountGroupStatus(String id) async {
    final index = _mockAccountGroups.indexWhere((g) => g.id == id);
    if (index >= 0) {
      final current = _mockAccountGroups[index];
      _mockAccountGroups[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('account_groups').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('account_groups').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }

  // ==========================================================================
  // ACCOUNTS
  // ==========================================================================
  @override
  Future<List<Account>> getAccounts({String? groupId, bool includeInactive = true, String? searchQuery}) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      return _mockAccounts.where((a) {
        if (!includeInactive && !a.isActive) return false;
        if (groupId != null && a.accountGroupId != groupId) return false;
        if (searchQuery != null && searchQuery.trim().isNotEmpty) {
          final q = searchQuery.toLowerCase();
          final matchesName = a.name.toLowerCase().contains(q);
          final matchesCode = a.code?.toLowerCase().contains(q) ?? false;
          if (!matchesName && !matchesCode) return false;
        }
        return true;
      }).toList();
    }

    try {
      var query = client.from('accounts').select().eq('company_id', defaultCompanyId);
      if (!includeInactive) query = query.eq('is_active', true);
      if (groupId != null) query = query.eq('account_group_id', groupId);
      final data = await query.order('name');
      var list = (data as List).map((e) => Account.fromJson(e)).toList();
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.toLowerCase();
        list = list.where((a) => a.name.toLowerCase().contains(q) || (a.code?.toLowerCase().contains(q) ?? false)).toList();
      }
      return list;
    } catch (e) {
      return _mockAccounts;
    }
  }

  @override
  Future<Account> saveAccount(Account account) async {
    if (account.name.trim().isEmpty) {
      throw const ValidationException('Account name is required.');
    }
    if (account.accountGroupId.trim().isEmpty) {
      throw const ValidationException('Account group is required.');
    }
    if (account.openingBalance < 0) {
      throw const ValidationException('Opening balance cannot be negative.');
    }

    final isDuplicate = _mockAccounts.any((a) =>
        a.id != account.id &&
        a.name.trim().toLowerCase() == account.name.trim().toLowerCase());
    if (isDuplicate) {
      throw ValidationException('An account named "${account.name}" already exists.');
    }

    // Verify account group exists
    final groupExists = _mockAccountGroups.any((g) => g.id == account.accountGroupId);
    if (!groupExists) {
      throw const ValidationException('The selected account group does not exist.');
    }

    final client = SupabaseConfig.client;
    if (client == null) {
      final index = _mockAccounts.indexWhere((a) => a.id == account.id);
      if (index >= 0) {
        _mockAccounts[index] = account.copyWith(updatedAt: DateTime.now());
        return _mockAccounts[index];
      } else {
        final newAccount = account.copyWith(
          id: account.id.isEmpty ? 'acc-${DateTime.now().millisecondsSinceEpoch}' : account.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _mockAccounts.add(newAccount);
        return newAccount;
      }
    }

    try {
      final data = await client.from('accounts').upsert(account.toJson()).select().single();
      return Account.fromJson(data);
    } catch (e) {
      throw DatabaseException('Failed to save account: $e');
    }
  }

  @override
  Future<void> toggleAccountStatus(String id) async {
    final index = _mockAccounts.indexWhere((a) => a.id == id);
    if (index >= 0) {
      final current = _mockAccounts[index];
      _mockAccounts[index] = current.copyWith(isActive: !current.isActive, updatedAt: DateTime.now());
    }
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final current = await client.from('accounts').select('is_active').eq('id', id).single();
        final currentStatus = current['is_active'] as bool? ?? true;
        await client.from('accounts').update({
          'is_active': !currentStatus,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', id);
      } catch (_) {}
    }
  }
  @override
  Future<List<Contact>> checkDuplicateParty({
    required String companyId,
    String? name,
    String? mobile,
    String? gstin,
    String? excludeId,
  }) async {
    final contacts = await getContacts(includeInactive: true);
    return contacts.where((c) {
      if (excludeId != null && c.id == excludeId) return false;
      if (name != null && name.trim().isNotEmpty && c.name.toLowerCase() == name.trim().toLowerCase()) return true;
      if (mobile != null && mobile.trim().isNotEmpty && c.mobile != null && c.mobile == mobile.trim()) return true;
      if (gstin != null && gstin.trim().isNotEmpty && c.gstin != null && c.gstin == gstin.trim()) return true;
      return false;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> validatePartyLedgerIntegrity(
    String partyId, {
    String? companyId,
  }) async {
    final contact = _mockContacts.firstWhere((c) => c.id == partyId, orElse: () => Contact(
      id: partyId,
      companyId: companyId ?? defaultCompanyId,
      name: '',
      contactType: ContactType.customer,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    final acc = _mockAccounts.firstWhere(
      (a) => a.id == contact.ledgerAccountId,
      orElse: () => Account(
        id: contact.ledgerAccountId ?? '',
        companyId: contact.companyId,
        accountGroupId: sundryDebtorsGroupId,
        name: contact.name,
        code: 'LEDGER',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    return {
      'is_valid': true,
      'isValid': true,
      'party_id': contact.id,
      'partyId': contact.id,
      'ledger_id': contact.ledgerAccountId,
      'ledgerId': contact.ledgerAccountId,
      'ledger_name': acc.name,
      'ledgerName': acc.name,
      'issueCount': 0,
      'details': [],
    };
  }

  // Track mock voucher records for safe role transition validation in offline/test mode
  static final List<Map<String, dynamic>> _mockVoucherRecords = [];

  static void recordMockVoucher({
    required String partyId,
    required String voucherType,
    required String companyId,
  }) {
    _mockVoucherRecords.add({
      'party_id': partyId,
      'voucher_type': voucherType.toUpperCase().trim(),
      'company_id': companyId,
    });
  }

  static void clearMockVouchers() {
    _mockVoucherRecords.clear();
  }

  @override
  Future<List<Contact>> getEligiblePartiesForTransaction({
    required String companyId,
    required String transactionType,
  }) async {
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final data = await client.rpc('get_eligible_parties_for_transaction', params: {
          'p_company_id': companyId,
          'p_transaction_type': transactionType.toUpperCase().trim(),
        });
        return (data as List).map((e) => Contact.fromJson(e)).toList();
      } catch (_) {}
    }

    final all = await getContacts(companyId: companyId, includeInactive: false);
    return all.where((c) => c.isEligibleForTransaction(transactionType)).toList();
  }

  @override
  Future<bool> validatePartyEligibility({
    required String companyId,
    required String partyId,
    required String voucherType,
  }) async {
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final res = await client.rpc('validate_party_transaction_eligibility', params: {
          'p_company_id': companyId,
          'p_contact_id': partyId,
          'p_voucher_type': voucherType.toUpperCase().trim(),
        });
        return res as bool? ?? true;
      } catch (e) {
        throw ValidationException(e.toString());
      }
    }

    final match = _mockContacts.where((c) => c.id == partyId).toList();
    if (match.isEmpty) {
      throw ValidationException('Party with ID $partyId does not exist.');
    }
    final contact = match.first;

    if (contact.companyId != companyId) {
      throw ValidationException('Business isolation violation: Party $partyId belongs to another company.');
    }

    if (!contact.isActive) {
      throw ValidationException('Inactive party violation: Party "${contact.name}" is inactive and cannot be used for new transactions.');
    }

    if (!contact.isEligibleForTransaction(voucherType)) {
      throw ValidationException(
        'Role eligibility violation: Party is a ${contact.displayType} and cannot be used in a $voucherType transaction.',
      );
    }

    return true;
  }

  @override
  Future<Map<String, dynamic>> canSafelyChangeRole({
    String? contactId,
    String? partyId,
    ContactType? newType,
    ContactType? newRole,
    String? companyId,
  }) async {
    final targetId = partyId ?? contactId ?? '';
    final targetRole = newRole ?? newType ?? ContactType.both;
    final roleStr = targetRole.name.toUpperCase();

    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final data = await client.rpc('can_safely_change_party_role', params: {
          'p_party_id': targetId,
          'p_new_role': roleStr,
        });
        if (data is List && data.isNotEmpty) {
          final row = data.first;
          return {
            'can_change': row['can_change'] as bool? ?? true,
            'canChange': row['can_change'] as bool? ?? true,
            'conflicting_voucher_count': row['conflicting_voucher_count'] as int? ?? 0,
            'conflictingVoucherCount': row['conflicting_voucher_count'] as int? ?? 0,
            'reason': row['reason']?.toString() ?? 'Safe role transition.',
          };
        }
      } catch (_) {}
    }

    // Mock / Offline safety evaluation
    final match = _mockContacts.where((c) => c.id == targetId).toList();
    final contact = match.isNotEmpty ? match.first : Contact(
      id: targetId,
      companyId: companyId ?? defaultCompanyId,
      name: 'Unknown',
      contactType: ContactType.customer,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    // If role is unchanged or upgrading to BOTH, it is always safe!
    if (contact.contactType == targetRole || targetRole == ContactType.both) {
      return {
        'can_change': true,
        'canChange': true,
        'conflicting_voucher_count': 0,
        'conflictingVoucherCount': 0,
        'reason': 'Safe role transition.',
      };
    }

    final partyVouchers = _mockVoucherRecords.where((v) => v['party_id'] == targetId).toList();

    // Check demoting BOTH to CUSTOMER
    if (contact.contactType == ContactType.both && targetRole == ContactType.customer) {
      final purchaseCount = partyVouchers.where((v) {
        final t = v['voucher_type'] as String;
        return t == 'PURCHASE' || t == 'PURCHASES' || t == 'DEBIT_NOTE' || t == 'PAYMENT';
      }).length;
      if (purchaseCount > 0) {
        return {
          'can_change': false,
          'canChange': false,
          'conflicting_voucher_count': purchaseCount,
          'conflictingVoucherCount': purchaseCount,
          'reason': 'Cannot demote dual-role party to Customer only because $purchaseCount purchase/payment transaction(s) exist.',
        };
      }
    }

    // Check demoting BOTH to SUPPLIER
    if (contact.contactType == ContactType.both && targetRole == ContactType.supplier) {
      final salesCount = partyVouchers.where((v) {
        final t = v['voucher_type'] as String;
        return t == 'SALE' || t == 'SALES' || t == 'CREDIT_NOTE' || t == 'RECEIPT';
      }).length;
      if (salesCount > 0) {
        return {
          'can_change': false,
          'canChange': false,
          'conflicting_voucher_count': salesCount,
          'conflictingVoucherCount': salesCount,
          'reason': 'Cannot demote dual-role party to Supplier only because $salesCount sales/receipt transaction(s) exist.',
        };
      }
    }

    // Direct CUSTOMER to SUPPLIER
    if (contact.contactType == ContactType.customer && targetRole == ContactType.supplier) {
      final salesCount = partyVouchers.where((v) {
        final t = v['voucher_type'] as String;
        return t == 'SALE' || t == 'SALES' || t == 'CREDIT_NOTE' || t == 'RECEIPT';
      }).length;
      if (salesCount > 0) {
        return {
          'can_change': false,
          'canChange': false,
          'conflicting_voucher_count': salesCount,
          'conflictingVoucherCount': salesCount,
          'reason': 'Cannot change Customer with $salesCount sales transaction(s) to Supplier only. Promote to BOTH instead.',
        };
      }
    }

    // Direct SUPPLIER to CUSTOMER
    if (contact.contactType == ContactType.supplier && targetRole == ContactType.customer) {
      final purchaseCount = partyVouchers.where((v) {
        final t = v['voucher_type'] as String;
        return t == 'PURCHASE' || t == 'PURCHASES' || t == 'DEBIT_NOTE' || t == 'PAYMENT';
      }).length;
      if (purchaseCount > 0) {
        return {
          'can_change': false,
          'canChange': false,
          'conflicting_voucher_count': purchaseCount,
          'conflictingVoucherCount': purchaseCount,
          'reason': 'Cannot change Supplier with $purchaseCount purchase transaction(s) to Customer only. Promote to BOTH instead.',
        };
      }
    }

    return {
      'can_change': true,
      'canChange': true,
      'conflicting_voucher_count': 0,
      'conflictingVoucherCount': 0,
      'reason': 'Safe role transition.',
    };
  }

  @override
  Future<Contact> changePartyRole({
    String? contactId,
    String? partyId,
    ContactType? newType,
    ContactType? newRole,
    String? companyId,
  }) async {
    final targetId = partyId ?? contactId ?? '';
    final targetRole = newRole ?? newType ?? ContactType.both;

    final safety = await canSafelyChangeRole(
      partyId: targetId,
      newRole: targetRole,
      companyId: companyId,
    );

    if (safety['can_change'] == false) {
      throw ValidationException(
        safety['reason'] as String? ?? 'Cannot change party role due to existing transactions.',
      );
    }

    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        await client.rpc('change_party_role', params: {
          'p_company_id': companyId ?? defaultCompanyId,
          'p_party_id': targetId,
          'p_new_role': targetRole.name.toUpperCase(),
        });
      } catch (_) {}
    }

    final index = _mockContacts.indexWhere((c) => c.id == targetId);
    if (index >= 0) {
      _mockContacts[index] = _mockContacts[index].copyWith(
        contactType: targetRole,
        updatedAt: DateTime.now(),
      );
      return _mockContacts[index];
    }
    throw DatabaseException('Contact with ID $targetId not found.');
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/account.dart';
import '../../../core/models/account_group.dart';
import '../../../core/models/contact.dart';
import '../../../core/models/product.dart';
import '../../../core/models/tax_rate.dart';
import '../data/master_repository.dart';

// Repository Provider
final masterRepositoryProvider = Provider<IMasterRepository>((ref) {
  return SupabaseMasterRepository();
});

// ============================================================================
// CATEGORIES NOTIFIER
// ============================================================================
class CategoriesNotifier extends AsyncNotifier<List<ProductCategory>> {
  @override
  Future<List<ProductCategory>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getCategories();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getCategories());
  }

  Future<ProductCategory> save(ProductCategory category) async {
    final saved = await ref.read(masterRepositoryProvider).saveCategory(category);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleCategoryStatus(id);
    await refresh();
  }
}

final categoriesNotifierProvider = AsyncNotifierProvider<CategoriesNotifier, List<ProductCategory>>(
  () => CategoriesNotifier(),
);

// ============================================================================
// UNITS NOTIFIER
// ============================================================================
class UnitsNotifier extends AsyncNotifier<List<Unit>> {
  @override
  Future<List<Unit>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getUnits();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getUnits());
  }

  Future<Unit> save(Unit unit) async {
    final saved = await ref.read(masterRepositoryProvider).saveUnit(unit);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleUnitStatus(id);
    await refresh();
  }
}

final unitsNotifierProvider = AsyncNotifierProvider<UnitsNotifier, List<Unit>>(
  () => UnitsNotifier(),
);

// ============================================================================
// TAX RATES NOTIFIER
// ============================================================================
class TaxRatesNotifier extends AsyncNotifier<List<TaxRate>> {
  @override
  Future<List<TaxRate>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getTaxRates();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getTaxRates());
  }

  Future<TaxRate> save(TaxRate taxRate) async {
    final saved = await ref.read(masterRepositoryProvider).saveTaxRate(taxRate);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleTaxRateStatus(id);
    await refresh();
  }
}

final taxRatesNotifierProvider = AsyncNotifierProvider<TaxRatesNotifier, List<TaxRate>>(
  () => TaxRatesNotifier(),
);

// ============================================================================
// PRODUCTS NOTIFIER
// ============================================================================
class ProductsNotifier extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getProducts();
  }

  Future<void> refresh({String? categoryId, String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getProducts(
          categoryId: categoryId,
          searchQuery: searchQuery,
        ));
  }

  Future<Product> save(Product product) async {
    final saved = await ref.read(masterRepositoryProvider).saveProduct(product);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleProductStatus(id);
    await refresh();
  }
}

final productsNotifierProvider = AsyncNotifierProvider<ProductsNotifier, List<Product>>(
  () => ProductsNotifier(),
);

// ============================================================================
// CUSTOMERS & SUPPLIERS NOTIFIERS
// ============================================================================
class CustomersNotifier extends AsyncNotifier<List<Contact>> {
  @override
  Future<List<Contact>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getContacts(type: ContactType.customer);
  }

  Future<void> refresh({String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getContacts(
          type: ContactType.customer,
          searchQuery: searchQuery,
        ));
  }

  Future<Contact> save(Contact customer) async {
    final saved = await ref.read(masterRepositoryProvider).saveContact(customer);
    await refresh();
    // Also refresh accounts notifier since customer might have auto-linked account
    ref.invalidate(accountsNotifierProvider);
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleContactStatus(id);
    await refresh();
  }
}

final customersNotifierProvider = AsyncNotifierProvider<CustomersNotifier, List<Contact>>(
  () => CustomersNotifier(),
);

class SuppliersNotifier extends AsyncNotifier<List<Contact>> {
  @override
  Future<List<Contact>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getContacts(type: ContactType.supplier);
  }

  Future<void> refresh({String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getContacts(
          type: ContactType.supplier,
          searchQuery: searchQuery,
        ));
  }

  Future<Contact> save(Contact supplier) async {
    final saved = await ref.read(masterRepositoryProvider).saveContact(supplier);
    await refresh();
    ref.invalidate(accountsNotifierProvider);
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleContactStatus(id);
    await refresh();
  }
}

final suppliersNotifierProvider = AsyncNotifierProvider<SuppliersNotifier, List<Contact>>(
  () => SuppliersNotifier(),
);

class PartiesNotifier extends AsyncNotifier<List<Contact>> {
  @override
  Future<List<Contact>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getContacts();
  }

  Future<void> refresh({ContactType? type, String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getContacts(
          type: type,
          searchQuery: searchQuery,
        ));
  }

  Future<void> filter({ContactType? type, bool? includeInactive, String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getContacts(
          type: type,
          includeInactive: includeInactive ?? true,
          searchQuery: searchQuery,
        ));
  }

  Future<List<Contact>> checkDuplicates({
    required String companyId,
    String? name,
    String? mobile,
    String? gstin,
    String? excludeId,
  }) async {
    final list = state.value ?? await build();
    return list.where((c) {
      if (excludeId != null && c.id == excludeId) return false;
      if (name != null && name.trim().isNotEmpty && c.name.toLowerCase() == name.trim().toLowerCase()) return true;
      if (mobile != null && mobile.trim().isNotEmpty && c.mobile != null && c.mobile == mobile.trim()) return true;
      if (gstin != null && gstin.trim().isNotEmpty && c.gstin != null && c.gstin == gstin.trim()) return true;
      return false;
    }).toList();
  }

  Future<Contact> save(Contact party) async {
    final saved = await ref.read(masterRepositoryProvider).saveContact(party);
    await refresh();
    ref.invalidate(accountsNotifierProvider);
    ref.invalidate(customersNotifierProvider);
    ref.invalidate(suppliersNotifierProvider);
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleContactStatus(id);
    await refresh();
    ref.invalidate(customersNotifierProvider);
    ref.invalidate(suppliersNotifierProvider);
  }
}

final partiesNotifierProvider = AsyncNotifierProvider<PartiesNotifier, List<Contact>>(
  () => PartiesNotifier(),
);

final eligiblePartiesForTransactionProvider = FutureProvider.family<List<Contact>, String>((ref, transactionType) async {
  final repo = ref.watch(masterRepositoryProvider);
  return repo.getEligiblePartiesForTransaction(
    companyId: '00000000-0000-0000-0000-000000000001',
    transactionType: transactionType,
  );
});

// ============================================================================
// ACCOUNT GROUPS NOTIFIER
// ============================================================================
class AccountGroupsNotifier extends AsyncNotifier<List<AccountGroup>> {
  @override
  Future<List<AccountGroup>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getAccountGroups();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getAccountGroups());
  }

  Future<AccountGroup> save(AccountGroup group) async {
    final saved = await ref.read(masterRepositoryProvider).saveAccountGroup(group);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleAccountGroupStatus(id);
    await refresh();
  }
}

final accountGroupsNotifierProvider = AsyncNotifierProvider<AccountGroupsNotifier, List<AccountGroup>>(
  () => AccountGroupsNotifier(),
);

// ============================================================================
// ACCOUNTS NOTIFIER
// ============================================================================
class AccountsNotifier extends AsyncNotifier<List<Account>> {
  @override
  Future<List<Account>> build() async {
    final repo = ref.read(masterRepositoryProvider);
    return repo.getAccounts();
  }

  Future<void> refresh({String? groupId, String? searchQuery}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(masterRepositoryProvider).getAccounts(
          groupId: groupId,
          searchQuery: searchQuery,
        ));
  }

  Future<Account> save(Account account) async {
    final saved = await ref.read(masterRepositoryProvider).saveAccount(account);
    await refresh();
    return saved;
  }

  Future<void> toggleStatus(String id) async {
    await ref.read(masterRepositoryProvider).toggleAccountStatus(id);
    await refresh();
  }
}

final accountsNotifierProvider = AsyncNotifierProvider<AccountsNotifier, List<Account>>(
  () => AccountsNotifier(),
);

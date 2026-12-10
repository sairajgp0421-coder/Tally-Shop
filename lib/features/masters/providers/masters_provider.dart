import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/contact.dart';
import 'master_providers.dart';

export 'master_providers.dart';

/// Convenience List Providers
final productsListProvider = productsNotifierProvider;
final taxRatesListProvider = taxRatesNotifierProvider;
final accountsListProvider = accountsNotifierProvider;
final customersListProvider = customersNotifierProvider;
final suppliersListProvider = suppliersNotifierProvider;
final categoriesListProvider = categoriesNotifierProvider;
final unitsListProvider = unitsNotifierProvider;
final accountGroupsListProvider = accountGroupsNotifierProvider;

final contactsListProvider = FutureProvider<List<Contact>>((ref) async {
  final repo = ref.watch(masterRepositoryProvider);
  return repo.getContacts();
});

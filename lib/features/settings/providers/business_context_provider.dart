import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/company.dart';
import '../../../core/models/financial_year.dart';
import '../data/company_repository.dart';

// 1. Company Repository Provider
final companyRepositoryProvider = Provider<ICompanyRepository>((ref) {
  return SupabaseCompanyRepository();
});

// 2. Active Company Notifier
class ActiveCompanyNotifier extends StateNotifier<AsyncValue<Company>> {
  final ICompanyRepository _repository;

  ActiveCompanyNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadCompany();
  }

  Future<void> loadCompany({String? companyId}) async {
    state = const AsyncValue.loading();
    try {
      final company = await _repository.getCompanyProfile(companyId: companyId);
      state = AsyncValue.data(company);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateProfile(Company updated) async {
    state = const AsyncValue.loading();
    try {
      final saved = await _repository.updateCompanyProfile(updated);
      state = AsyncValue.data(saved);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final activeCompanyProvider =
    StateNotifierProvider<ActiveCompanyNotifier, AsyncValue<Company>>((ref) {
  final repo = ref.watch(companyRepositoryProvider);
  return ActiveCompanyNotifier(repo);
});

// 3. Active Financial Year Notifier
class ActiveFinancialYearNotifier extends StateNotifier<AsyncValue<FinancialYear>> {
  final ICompanyRepository _repository;
  final Ref _ref;

  ActiveFinancialYearNotifier(this._repository, this._ref) : super(const AsyncValue.loading()) {
    loadActiveYear();
  }

  Future<void> loadActiveYear() async {
    state = const AsyncValue.loading();
    try {
      final companyAsync = _ref.read(activeCompanyProvider);
      final companyId = companyAsync.value?.id;
      final activeFy = await _repository.getActiveFinancialYear(companyId: companyId);
      state = AsyncValue.data(activeFy);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> switchYear(String financialYearId) async {
    try {
      final companyAsync = _ref.read(activeCompanyProvider);
      final companyId = companyAsync.value?.id ?? SupabaseCompanyRepository.defaultCompanyId;
      await _repository.setActiveFinancialYear(companyId, financialYearId);
      _ref.invalidate(financialYearsListProvider);
      await loadActiveYear();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> createYear(FinancialYear newYear) async {
    try {
      final created = await _repository.createFinancialYear(newYear);
      _ref.invalidate(financialYearsListProvider);
      if (created.isActive) {
        state = AsyncValue.data(created);
      }
    } catch (e) {
      rethrow;
    }
  }
}

final activeFinancialYearProvider =
    StateNotifierProvider<ActiveFinancialYearNotifier, AsyncValue<FinancialYear>>((ref) {
  final repo = ref.watch(companyRepositoryProvider);
  return ActiveFinancialYearNotifier(repo, ref);
});

// 4. Financial Years List Provider
final financialYearsListProvider = FutureProvider<List<FinancialYear>>((ref) async {
  final repo = ref.watch(companyRepositoryProvider);
  final company = ref.watch(activeCompanyProvider).value;
  return repo.getFinancialYears(companyId: company?.id);
});

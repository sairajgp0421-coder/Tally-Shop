import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/dashboard_analytics.dart';
import '../../../core/models/voucher.dart';
import '../../inventory/providers/inventory_provider.dart';
import '../../masters/providers/masters_provider.dart';
import '../../transactions/providers/voucher_provider.dart';
import '../data/dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<IDashboardRepository>((ref) {
  final voucherRepo = ref.watch(voucherRepositoryProvider);
  final inventoryRepo = ref.watch(inventoryRepositoryProvider);
  final masterRepo = ref.watch(masterRepositoryProvider);

  return SupabaseDashboardRepository(
    voucherRepository: voucherRepo,
    inventoryRepository: inventoryRepo,
    masterRepository: masterRepo,
  );
});

final selectedPeriodProvider = StateProvider<DashboardPeriod>((ref) => DashboardPeriod.thisMonth);

final customDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

final dashboardFinancialSummaryProvider = FutureProvider<DashboardFinancialSummary>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  final period = ref.watch(selectedPeriodProvider);
  final customRange = ref.watch(customDateRangeProvider);

  return repo.getFinancialSummary(
    period,
    customStart: customRange?.start,
    customEnd: customRange?.end,
  );
});

final salesVsPurchaseTrendProvider = FutureProvider<List<SalesVsPurchaseTrendPoint>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  final period = ref.watch(selectedPeriodProvider);
  final customRange = ref.watch(customDateRangeProvider);

  return repo.getSalesVsPurchaseTrend(
    period,
    customStart: customRange?.start,
    customEnd: customRange?.end,
  );
});

final topSellingProductsProvider = FutureProvider<List<TopSellingProduct>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  final period = ref.watch(selectedPeriodProvider);
  final customRange = ref.watch(customDateRangeProvider);

  return repo.getTopSellingProducts(
    period,
    limit: 5,
    customStart: customRange?.start,
    customEnd: customRange?.end,
  );
});

final topReceivablesProvider = FutureProvider<List<PartyOutstanding>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getTopReceivables(limit: 5);
});

final topPayablesProvider = FutureProvider<List<PartyOutstanding>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getTopPayables(limit: 5);
});

final recentTransactionsProvider = FutureProvider<List<Voucher>>((ref) async {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getRecentTransactions(limit: 8);
});

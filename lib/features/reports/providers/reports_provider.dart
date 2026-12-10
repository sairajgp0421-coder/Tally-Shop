import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/report_models.dart';
import '../../inventory/providers/inventory_provider.dart';
import '../../masters/providers/masters_provider.dart';
import '../../transactions/providers/voucher_provider.dart';
import '../data/reports_repository.dart';

final reportsRepositoryProvider = Provider<IReportsRepository>((ref) {
  final voucherRepo = ref.watch(voucherRepositoryProvider);
  final inventoryRepo = ref.watch(inventoryRepositoryProvider);
  final masterRepo = ref.watch(masterRepositoryProvider);

  return SupabaseReportsRepository(
    voucherRepository: voucherRepo,
    inventoryRepository: inventoryRepo,
    masterRepository: masterRepo,
  );
});

// Default Filter: FY 2026-27 (01-Apr-2026 to 31-Mar-2027)
final activeReportFilterProvider = StateProvider<ReportFilterParams>((ref) {
  final now = DateTime.now();
  final currentYear = now.month >= 4 ? now.year : now.year - 1;
  return ReportFilterParams(
    dateFrom: DateTime(currentYear, 4, 1),
    dateTo: DateTime(currentYear + 1, 3, 31),
    financialYearName: 'FY $currentYear–${(currentYear + 1).toString().substring(2)}',
  );
});

final trialBalanceProvider = FutureProvider.family<TrialBalanceReport, ReportFilterParams>((ref, params) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getTrialBalance(params);
});

final profitAndLossProvider = FutureProvider.family<ProfitAndLossReport, ReportFilterParams>((ref, params) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getProfitAndLoss(params);
});

final balanceSheetProvider = FutureProvider.family<BalanceSheetReport, ReportFilterParams>((ref, params) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getBalanceSheet(params);
});

final ledgerStatementProvider = FutureProvider.family<LedgerStatementReport, ReportFilterParams>((ref, params) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getAccountLedger(params);
});

typedef RegisterQuery = ({ReportFilterParams params, String registerType});

final registerReportProvider = FutureProvider.family<RegisterReport, RegisterQuery>((ref, query) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getRegister(query.params, registerType: query.registerType);
});

typedef PartyQuery = ({ReportFilterParams params, String contactType});

final partyOutstandingProvider = FutureProvider.family<PartyOutstandingReport, PartyQuery>((ref, query) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getPartyOutstanding(query.params, contactType: query.contactType);
});

typedef PartySummaryQuery = ({ReportFilterParams params, String reportType});

final partyFinancialSummaryProvider = FutureProvider.family<PartyOutstandingReport, PartySummaryQuery>((ref, query) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getPartyOutstanding(query.params, contactType: query.reportType);
});

final stockSummaryReportProvider = FutureProvider.family<List<StockSummaryReportRow>, ReportFilterParams>((ref, params) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getStockSummary(params);
});

typedef MovementQuery = ({ReportFilterParams params, bool isSale});

final productMovementReportProvider = FutureProvider.family<List<ProductMovementReportRow>, MovementQuery>((ref, query) async {
  final repo = ref.watch(reportsRepositoryProvider);
  return repo.getProductMovementReport(query.params, isSale: query.isSale);
});

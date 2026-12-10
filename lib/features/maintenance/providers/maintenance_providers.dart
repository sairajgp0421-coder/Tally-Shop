import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../reports/providers/reports_provider.dart';
import '../../inventory/providers/inventory_provider.dart';
import '../../masters/providers/master_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../transactions/providers/voucher_provider.dart';
import '../models/maintenance_models.dart';
import '../services/maintenance_service.dart';

final maintenanceServiceProvider = Provider<IMaintenanceService>((ref) {
  final voucherRepo = ref.watch(voucherRepositoryProvider);
  final masterRepo = ref.watch(masterRepositoryProvider);
  final inventoryRepo = ref.watch(inventoryRepositoryProvider);
  final reportsRepo = ref.watch(reportsRepositoryProvider);
  final backupService = ref.watch(backupServiceProvider);

  return SystemMaintenanceService(
    voucherRepo: voucherRepo,
    masterRepo: masterRepo,
    inventoryRepo: inventoryRepo,
    reportsRepo: reportsRepo,
    backupService: backupService,
  );
});

final accountingHealthProvider = FutureProvider<AccountingHealthReport>((ref) async {
  final service = ref.watch(maintenanceServiceProvider);
  return service.auditAccountingHealth();
});

final inventoryHealthProvider = FutureProvider<InventoryHealthReport>((ref) async {
  final service = ref.watch(maintenanceServiceProvider);
  return service.auditInventoryHealth();
});

final businessAnomaliesProvider = FutureProvider<List<BusinessAnomaly>>((ref) async {
  final service = ref.watch(maintenanceServiceProvider);
  return service.detectBusinessAnomalies();
});

final backupHealthProvider = FutureProvider<BackupHealthReport>((ref) async {
  final service = ref.watch(maintenanceServiceProvider);
  return service.evaluateBackupHealth();
});

final comprehensiveAccountingAuditProvider =
    FutureProvider.autoDispose<ComprehensiveAccountingAudit>((ref) async {
  final service = ref.watch(maintenanceServiceProvider);
  final filter = ref.watch(activeReportFilterProvider);
  return service.auditComprehensiveAccountingIntegrity(
    companyId: filter.companyId ?? '00000000-0000-0000-0000-000000000001',
    fromDate: filter.dateFrom,
    toDate: filter.dateTo,
  );
});

class ErrorLogNotifier extends StateNotifier<AsyncValue<List<AppErrorLogEntry>>> {
  final IMaintenanceService _service;

  ErrorLogNotifier(this._service) : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final logs = await _service.getErrorLogs();
      state = AsyncValue.data(logs);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> log(AppErrorLogEntry entry) async {
    await _service.logError(entry);
    refresh();
  }

  Future<void> resolve(String id) async {
    await _service.resolveError(id);
    refresh();
  }

  Future<void> clearResolved() async {
    await _service.clearResolvedErrors();
    refresh();
  }
}

final errorLogProvider =
    StateNotifierProvider<ErrorLogNotifier, AsyncValue<List<AppErrorLogEntry>>>((ref) {
  final service = ref.watch(maintenanceServiceProvider);
  return ErrorLogNotifier(service);
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../inventory/providers/inventory_provider.dart';
import '../../masters/providers/master_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/migration_models.dart';
import '../services/data_migration_service.dart';

final dataMigrationServiceProvider = Provider<IDataMigrationService>((ref) {
  final masterRepo = ref.watch(masterRepositoryProvider);
  final inventoryRepo = ref.watch(inventoryRepositoryProvider);
  final auditRepo = ref.watch(auditRepositoryProvider);
  final backupService = ref.watch(backupServiceProvider);

  return SystemDataMigrationService(
    masterRepo: masterRepo,
    inventoryRepo: inventoryRepo,
    auditRepo: auditRepo,
    backupService: backupService,
  );
});

final reconciliationProvider = FutureProvider<List<ReconciliationItem>>((ref) async {
  final service = ref.watch(dataMigrationServiceProvider);
  return service.calculateReconciliation({});
});

class GoLivePlanNotifier extends StateNotifier<AsyncValue<GoLiveCutoverPlan>> {
  final IDataMigrationService _service;

  GoLivePlanNotifier(this._service) : super(const AsyncValue.loading()) {
    loadPlan();
  }

  Future<void> loadPlan() async {
    try {
      final plan = await _service.getGoLivePlan();
      state = AsyncValue.data(plan);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> toggleItem(String itemId, bool isCompleted) async {
    try {
      final updated = await _service.updateChecklistItem(itemId, isCompleted);
      state = AsyncValue.data(updated);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final goLivePlanProvider =
    StateNotifierProvider<GoLivePlanNotifier, AsyncValue<GoLiveCutoverPlan>>((ref) {
  final service = ref.watch(dataMigrationServiceProvider);
  return GoLivePlanNotifier(service);
});

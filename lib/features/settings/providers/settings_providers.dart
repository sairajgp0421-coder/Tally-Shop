import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/app_settings_models.dart';
import '../../../core/models/audit_models.dart';
import '../../../core/models/backup_models.dart';
import '../data/audit_repository.dart';
import '../data/settings_repository.dart';
import '../services/backup_service.dart';

// Repositories
final auditRepositoryProvider = Provider<IAuditRepository>((ref) {
  return SupabaseAuditRepository();
});

final settingsRepositoryProvider = Provider<ISettingsRepository>((ref) {
  final auditRepo = ref.watch(auditRepositoryProvider);
  return SupabaseSettingsRepository(auditRepository: auditRepo);
});

final backupServiceProvider = Provider<IBackupService>((ref) {
  final auditRepo = ref.watch(auditRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return SystemBackupService(
    auditRepository: auditRepo,
    settingsRepository: settingsRepo,
  );
});

// App Settings Notifier
class AppSettingsNotifier extends StateNotifier<AsyncValue<SystemAppSettings>> {
  final ISettingsRepository _repository;

  AppSettingsNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadSettings();
  }

  Future<void> loadSettings() async {
    state = const AsyncValue.loading();
    try {
      final settings = await _repository.getSettings();
      state = AsyncValue.data(settings);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateCompany(CompanySettings company) async {
    final current = state.value ?? const SystemAppSettings();
    final updated = current.copyWith(company: company);
    state = AsyncValue.data(updated);
    try {
      await _repository.updateCompanySettings(company);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> updateAccounting(AccountingSettings accounting) async {
    final current = state.value ?? const SystemAppSettings();
    final updated = current.copyWith(accounting: accounting);
    state = AsyncValue.data(updated);
    try {
      await _repository.updateAccountingSettings(accounting);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> updateInventory(InventorySettings inventory) async {
    final current = state.value ?? const SystemAppSettings();
    final updated = current.copyWith(inventory: inventory);
    state = AsyncValue.data(updated);
    try {
      await _repository.updateInventorySettings(inventory);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> updateNumbering(InvoiceNumberingSettings numbering) async {
    final current = state.value ?? const SystemAppSettings();
    final updated = current.copyWith(numbering: numbering);
    state = AsyncValue.data(updated);
    try {
      await _repository.updateNumberingSettings(numbering);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AsyncValue<SystemAppSettings>>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return AppSettingsNotifier(repo);
});

// Audit Logs Providers
final auditFilterProvider = StateProvider<AuditFilterParams>((ref) {
  return const AuditFilterParams();
});

final auditLogsProvider = FutureProvider.autoDispose<List<AuditLogEntry>>((ref) async {
  final repo = ref.watch(auditRepositoryProvider);
  final filter = ref.watch(auditFilterProvider);
  return repo.getAuditLogs(filter);
});

// Backup History Provider
final backupHistoryProvider = FutureProvider.autoDispose<List<BackupMetadata>>((ref) async {
  final service = ref.watch(backupServiceProvider);
  return service.getBackupHistory();
});

// System Health Diagnostics Provider
final systemHealthProvider = FutureProvider.autoDispose<SystemHealthReport>((ref) async {
  final service = ref.watch(backupServiceProvider);
  return service.runSystemDiagnostics();
});

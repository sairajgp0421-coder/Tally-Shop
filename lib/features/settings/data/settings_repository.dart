import '../../../core/database/supabase_config.dart';
import '../../../core/models/app_settings_models.dart';
import 'audit_repository.dart';

abstract class ISettingsRepository {
  Future<SystemAppSettings> getSettings();
  Future<void> saveSettings(SystemAppSettings settings);
  Future<void> updateCompanySettings(CompanySettings company);
  Future<void> updateAccountingSettings(AccountingSettings accounting);
  Future<void> updateInventorySettings(InventorySettings inventory);
  Future<void> updateNumberingSettings(InvoiceNumberingSettings numbering);
}

class SupabaseSettingsRepository implements ISettingsRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';

  final IAuditRepository _auditRepository;
  SystemAppSettings _cachedSettings = const SystemAppSettings();

  SupabaseSettingsRepository({IAuditRepository? auditRepository})
      : _auditRepository = auditRepository ?? SupabaseAuditRepository();

  @override
  Future<SystemAppSettings> getSettings() async {
    final client = SupabaseConfig.client;
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        final res = await client
            .from('app_settings')
            .select()
            .eq('company_id', defaultCompanyId)
            .eq('setting_key', 'system_config')
            .maybeSingle();

        if (res != null && res['setting_value'] != null) {
          _cachedSettings = SystemAppSettings.fromJson(res['setting_value'] as Map<String, dynamic>);
          return _cachedSettings;
        }
      } catch (_) {}
    }
    return _cachedSettings;
  }

  @override
  Future<void> saveSettings(
    SystemAppSettings settings, {
    String action = 'UPDATE_SYSTEM_SETTINGS',
    String? diffSummary,
  }) async {
    final old = _cachedSettings;
    _cachedSettings = settings;

    final client = SupabaseConfig.client;
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        await client.from('app_settings').upsert({
          'company_id': defaultCompanyId,
          'setting_key': 'system_config',
          'setting_value': settings.toJson(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
    }

    // Log in audit trail
    await _auditRepository.logAction(
      module: 'Settings',
      action: action,
      entityType: 'app_settings',
      entityId: 'system_config',
      entityReference: 'Global System Settings',
      diffSummary: diffSummary ?? 'Saved updated policies for Company, Accounting, Inventory and Numbering',
      oldData: old.toJson(),
      newData: settings.toJson(),
    );
  }

  @override
  Future<void> updateCompanySettings(CompanySettings company) async {
    final updated = _cachedSettings.copyWith(company: company);
    await saveSettings(
      updated,
      action: 'UPDATE_COMPANY_SETTINGS',
      diffSummary: 'Updated company profile details for ${company.legalName}',
    );
  }

  @override
  Future<void> updateAccountingSettings(AccountingSettings accounting) async {
    final updated = _cachedSettings.copyWith(accounting: accounting);
    await saveSettings(
      updated,
      action: 'UPDATE_ACCOUNTING_SETTINGS',
      diffSummary: 'Updated accounting policies and precision',
    );
  }

  @override
  Future<void> updateInventorySettings(InventorySettings inventory) async {
    final updated = _cachedSettings.copyWith(inventory: inventory);
    await saveSettings(
      updated,
      action: 'UPDATE_INVENTORY_SETTINGS',
      diffSummary: 'Updated inventory negative stock and valuation policies',
    );
  }

  @override
  Future<void> updateNumberingSettings(InvoiceNumberingSettings numbering) async {
    final updated = _cachedSettings.copyWith(numbering: numbering);
    await saveSettings(
      updated,
      action: 'UPDATE_NUMBERING_SETTINGS',
      diffSummary: 'Updated voucher prefixes and numbering padding',
    );
  }
}

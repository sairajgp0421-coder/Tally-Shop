import '../../../core/database/supabase_config.dart';
import '../../../core/models/audit_models.dart';

abstract class IAuditRepository {
  Future<void> logAction({
    required String module,
    required String action,
    required String entityType,
    required String entityId,
    String entityReference = '',
    String? userName,
    Map<String, dynamic>? oldData,
    Map<String, dynamic>? newData,
    String? diffSummary,
  });

  Future<List<AuditLogEntry>> getAuditLogs(AuditFilterParams params);
}

class SupabaseAuditRepository implements IAuditRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';

  // In-memory dev/test store
  final List<AuditLogEntry> _mockAuditLogs = [];

  SupabaseAuditRepository() {
    _initMockLogs();
  }

  void _initMockLogs() {
    final now = DateTime.now();
    _mockAuditLogs.addAll([
      AuditLogEntry(
        id: 'audit-001',
        companyId: defaultCompanyId,
        userName: 'Admin Owner',
        module: 'Accounting',
        action: 'POST_VOUCHER',
        entityType: 'vouchers',
        entityId: 'v-001',
        entityReference: 'SAL-000001',
        diffSummary: 'Posted Sales voucher for ₹ 4,720.00',
        timestamp: now.subtract(const Duration(hours: 3)),
      ),
      AuditLogEntry(
        id: 'audit-002',
        companyId: defaultCompanyId,
        userName: 'Admin Owner',
        module: 'Inventory',
        action: 'STOCK_ADJUSTMENT',
        entityType: 'stock_adjustments',
        entityId: 'adj-001',
        entityReference: 'STK-000001',
        diffSummary: 'Adjusted Royal Basmati Rice stock (+10 units)',
        timestamp: now.subtract(const Duration(hours: 2)),
      ),
      AuditLogEntry(
        id: 'audit-003',
        companyId: defaultCompanyId,
        userName: 'Admin Owner',
        module: 'Masters',
        action: 'UPDATE_PRODUCT',
        entityType: 'products',
        entityId: 'p-001',
        entityReference: 'Royal Basmati Rice 5kg',
        diffSummary: 'Selling Price: ₹ 480.00 → ₹ 500.00',
        oldData: {'selling_price': 480.00},
        newData: {'selling_price': 500.00},
        timestamp: now.subtract(const Duration(minutes: 45)),
      ),
      AuditLogEntry(
        id: 'audit-004',
        companyId: defaultCompanyId,
        userName: 'Admin Owner',
        module: 'Settings',
        action: 'UPDATE_SETTINGS',
        entityType: 'app_settings',
        entityId: 'company_profile',
        entityReference: 'Company Profile',
        diffSummary: 'Updated business contact phone and GSTIN',
        timestamp: now.subtract(const Duration(minutes: 20)),
      ),
    ]);
  }

  @override
  Future<void> logAction({
    required String module,
    required String action,
    required String entityType,
    required String entityId,
    String entityReference = '',
    String? userName,
    Map<String, dynamic>? oldData,
    Map<String, dynamic>? newData,
    String? diffSummary,
  }) async {
    final client = SupabaseConfig.client;
    final now = DateTime.now();

    final entry = AuditLogEntry(
      id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
      companyId: defaultCompanyId,
      userId: client?.auth.currentUser?.id,
      userName: userName ?? 'Admin Owner',
      module: module,
      action: action,
      entityType: entityType,
      entityId: entityId,
      entityReference: entityReference,
      oldData: oldData,
      newData: newData,
      diffSummary: diffSummary,
      timestamp: now,
    );

    // Record locally
    _mockAuditLogs.insert(0, entry);

    // Record in Supabase if active
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        await client.from('audit_logs').insert({
          'company_id': defaultCompanyId,
          'user_id': client.auth.currentUser?.id,
          'user_name': entry.userName,
          'module': module,
          'action': action,
          'table_name': entityType,
          'record_id': entityId.isNotEmpty ? entityId : '00000000-0000-0000-0000-000000000000',
          'entity_reference': entityReference,
          'old_data': oldData,
          'new_data': newData,
          'diff_summary': diffSummary,
          'created_at': now.toIso8601String(),
        });
      } catch (_) {}
    }
  }

  @override
  Future<List<AuditLogEntry>> getAuditLogs(AuditFilterParams params) async {
    final client = SupabaseConfig.client;

    if (client != null && SupabaseConfig.isInitialized) {
      try {
        var query = client.from('audit_logs').select().eq('company_id', defaultCompanyId);

        if (params.module != null && params.module != 'ALL') {
          query = query.eq('module', params.module!);
        }
        if (params.action != null && params.action != 'ALL') {
          query = query.eq('action', params.action!);
        }
        if (params.dateFrom != null) {
          query = query.gte('created_at', params.dateFrom!.toIso8601String());
        }
        if (params.dateTo != null) {
          query = query.lte('created_at', params.dateTo!.add(const Duration(days: 1)).toIso8601String());
        }

        final res = await query.order('created_at', ascending: false).limit(100);
        if (res.isNotEmpty) {
          return (res as List).map((e) => AuditLogEntry.fromJson(e as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
    }

    // Local filter fallback
    return _mockAuditLogs.where((l) {
      if (params.module != null && params.module != 'ALL' && l.module.toLowerCase() != params.module!.toLowerCase()) {
        return false;
      }
      if (params.action != null && params.action != 'ALL' && l.action.toLowerCase() != params.action!.toLowerCase()) {
        return false;
      }
      if (params.dateFrom != null && l.timestamp.isBefore(params.dateFrom!)) {
        return false;
      }
      if (params.dateTo != null && l.timestamp.isAfter(params.dateTo!.add(const Duration(days: 1)))) {
        return false;
      }
      if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
        final q = params.searchQuery!.toLowerCase();
        final ref = l.entityReference.toLowerCase();
        final summary = (l.diffSummary ?? '').toLowerCase();
        final user = l.userName.toLowerCase();
        if (!ref.contains(q) && !summary.contains(q) && !user.contains(q)) return false;
      }
      return true;
    }).toList();
  }
}

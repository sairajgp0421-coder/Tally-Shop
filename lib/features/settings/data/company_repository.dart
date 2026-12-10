import '../../../core/database/database_exception.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/models/company.dart';
import '../../../core/models/financial_year.dart';
import 'audit_repository.dart';

abstract class ICompanyRepository {
  Future<Company> getCompanyProfile({String? companyId});
  Future<Company> updateCompanyProfile(Company company);
  Future<List<FinancialYear>> getFinancialYears({String? companyId});
  Future<FinancialYear> getActiveFinancialYear({String? companyId});
  Future<FinancialYear> createFinancialYear(FinancialYear financialYear);
  Future<void> setActiveFinancialYear(String companyId, String financialYearId);
  Future<void> updateFinancialYearLock({
    required String financialYearId,
    required bool isLocked,
    DateTime? lockDate,
  });
}

class SupabaseCompanyRepository implements ICompanyRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';
  static const String defaultFinancialYearId = '00000000-0000-0000-0000-000000000010';

  final IAuditRepository _auditRepository;

  // In-Memory fallback store for offline development / testing
  late Company _cachedCompany;
  final List<FinancialYear> _mockFinancialYears = [];

  SupabaseCompanyRepository({IAuditRepository? auditRepository})
      : _auditRepository = auditRepository ?? SupabaseAuditRepository() {
    _initDefaults();
  }

  void _initDefaults() {
    final now = DateTime.now();
    _cachedCompany = Company(
      id: defaultCompanyId,
      name: 'Sainath Namkeen & Bakery',
      businessName: 'Sainath Namkeen & Bakery',
      legalName: 'Sainath Namkeen & Bakery Private Limited',
      tradeName: 'Sainath Namkeen & Bakery',
      address: 'Shop #4, Main Commercial Complex, Sector 4, Indore',
      city: 'Indore',
      state: 'Madhya Pradesh',
      pincode: '452001',
      country: 'India',
      phone: '+91 98260 12345',
      email: 'accounts@sainathbakery.com',
      gstin: '23AABCU9603R1ZM',
      pan: 'AABCU9603R',
      currency: 'INR',
      currencySymbol: '₹',
      status: 'ACTIVE',
      createdAt: now,
      updatedAt: now,
    );

    _mockFinancialYears.addAll([
      FinancialYear(
        id: defaultFinancialYearId,
        companyId: defaultCompanyId,
        name: 'FY 2026-27',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2027, 3, 31),
        isActive: true,
        isLocked: false,
        createdAt: now,
        updatedAt: now,
      ),
      FinancialYear(
        id: '00000000-0000-0000-0000-000000000009',
        companyId: defaultCompanyId,
        name: 'FY 2025-26',
        startDate: DateTime(2025, 4, 1),
        endDate: DateTime(2026, 3, 31),
        isActive: false,
        isLocked: true,
        lockDate: DateTime(2026, 3, 31),
        createdAt: now.subtract(const Duration(days: 365)),
        updatedAt: now,
      ),
    ]);
  }

  @override
  Future<Company> getCompanyProfile({String? companyId}) async {
    final targetId = companyId ?? defaultCompanyId;
    final client = SupabaseConfig.client;

    if (client != null && SupabaseConfig.isInitialized) {
      try {
        final res = await client.from('companies').select().eq('id', targetId).maybeSingle();
        if (res != null) {
          _cachedCompany = Company.fromJson(res);
          return _cachedCompany;
        }
      } catch (_) {
        // Fallback to in-memory cache
      }
    }
    return _cachedCompany;
  }

  @override
  Future<Company> updateCompanyProfile(Company company) async {
    final old = _cachedCompany;
    final updated = company.copyWith(updatedAt: DateTime.now());
    _cachedCompany = updated;

    final client = SupabaseConfig.client;
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        await client.from('companies').upsert(updated.toJson());

        // Also update app_settings to keep both representations unified
        try {
          final settingsRes = await client
              .from('app_settings')
              .select()
              .eq('company_id', company.id)
              .eq('setting_key', 'system_config')
              .maybeSingle();

          if (settingsRes != null && settingsRes['setting_value'] != null) {
            final val = Map<String, dynamic>.from(settingsRes['setting_value'] as Map);
            val['company'] = {
              'legal_name': updated.resolvedLegalName,
              'trade_name': updated.displayName,
              'address': updated.address ?? '',
              'phone': updated.phone ?? '',
              'email': updated.email ?? '',
              'gstin': updated.gstin ?? '',
              'currency': updated.currency,
              'currency_symbol': updated.currencySymbol,
            };
            await client.from('app_settings').update({
              'setting_value': val,
              'updated_at': DateTime.now().toIso8601String(),
            }).eq('company_id', company.id).eq('setting_key', 'system_config');
          }
        } catch (_) {}
      } catch (e) {
        throw DatabaseException('Failed to update company profile in database: $e');
      }
    }

    // Record in Audit Trail
    await _auditRepository.logAction(
      module: 'Settings',
      action: 'UPDATE_COMPANY_PROFILE',
      entityType: 'companies',
      entityId: company.id,
      entityReference: company.displayName,
      diffSummary: 'Updated business profile for ${company.displayName} (${company.resolvedLegalName})',
      oldData: old.toJson(),
      newData: updated.toJson(),
    );

    return updated;
  }

  @override
  Future<List<FinancialYear>> getFinancialYears({String? companyId}) async {
    final targetId = companyId ?? defaultCompanyId;
    final client = SupabaseConfig.client;

    if (client != null && SupabaseConfig.isInitialized) {
      try {
        final res = await client
            .from('financial_years')
            .select()
            .eq('company_id', targetId)
            .order('start_date', ascending: false);

        final list = (res as List).map((e) => FinancialYear.fromJson(e)).toList();
        return list;
      } catch (_) {
        // Fallback to local
      }
    }

    final list = _mockFinancialYears.where((fy) => fy.companyId == targetId).toList();
    list.sort((a, b) => b.startDate.compareTo(a.startDate));
    return list;
  }

  @override
  Future<FinancialYear> getActiveFinancialYear({String? companyId}) async {
    final list = await getFinancialYears(companyId: companyId);
    return list.firstWhere(
      (fy) => fy.isActive,
      orElse: () => list.isNotEmpty
          ? list.first
          : FinancialYear(
              id: defaultFinancialYearId,
              companyId: companyId ?? defaultCompanyId,
              name: 'FY 2026-27',
              startDate: DateTime(2026, 4, 1),
              endDate: DateTime(2027, 3, 31),
              isActive: true,
              createdAt: DateTime.now(),
            ),
    );
  }

  @override
  Future<FinancialYear> createFinancialYear(FinancialYear financialYear) async {
    // Basic validation
    if (financialYear.name.trim().isEmpty) {
      throw const ValidationException('Financial Year name is required.');
    }
    if (!financialYear.endDate.isAfter(financialYear.startDate)) {
      throw const ValidationException('Financial Year end date must be after start date.');
    }

    final client = SupabaseConfig.client;
    final now = DateTime.now();
    final fyToSave = financialYear.copyWith(
      id: financialYear.id.isEmpty ? 'fy-${now.millisecondsSinceEpoch}' : financialYear.id,
      createdAt: now,
      updatedAt: now,
    );

    // If activating new FY, deactivate previous active FYs
    if (fyToSave.isActive) {
      for (var i = 0; i < _mockFinancialYears.length; i++) {
        if (_mockFinancialYears[i].companyId == fyToSave.companyId) {
          _mockFinancialYears[i] = _mockFinancialYears[i].copyWith(isActive: false, updatedAt: now);
        }
      }
    }
    _mockFinancialYears.add(fyToSave);

    if (client != null && SupabaseConfig.isInitialized) {
      try {
        if (fyToSave.isActive) {
          await client
              .from('financial_years')
              .update({'is_active': false, 'updated_at': now.toIso8601String()})
              .eq('company_id', fyToSave.companyId)
              .eq('is_active', true);
        }
        final res = await client.from('financial_years').insert(fyToSave.toJson()).select().single();
        return FinancialYear.fromJson(res);
      } catch (e) {
        throw DatabaseException('Failed to create financial year: $e');
      }
    }

    // Audit log
    await _auditRepository.logAction(
      module: 'Settings',
      action: 'CREATE_FINANCIAL_YEAR',
      entityType: 'financial_years',
      entityId: fyToSave.id,
      entityReference: fyToSave.name,
      diffSummary: 'Created financial year ${fyToSave.name} (${fyToSave.cycleString})',
      newData: fyToSave.toJson(),
    );

    return fyToSave;
  }

  @override
  Future<void> setActiveFinancialYear(String companyId, String financialYearId) async {
    final now = DateTime.now();

    // Local in-memory update
    for (var i = 0; i < _mockFinancialYears.length; i++) {
      if (_mockFinancialYears[i].companyId == companyId) {
        final isSelected = _mockFinancialYears[i].id == financialYearId;
        _mockFinancialYears[i] = _mockFinancialYears[i].copyWith(isActive: isSelected, updatedAt: now);
      }
    }

    final client = SupabaseConfig.client;
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        // Try atomic RPC first
        try {
          await client.rpc('set_active_financial_year', params: {
            'p_company_id': companyId,
            'p_financial_year_id': financialYearId,
          });
          return;
        } catch (_) {
          // Fallback direct updates
          await client
              .from('financial_years')
              .update({'is_active': false, 'updated_at': now.toIso8601String()})
              .eq('company_id', companyId);

          await client
              .from('financial_years')
              .update({'is_active': true, 'updated_at': now.toIso8601String()})
              .eq('id', financialYearId)
              .eq('company_id', companyId);
        }
      } catch (e) {
        throw DatabaseException('Failed to switch active financial year: $e');
      }
    }

    await _auditRepository.logAction(
      module: 'Settings',
      action: 'SET_ACTIVE_FINANCIAL_YEAR',
      entityType: 'financial_years',
      entityId: financialYearId,
      entityReference: 'Active Accounting Year',
      diffSummary: 'Switched active accounting financial year to ID $financialYearId',
    );
  }

  @override
  Future<void> updateFinancialYearLock({
    required String financialYearId,
    required bool isLocked,
    DateTime? lockDate,
  }) async {
    final now = DateTime.now();
    final index = _mockFinancialYears.indexWhere((fy) => fy.id == financialYearId);
    if (index >= 0) {
      _mockFinancialYears[index] = _mockFinancialYears[index].copyWith(
        isLocked: isLocked,
        lockDate: lockDate,
        updatedAt: now,
      );
    }

    final client = SupabaseConfig.client;
    if (client != null && SupabaseConfig.isInitialized) {
      try {
        await client.from('financial_years').update({
          'is_locked': isLocked,
          'lock_date': lockDate?.toIso8601String().split('T').first,
          'updated_at': now.toIso8601String(),
        }).eq('id', financialYearId);
      } catch (e) {
        throw DatabaseException('Failed to update financial year lock: $e');
      }
    }

    await _auditRepository.logAction(
      module: 'Settings',
      action: 'UPDATE_FY_PERIOD_LOCK',
      entityType: 'financial_years',
      entityId: financialYearId,
      entityReference: 'Financial Period Lock',
      diffSummary: isLocked
          ? 'Locked financial year prior to ${lockDate?.toIso8601String().split('T').first}'
          : 'Unlocked financial year',
    );
  }
}

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/audit_models.dart';
import 'package:tally_shop/core/models/backup_models.dart';
import 'package:tally_shop/features/settings/data/audit_repository.dart';
import 'package:tally_shop/features/settings/data/settings_repository.dart';
import 'package:tally_shop/features/settings/services/backup_service.dart';

void main() {
  group('Phase 9 — Audit Trail Repository & Immutability Tests', () {
    late IAuditRepository auditRepo;

    setUp(() {
      auditRepo = SupabaseAuditRepository();
    });

    test('Loads seeded mock audit logs on initialization', () async {
      final logs = await auditRepo.getAuditLogs(const AuditFilterParams());
      expect(logs.isNotEmpty, isTrue);
      expect(logs.first.module, isNotEmpty);
      expect(logs.first.action, isNotEmpty);
    });

    test('Logs actions immutably and preserves before/after state diffs', () async {
      final beforeCount = (await auditRepo.getAuditLogs(const AuditFilterParams())).length;

      await auditRepo.logAction(
        module: 'Accounting',
        action: 'POST_VOUCHER',
        entityType: 'vouchers',
        entityId: 'test-v-100',
        entityReference: 'SAL-000099',
        userName: 'Store Accountant',
        oldData: {'status': 'DRAFT'},
        newData: {'status': 'POSTED', 'amount': 15000.0},
        diffSummary: 'Posted Sales invoice SAL-000099 for ₹ 15,000.00',
      );

      final updatedLogs = await auditRepo.getAuditLogs(const AuditFilterParams());
      expect(updatedLogs.length, equals(beforeCount + 1));

      final newest = updatedLogs.first;
      expect(newest.entityReference, equals('SAL-000099'));
      expect(newest.action, equals('POST_VOUCHER'));
      expect(newest.oldData?['status'], equals('DRAFT'));
      expect(newest.newData?['status'], equals('POSTED'));
      expect(newest.userName, equals('Store Accountant'));
    });

    test('Filters audit entries by module and search query', () async {
      await auditRepo.logAction(
        module: 'Inventory',
        action: 'STOCK_ADJUSTMENT',
        entityType: 'stock_transactions',
        entityId: 'adj-01',
        entityReference: 'ADJ-000042',
        userName: 'Inventory Manager',
        diffSummary: 'Adjusted Sugar stock by -5 units',
      );

      final invLogs = await auditRepo.getAuditLogs(const AuditFilterParams(module: 'Inventory'));
      expect(invLogs.every((l) => l.module == 'Inventory'), isTrue);

      final searchLogs = await auditRepo.getAuditLogs(const AuditFilterParams(searchQuery: 'ADJ-000042'));
      expect(searchLogs.length, equals(1));
      expect(searchLogs.first.entityReference, equals('ADJ-000042'));
    });
  });

  group('Phase 9 — Application Settings Repository Tests', () {
    late IAuditRepository auditRepo;
    late ISettingsRepository settingsRepo;

    setUp(() {
      auditRepo = SupabaseAuditRepository();
      settingsRepo = SupabaseSettingsRepository(auditRepository: auditRepo);
    });

    test('Loads initial default system settings', () async {
      final settings = await settingsRepo.getSettings();
      expect(settings.company.legalName, isNotEmpty);
      expect(settings.accounting.decimalPrecision, equals(2));
      expect(settings.inventory.valuationMethod, equals('WEIGHTED_AVERAGE'));
      expect(settings.numbering.salesPrefix, equals('SAL'));
      expect(settings.numbering.paddingZeros, equals(6));
    });

    test('Updates company profile and writes an audit log', () async {
      final initial = await settingsRepo.getSettings();
      final updatedCompany = initial.company.copyWith(
        legalName: 'Vijayrath Enterprises Pvt Ltd',
        gstin: '27ABCDE1234F1Z5',
      );

      await settingsRepo.updateCompanySettings(updatedCompany);
      final reloaded = await settingsRepo.getSettings();

      expect(reloaded.company.legalName, equals('Vijayrath Enterprises Pvt Ltd'));
      expect(reloaded.company.gstin, equals('27ABCDE1234F1Z5'));

      // Verify audit trail entry was generated
      final auditLogs = await auditRepo.getAuditLogs(const AuditFilterParams(module: 'Settings'));
      expect(auditLogs.any((l) => l.action == 'UPDATE_COMPANY_SETTINGS'), isTrue);
    });

    test('Updates accounting policies and inventory settings', () async {
      final initial = await settingsRepo.getSettings();
      final updatedAccounting = initial.accounting.copyWith(
        decimalPrecision: 3,
        autoRoundOffVouchers: false,
      );
      final updatedInventory = initial.inventory.copyWith(
        allowNegativeStock: true,
        valuationMethod: 'FIFO',
      );

      await settingsRepo.updateAccountingSettings(updatedAccounting);
      await settingsRepo.updateInventorySettings(updatedInventory);

      final reloaded = await settingsRepo.getSettings();
      expect(reloaded.accounting.decimalPrecision, equals(3));
      expect(reloaded.accounting.autoRoundOffVouchers, isFalse);
      expect(reloaded.inventory.allowNegativeStock, isTrue);
      expect(reloaded.inventory.valuationMethod, equals('FIFO'));
    });

    test('Updates invoice numbering prefixes and padding', () async {
      final initial = await settingsRepo.getSettings();
      final updatedNumbering = initial.numbering.copyWith(
        salesPrefix: 'INV',
        purchasePrefix: 'BILL',
        paddingZeros: 8,
      );

      await settingsRepo.updateNumberingSettings(updatedNumbering);
      final reloaded = await settingsRepo.getSettings();

      expect(reloaded.numbering.salesPrefix, equals('INV'));
      expect(reloaded.numbering.purchasePrefix, equals('BILL'));
      expect(reloaded.numbering.paddingZeros, equals(8));
    });
  });

  group('Phase 9 — Backup & Disaster Recovery Tests', () {
    late IAuditRepository auditRepo;
    late ISettingsRepository settingsRepo;
    late IBackupService backupService;

    setUp(() {
      auditRepo = SupabaseAuditRepository();
      settingsRepo = SupabaseSettingsRepository(auditRepository: auditRepo);
      backupService = SystemBackupService(
        auditRepository: auditRepo,
        settingsRepository: settingsRepo,
      );
    });

    test('Generates complete JSON backup package with valid SHA-256 checksum', () async {
      final package = await backupService.createBackup(createdByName: 'Test Admin');

      expect(package.metadata.backupNumber, startsWith('BCK-'));
      expect(package.metadata.checksum.length, equals(64)); // SHA-256 is 64 hex characters
      expect(package.metadata.fileSizeBytes, greaterThan(0));
      expect(package.metadata.status, equals('SUCCESS'));
      expect(package.data.containsKey('settings'), isTrue);
      expect(package.data.containsKey('vouchers'), isTrue);

      // Verify SHA-256 independently
      final dataJsonString = jsonEncode(package.data);
      final calculatedHash = sha256.convert(utf8.encode(dataJsonString)).toString();
      expect(package.metadata.checksum, equals(calculatedHash));

      // Check history
      final history = await backupService.getBackupHistory();
      expect(history.any((b) => b.backupNumber == package.metadata.backupNumber), isTrue);
    });

    test('Restore creates safety pre-restore backup and logs action', () async {
      final originalPkg = await backupService.createBackup(createdByName: 'Initial Owner');
      final beforeRestoreCount = (await backupService.getBackupHistory()).length;

      // Execute restore
      await backupService.restoreBackup(originalPkg, adminConfirmedBy: 'Admin Sairaj');

      // Verify safety pre-restore backup was automatically created
      final afterRestoreHistory = await backupService.getBackupHistory();
      expect(afterRestoreHistory.length, equals(beforeRestoreCount + 1));
      expect(afterRestoreHistory.any((b) => b.backupType == 'SAFETY_PRE_RESTORE'), isTrue);

      // Verify audit log
      final auditLogs = await auditRepo.getAuditLogs(const AuditFilterParams(module: 'System'));
      expect(auditLogs.any((l) => l.action == 'RESTORE_BACKUP'), isTrue);
    });

    test('Rejects restore on corrupted package checksum', () async {
      final originalPkg = await backupService.createBackup(createdByName: 'Tamper Test');

      // Tamper with data without updating metadata checksum
      final tamperedData = Map<String, dynamic>.from(originalPkg.data);
      tamperedData['settings'] = {'hacked': true};

      final tamperedPkg = BackupPackage(
        metadata: originalPkg.metadata,
        data: tamperedData,
      );

      expect(
        () => backupService.restoreBackup(tamperedPkg, adminConfirmedBy: 'Attacker'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Phase 9 — System Health & Diagnostics Tests', () {
    late IAuditRepository auditRepo;
    late ISettingsRepository settingsRepo;
    late IBackupService backupService;

    setUp(() {
      auditRepo = SupabaseAuditRepository();
      settingsRepo = SupabaseSettingsRepository(auditRepository: auditRepo);
      backupService = SystemBackupService(
        auditRepository: auditRepo,
        settingsRepository: settingsRepo,
      );
    });

    test('Runs full system diagnostics and verifies accounting balance', () async {
      final report = await backupService.runSystemDiagnostics();

      expect(report.checkedAt, isNotNull);
      expect(report.databaseStatus, isNotEmpty);
      expect(report.rlsStatus, equals('ACTIVE'));
      expect(report.unbalancedVouchers, equals(0)); // Balanced double entry
      expect(report.duplicateVouchers, equals(0));  // Unique sequential numbering
      expect(report.orphanRecords, equals(0));
      expect(report.isHealthy, isTrue);
    });
  });
}

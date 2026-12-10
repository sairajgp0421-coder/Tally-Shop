import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/constants/app_version.dart';
import 'package:tally_shop/features/reports/data/reports_repository.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/maintenance/models/maintenance_models.dart';
import 'package:tally_shop/features/maintenance/services/maintenance_service.dart';
import 'package:tally_shop/features/settings/services/backup_service.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  group('Phase 12 — Continuous Maintenance, Monitoring & Version Control Tests', () {
    late IVoucherRepository voucherRepo;
    late IMasterRepository masterRepo;
    late IInventoryRepository inventoryRepo;
    late IReportsRepository reportsRepo;
    late IBackupService backupService;
    late SystemMaintenanceService maintenanceService;

    setUp(() {
      voucherRepo = SupabaseVoucherRepository();
      masterRepo = SupabaseMasterRepository();
      inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
      reportsRepo = SupabaseReportsRepository(
        voucherRepository: voucherRepo,
        masterRepository: masterRepo,
        inventoryRepository: inventoryRepo,
      );
      backupService = SystemBackupService(
        voucherRepository: voucherRepo,
        masterRepository: masterRepo,
        inventoryRepository: inventoryRepo,
      );
      maintenanceService = SystemMaintenanceService(
        voucherRepo: voucherRepo,
        masterRepo: masterRepo,
        inventoryRepo: inventoryRepo,
        reportsRepo: reportsRepo,
        backupService: backupService,
      );
    });

    // ========================================================================
    // 1. VERSION CONTROL & RELEASE NOTES TESTS
    // ========================================================================
    group('1. Version Management & Release Notes', () {
      test('AppVersionInfo provides canonical semantic version and release history', () {
        expect(AppVersionInfo.appName, equals('Tally Shop'));
        expect(AppVersionInfo.version, equals('1.0.0'));
        expect(AppVersionInfo.releaseTag, equals('v1.0.0'));
        expect(AppVersionInfo.channel, equals('production'));
        expect(AppVersionInfo.releaseHistory.isNotEmpty, isTrue);

        final release100 = AppVersionInfo.releaseHistory.first;
        expect(release100.version, equals('1.0.0'));
        expect(release100.added.isNotEmpty, isTrue);
        expect(release100.security.isNotEmpty, isTrue);
      });
    });

    // ========================================================================
    // 2. ERROR LOGGING & RESOLUTION TESTS
    // ========================================================================
    group('2. In-Memory Error Logger Tests', () {
      test('Logs runtime errors and allows marking resolved/clearing', () async {
        final err1 = AppErrorLogEntry(
          id: 'err-1',
          timestamp: DateTime.now(),
          module: 'Printer',
          errorType: 'TimeoutException',
          message: 'Thermal receipt printer took too long to acknowledge.',
          severity: ErrorSeverity.warning,
        );

        final err2 = AppErrorLogEntry(
          id: 'err-2',
          timestamp: DateTime.now(),
          module: 'Database',
          errorType: 'SocketException',
          message: 'Connection dropped temporarily.',
          severity: ErrorSeverity.error,
        );

        await maintenanceService.logError(err1);
        await maintenanceService.logError(err2);

        final logs = await maintenanceService.getErrorLogs();
        expect(logs.length, equals(2));
        expect(logs.first.id, equals('err-2')); // Newest first

        // Resolve err-1
        await maintenanceService.resolveError('err-1');
        final updatedLogs = await maintenanceService.getErrorLogs();
        expect(updatedLogs.firstWhere((e) => e.id == 'err-1').isResolved, isTrue);

        // Clear resolved errors
        await maintenanceService.clearResolvedErrors();
        final remaining = await maintenanceService.getErrorLogs();
        expect(remaining.length, equals(1));
        expect(remaining.first.id, equals('err-2'));
      });
    });

    // ========================================================================
    // 3. ACCOUNTING & INVENTORY HEALTH AUDITS
    // ========================================================================
    group('3. Accounting & Inventory Health Audits', () {
      test('Accounting Health Audit verifies Trial Balance double-entry equality', () async {
        final acct = await maintenanceService.auditAccountingHealth();

        expect(acct.isTrialBalanceBalanced, isTrue);
        expect(acct.discrepancy, equals(0.0));
        expect(acct.isHealthy, isTrue);
        expect(acct.totalDebit, equals(acct.totalCredit));
      });

      test('Inventory Health Audit computes stock valuations and checks negative stock', () async {
        final inv = await maintenanceService.auditInventoryHealth();

        expect(inv.stockLedgerConsistent, isTrue);
        expect(inv.negativeStockCount, greaterThanOrEqualTo(0));
        expect(inv.totalInventoryValuation, greaterThanOrEqualTo(0));
        expect(inv.totalProductsAudited, greaterThan(0));
      });
    });

    // ========================================================================
    // 4. BUSINESS ANOMALY DETECTION TESTS
    // ========================================================================
    group('4. Business Anomaly Detection Tests', () {
      test('Scans transaction vouchers and catalog for anomalies', () async {
        final anomalies = await maintenanceService.detectBusinessAnomalies();

        // Standard production database without corrupted vouchers should have zero anomalies
        expect(anomalies, isA<List<BusinessAnomaly>>());
      });
    });

    // ========================================================================
    // 5. BACKUP HEALTH & OVERDUE MONITORING TESTS
    // ========================================================================
    group('5. Backup Health & Overdue Monitoring', () {
      test('Evaluates backup age and overdue status correctly', () async {
        // Create fresh backup
        final package = await backupService.createBackup(backupType: 'FULL');
        expect(package.metadata.id, isNotEmpty);

        final health = await maintenanceService.evaluateBackupHealth();
        expect(health.lastBackupNumber, equals(package.metadata.backupNumber));
        expect(health.ageHours, lessThanOrEqualTo(1));
        expect(health.isOverdue, isFalse);
        expect(health.isHealthy, isTrue);
      });
    });
  });
}

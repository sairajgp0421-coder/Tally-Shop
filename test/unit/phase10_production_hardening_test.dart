import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/constants/voucher_types.dart';
import 'package:tally_shop/core/models/audit_models.dart';
import 'package:tally_shop/core/models/backup_models.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/auth/domain/user_profile.dart';
import 'package:tally_shop/features/auth/presentation/access_denied_page.dart';
import 'package:tally_shop/features/auth/presentation/login_page.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/settings/data/audit_repository.dart';
import 'package:tally_shop/features/settings/data/settings_repository.dart';
import 'package:tally_shop/features/settings/services/backup_service.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';
import 'package:tally_shop/routing/app_router.dart';

void main() {
  group('Phase 10 — Production Hardening, Security & Fault-Tolerance Tests', () {
    const String companyId = '00000000-0000-0000-0000-000000000001';
    const String fyId = '00000000-0000-0000-0000-000000000002';
    final DateTime now = DateTime.now();

    // ========================================================================
    // 1. SECURITY & ROLE AUTHORIZATION ENFORCEMENT
    // ========================================================================
    group('1. Security & Role Authorization Guards', () {
      test('Unauthenticated user is strictly routed to LoginPage', () {
        final widget = AppRouter.getPageForRoute('/dashboard', currentUser: null);
        expect(widget, isA<LoginPage>());

        final transWidget = AppRouter.getPageForRoute('/transactions', currentUser: null);
        expect(transWidget, isA<LoginPage>());

        final settingsWidget = AppRouter.getPageForRoute('/settings', currentUser: null);
        expect(settingsWidget, isA<LoginPage>());
      });

      test('Inactive user account is blocked from accessing any route', () {
        final inactiveUser = UserProfile(
          id: 'usr-inactive',
          companyId: companyId,
          fullName: 'Terminated Cashier',
          email: 'cashier@tallyshop.local',
          role: UserRole.staff,
          isActive: false,
          createdAt: now,
          updatedAt: now,
        );

        expect(inactiveUser.canAccessRoute('/dashboard'), isFalse);
        expect(inactiveUser.canAccessRoute('/transactions'), isFalse);
        expect(inactiveUser.canAccessRoute('/settings'), isFalse);

        final page = AppRouter.getPageForRoute('/dashboard', currentUser: inactiveUser);
        expect(page, isA<AccessDeniedPage>());
      });

      test('Staff role is barred from Accounting, GST, and System Settings', () {
        final staffUser = UserProfile(
          id: 'usr-staff-1',
          companyId: companyId,
          fullName: 'Counter Staff',
          email: 'staff@tallyshop.local',
          role: UserRole.staff,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        );

        // Staff CAN access operational pages
        expect(staffUser.canAccessRoute('/dashboard'), isTrue);
        expect(staffUser.canAccessRoute('/transactions'), isTrue);
        expect(staffUser.canAccessRoute('/inventory'), isTrue);
        expect(staffUser.canAccessRoute('/masters'), isTrue);
        expect(staffUser.canAccessRoute('/reports'), isTrue);

        // Staff CANNOT access accounting, gst, settings
        expect(staffUser.canAccessRoute('/accounting/trial-balance'), isFalse);
        expect(staffUser.canAccessRoute('/accounting/profit-loss'), isFalse);
        expect(staffUser.canAccessRoute('/gst'), isFalse);
        expect(staffUser.canAccessRoute('/settings'), isFalse);

        final restrictedPage = AppRouter.getPageForRoute('/settings', currentUser: staffUser);
        expect(restrictedPage, isA<AccessDeniedPage>());
      });

      test('Accountant role can view reports/accounting but cannot alter System Settings', () {
        final accountantUser = UserProfile(
          id: 'usr-acct-1',
          companyId: companyId,
          fullName: 'Lead Accountant',
          email: 'accounts@tallyshop.local',
          role: UserRole.accountant,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        );

        expect(accountantUser.canAccessRoute('/accounting/trial-balance'), isTrue);
        expect(accountantUser.canAccessRoute('/accounting/profit-loss'), isTrue);
        expect(accountantUser.canAccessRoute('/transactions'), isTrue);
        expect(accountantUser.canAccessRoute('/settings'), isFalse);

        final restrictedPage = AppRouter.getPageForRoute('/settings', currentUser: accountantUser);
        expect(restrictedPage, isA<AccessDeniedPage>());
      });

      test('Owner and Admin roles have full unrestricted system access', () {
        final ownerUser = UserProfile(
          id: 'usr-owner-1',
          companyId: companyId,
          fullName: 'Shop Owner',
          email: 'owner@tallyshop.local',
          role: UserRole.owner,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        );

        expect(ownerUser.canAccessRoute('/dashboard'), isTrue);
        expect(ownerUser.canAccessRoute('/accounting/trial-balance'), isTrue);
        expect(ownerUser.canAccessRoute('/settings'), isTrue);
        expect(ownerUser.canAccessRoute('/gst'), isTrue);
        expect(ownerUser.canAccessRoute('/inventory'), isTrue);
      });
    });

    // ========================================================================
    // 2. DOUBLE-ENTRY INTEGRITY & SAFE FAILURE GUARDS
    // ========================================================================
    group('2. Double-Entry Integrity & Safe Failure Guards', () {
      late IVoucherRepository voucherRepo;

      setUp(() {
        voucherRepo = SupabaseVoucherRepository();
      });

      test('Unbalanced voucher is strictly rejected by VoucherPostRequest.validate()', () {
        final unbalancedReq = VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'JOURNAL',
          voucherDate: now,
          narration: 'Corrupt voucher with unequal debits and credits',
          totalAmount: 1000.00,
          ledgerEntries: const [
            LedgerEntryInput(
              accountId: '00000000-0000-0000-0000-000000000201',
              debit: 1000.00,
              credit: 0.0,
            ),
            LedgerEntryInput(
              accountId: '00000000-0000-0000-0000-000000000202',
              debit: 0.0,
              credit: 850.00, // ₹150 discrepancy!
            ),
          ],
        );

        expect(unbalancedReq.isBalanced, isFalse);
        expect(
          () => unbalancedReq.validate(),
          throwsA(isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('Double-entry balance violation'),
          )),
        );

        // Repository must reject without posting
        expect(
          () => voucherRepo.postVoucher(unbalancedReq),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('Single-entry voucher (fewer than 2 legs) is strictly rejected', () {
        final singleLegReq = VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'RECEIPT',
          voucherDate: now,
          narration: 'Orphan single-legged debit entry',
          totalAmount: 500.00,
          ledgerEntries: const [
            LedgerEntryInput(
              accountId: '00000000-0000-0000-0000-000000000201',
              debit: 500.00,
              credit: 0.0,
            ),
          ],
        );

        expect(
          () => singleLegReq.validate(),
          throwsA(isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('Double-entry rule violation: Voucher must have at least 2 ledger entries'),
          )),
        );
      });

      test('Zero-amount or negative-amount voucher is rejected', () {
        final zeroAmountReq = VoucherPostRequest(
          companyId: companyId,
          financialYearId: fyId,
          voucherType: 'PAYMENT',
          voucherDate: now,
          narration: 'Zero amount voucher',
          totalAmount: 0.00,
          ledgerEntries: const [
            LedgerEntryInput(
              accountId: '00000000-0000-0000-0000-000000000201',
              debit: 0.00,
              credit: 0.00,
            ),
            LedgerEntryInput(
              accountId: '00000000-0000-0000-0000-000000000202',
              debit: 0.00,
              credit: 0.00,
            ),
          ],
        );

        expect(
          () => zeroAmountReq.validate(),
          throwsA(isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('Financial validity error'),
          )),
        );
      });

      test('Sequential voucher numbering generates collision-free numbers', () async {
        final no1 = await voucherRepo.getNextVoucherNumber(VoucherType.sale);
        final no2 = await voucherRepo.getNextVoucherNumber(VoucherType.purchase);
        final no3 = await voucherRepo.getNextVoucherNumber(VoucherType.receipt);

        expect(no1, startsWith('SAL-'));
        expect(no2, startsWith('PUR-'));
        expect(no3, startsWith('REC-'));
        expect(no1 != no2, isTrue);
      });
    });

    // ========================================================================
    // 3. BACKUP, RESTORE & CRYPTOGRAPHIC TAMPER REJECTION DRILL
    // ========================================================================
    group('3. Backup, Restore & Cryptographic Tamper Rejection Drill', () {
      late SystemBackupService backupService;
      late IVoucherRepository voucherRepo;
      late IInventoryRepository inventoryRepo;
      late IMasterRepository masterRepo;
      late ISettingsRepository settingsRepo;
      late IAuditRepository auditRepo;

      setUp(() {
        voucherRepo = SupabaseVoucherRepository();
        inventoryRepo = SupabaseInventoryRepository();
        masterRepo = SupabaseMasterRepository();
        settingsRepo = SupabaseSettingsRepository();
        auditRepo = SupabaseAuditRepository();

        backupService = SystemBackupService(
          voucherRepository: voucherRepo,
          inventoryRepository: inventoryRepo,
          masterRepository: masterRepo,
          settingsRepository: settingsRepo,
          auditRepository: auditRepo,
        );
      });

      test('System Backup creates valid package with matching SHA-256 checksum and metadata', () async {
        final package = await backupService.createBackup(
          backupType: 'FULL',
          createdByName: 'Shop Owner Administrator',
        );

        expect(package.metadata.id, startsWith('bck-'));
        expect(package.metadata.backupNumber, startsWith('BCK-'));
        expect(package.metadata.status, equals('SUCCESS'));
        expect(package.metadata.checksum.length, equals(64)); // 256-bit hex
        expect(package.metadata.recordCounts['vouchers'], greaterThanOrEqualTo(0));
        expect(package.metadata.recordCounts['products'], greaterThanOrEqualTo(0));

        // Re-calculate checksum on raw data payload
        final payloadJson = jsonEncode(package.data);
        final computedSha = sha256.convert(utf8.encode(payloadJson)).toString();
        expect(computedSha, equals(package.metadata.checksum));
      });

      test('Restore succeeds on untampered backup package with safety auto-backup creation', () async {
        final package = await backupService.createBackup(backupType: 'FULL');
        final initialHistoryCount = (await backupService.getBackupHistory()).length;

        // Execute restore
        await backupService.restoreBackup(package, adminConfirmedBy: 'Master Admin');

        // History must record the automatic pre-restore safety backup
        final updatedHistory = await backupService.getBackupHistory();
        expect(updatedHistory.length, greaterThan(initialHistoryCount));
        expect(updatedHistory.any((b) => b.backupType == 'SAFETY_PRE_RESTORE'), isTrue);

        // Audit log must reflect restore event
        final logs = await auditRepo.getAuditLogs(const AuditFilterParams(module: 'System'));
        expect(logs.any((l) => l.action == 'RESTORE_BACKUP'), isTrue);
      });

      test('Cryptographic Tamper Drill: Restore is strictly rejected if backup payload is altered', () async {
        final package = await backupService.createBackup(backupType: 'FULL');

        // Tamper with data: inject malicious or corrupted voucher record into payload
        final tamperedData = Map<String, dynamic>.from(package.data);
        tamperedData['tampered_field'] = 'INJECTED_UNAUTHORIZED_DATA_PAYLOAD';

        final tamperedPackage = BackupPackage(
          metadata: package.metadata, // Original checksum preserved
          data: tamperedData,          // Modified payload!
        );

        // System must detect SHA-256 hash mismatch and abort restore immediately
        expect(
          () => backupService.restoreBackup(tamperedPackage, adminConfirmedBy: 'Admin'),
          throwsA(isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Backup Integrity Check Failed: SHA-256 Checksum mismatch'),
          )),
        );
      });

      test('System Diagnostics reports overall system health and integrity', () async {
        final diagnostics = await backupService.runSystemDiagnostics();

        expect(diagnostics.isHealthy, isTrue);
        expect(diagnostics.databaseStatus, anyOf(equals('CONNECTED'), equals('OFFLINE_LOCAL')));
        expect(diagnostics.authStatus, equals('HEALTHY'));
        expect(diagnostics.rlsStatus, equals('ACTIVE'));
        expect(diagnostics.unbalancedVouchers, equals(0));
        expect(diagnostics.duplicateVouchers, equals(0));
        expect(diagnostics.orphanRecords, equals(0));
      });
    });
  });
}

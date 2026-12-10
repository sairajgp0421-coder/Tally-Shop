import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/migration/models/migration_models.dart';
import 'package:tally_shop/features/migration/services/csv_parser_service.dart';
import 'package:tally_shop/features/migration/services/data_migration_service.dart';
import 'package:tally_shop/features/settings/data/audit_repository.dart';
import 'package:tally_shop/features/settings/services/backup_service.dart';

void main() {
  group('Phase 11 — Real Shop Data Migration & Go-Live Subsystem Tests', () {
    late IMasterRepository masterRepo;
    late IInventoryRepository inventoryRepo;
    late IAuditRepository auditRepo;
    late IBackupService backupService;
    late SystemDataMigrationService migrationService;

    setUp(() {
      masterRepo = SupabaseMasterRepository();
      inventoryRepo = SupabaseInventoryRepository();
      auditRepo = SupabaseAuditRepository();
      backupService = SystemBackupService(
        masterRepository: masterRepo,
        inventoryRepository: inventoryRepo,
        auditRepository: auditRepo,
      );
      migrationService = SystemDataMigrationService(
        masterRepo: masterRepo,
        inventoryRepo: inventoryRepo,
        auditRepo: auditRepo,
        backupService: backupService,
      );
    });

    // ========================================================================
    // 1. SPREADSHEET (CSV & TSV) PARSER TESTS
    // ========================================================================
    group('1. CsvParserService Tests', () {
      test('Parses standard comma-separated CSV with headers and quoted fields', () {
        const csv = 'Product Name,Category,Selling Price\n'
            '"Basmati Rice, Royal 25kg",Grains,2200.00\n'
            'Sunflower Oil 1L,Oils,145.00';

        final parsed = CsvParserService.parse(csv);
        expect(parsed.headers, equals(['Product Name', 'Category', 'Selling Price']));
        expect(parsed.rowCount, equals(2));
        expect(parsed.rows[0][0], equals('Basmati Rice, Royal 25kg'));
        expect(parsed.rows[0][2], equals('2200.00'));
        expect(parsed.rows[1][0], equals('Sunflower Oil 1L'));
      });

      test('Parses tab-separated TSV (copied directly from Excel/Sheets)', () {
        const tsv = 'Customer Name\tPhone\tCredit Limit\n'
            'Ramesh Supermarket\t9876543210\t50000\n'
            'Pooja Departmental\t9823012345\t25000';

        final parsed = CsvParserService.parse(tsv);
        expect(parsed.detectedDelimiter, equals('\t'));
        expect(parsed.rowCount, equals(2));
        expect(parsed.rows[0][0], equals('Ramesh Supermarket'));
        expect(parsed.rows[1][1], equals('9823012345'));
      });

      test('Generates complete, valid sample templates for all entity types', () {
        for (final type in MigrationEntityType.values) {
          final template = CsvParserService.getTemplateCsv(type);
          expect(template.isNotEmpty, isTrue);
          final parsed = CsvParserService.parse(template);
          expect(parsed.rowCount, greaterThanOrEqualTo(1));
          expect(parsed.headers.isNotEmpty, isTrue);
        }
      });
    });

    // ========================================================================
    // 2. COLUMN AUTO-MAPPING TESTS
    // ========================================================================
    group('2. Column Auto-Mapping & Aliases Tests', () {
      test('Auto-detects common column aliases for products', () {
        final headers = ['Item Name', 'Item Group', 'Sale Rate', 'Cost Price', 'Opening Qty'];
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.products, headers);

        expect(mappings[0].targetFieldKey, equals('name'));
        expect(mappings[1].targetFieldKey, equals('category'));
        expect(mappings[2].targetFieldKey, equals('sellingPrice'));
        expect(mappings[3].targetFieldKey, equals('purchasePrice'));
        expect(mappings[4].targetFieldKey, equals('openingQuantity'));
      });

      test('Auto-detects common column aliases for opening balances', () {
        final headers = ['Particulars', 'Code', 'DR Amount', 'CR Amount'];
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.openingBalances, headers);

        expect(mappings[0].targetFieldKey, equals('accountName'));
        expect(mappings[1].targetFieldKey, equals('accountCode'));
        expect(mappings[2].targetFieldKey, equals('debit'));
        expect(mappings[3].targetFieldKey, equals('credit'));
      });
    });

    // ========================================================================
    // 3. VALIDATION & DUPLICATE PROTECTION TESTS
    // ========================================================================
    group('3. Import Validation & Protection Tests', () {
      test('Detects missing required fields and negative price entries', () async {
        const invalidCsv = 'Product Name,Selling Price,Purchase Price\n'
            ',2200.00,1850.00\n' // Missing name!
            'Valid Item,-50.00,40.00'; // Negative price!

        final parsed = CsvParserService.parse(invalidCsv);
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.products, parsed.headers);

        final preview = await migrationService.validateAndPreview(
          type: MigrationEntityType.products,
          spreadsheet: parsed,
          mappings: mappings,
        );

        expect(preview.totalRows, equals(2));
        expect(preview.invalidRows, equals(2));
        expect(preview.validRows, equals(0));
        expect(preview.issues.length, greaterThanOrEqualTo(2));
        expect(preview.issues.any((i) => i.message.contains('Required field')), isTrue);
        expect(preview.issues.any((i) => i.message.contains('cannot be negative')), isTrue);
      });

      test('Detects duplicate records within the imported batch', () async {
        const dupCsv = 'Category Name,Description\n'
            'Spices,Dry organic spices\n'
            'Pulses,Daal and legumes\n'
            'Spices,Duplicate entry of spices'; // Duplicate name!

        final parsed = CsvParserService.parse(dupCsv);
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.categories, parsed.headers);

        final preview = await migrationService.validateAndPreview(
          type: MigrationEntityType.categories,
          spreadsheet: parsed,
          mappings: mappings,
        );

        expect(preview.totalRows, equals(3));
        expect(preview.duplicateRows, equals(1));
        expect(preview.invalidRows, equals(1));
        expect(preview.issues.any((i) => i.message.contains('Duplicate record "spices"')), isTrue);
      });
    });

    // ========================================================================
    // 4. DOUBLE-ENTRY OPENING BALANCE EQUILIBRIUM DRILL
    // ========================================================================
    group('4. Double-Entry Opening Balances Equilibrium Drill', () {
      test('Unbalanced opening balance spreadsheet strictly fails validation and commit', () async {
        const unbalancedCsv = 'Account Name,Debit,Credit\n'
            'Cash in Hand,15000,0\n'
            'HDFC Current Account,50000,0\n'
            'Owner Capital Account,0,60000'; // ₹5,000 discrepancy! (DR 65,000 vs CR 60,000)

        final parsed = CsvParserService.parse(unbalancedCsv);
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.openingBalances, parsed.headers);

        final preview = await migrationService.validateAndPreview(
          type: MigrationEntityType.openingBalances,
          spreadsheet: parsed,
          mappings: mappings,
        );

        expect(preview.issues.any((i) => i.message.contains('Double-entry rule violation')), isTrue);
        expect(preview.issues.any((i) => i.message.contains('Discrepancy of ₹5000.00')), isTrue);

        // Attempting to commit unbalanced opening balances throws StateError
        expect(
          () => migrationService.commitImport(
            type: MigrationEntityType.openingBalances,
            preview: preview,
            adminConfirmedBy: 'Admin',
          ),
          throwsA(isA<StateError>()),
        );
      });

      test('Balanced opening balance spreadsheet validates and commits cleanly', () async {
        const balancedCsv = 'Account Name,Debit,Credit\n'
            'Cash in Hand,15000,0\n'
            'HDFC Current Account,50000,0\n'
            'Owner Capital Account,0,65000'; // Perfectly balanced! (DR 65,000 == CR 65,000)

        final parsed = CsvParserService.parse(balancedCsv);
        final mappings = migrationService.autoDetectMappings(MigrationEntityType.openingBalances, parsed.headers);

        final preview = await migrationService.validateAndPreview(
          type: MigrationEntityType.openingBalances,
          spreadsheet: parsed,
          mappings: mappings,
        );

        expect(preview.hasErrors, isFalse);
        expect(preview.validRows, equals(3));
        expect(preview.invalidRows, equals(0));

        final result = await migrationService.commitImport(
          type: MigrationEntityType.openingBalances,
          preview: preview,
          adminConfirmedBy: 'Shop Owner',
        );

        expect(result.status, equals('COMMITTED'));
        expect(result.recordsCommitted, equals(3));
      });
    });

    // ========================================================================
    // 5. DATA RECONCILIATION & GO-LIVE CUTOVER READINESS
    // ========================================================================
    group('5. Reconciliation & Go-Live Cutover Readiness', () {
      test('Reconciliation compares old legacy records against live software balances', () async {
        final recon = await migrationService.calculateReconciliation({
          'cash': 15000.0,
          'bank': 0.0,
        });

        expect(recon.length, greaterThanOrEqualTo(5));
        final cashItem = recon.firstWhere((r) => r.area == 'Cash in Hand');
        expect(cashItem.isBalanced, isTrue);
        expect(cashItem.status, equals(ReconciliationStatus.matched));
      });

      test('Go-Live cutover plan tracks mandatory checklist and backup presence', () async {
        final plan = await migrationService.getGoLivePlan();

        expect(plan.checklist.isNotEmpty, isTrue);
        expect(plan.checklist.any((i) => i.id == 'chk_backup'), isTrue);
        expect(plan.checklist.any((i) => i.id == 'chk_opening_bal'), isTrue);

        // Update item
        final updatedPlan = await migrationService.updateChecklistItem('chk_opening_bal', true);
        final updatedItem = updatedPlan.checklist.firstWhere((i) => i.id == 'chk_opening_bal');
        expect(updatedItem.isCompleted, isTrue);
      });
    });
  });
}

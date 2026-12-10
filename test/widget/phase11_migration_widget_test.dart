import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/features/migration/presentation/data_migration_hub_page.dart';

void main() {
  group('Phase 11 — Data Migration Hub Page Widget Tests', () {
    testWidgets('DataMigrationHubPage renders title, all 5 tabs and entity chips', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: DataMigrationHubPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Title
      expect(find.text('Real Shop Data Migration & Go-Live Hub'), findsOneWidget);

      // All 5 tabs
      expect(find.byType(Tab), findsNWidgets(5));
      expect(find.widgetWithText(Tab, 'Import Wizard'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Opening Balances'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Data Reconciliation'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Parallel Verification'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Go-Live Cutover'), findsOneWidget);

      // Entity choice chips in Tab 1
      expect(find.text('Products'), findsOneWidget);
      expect(find.text('Customers'), findsOneWidget);
      expect(find.text('Suppliers'), findsOneWidget);
      expect(find.text('Accounts'), findsOneWidget);

      // Action buttons
      expect(find.text('Validate & Preview'), findsOneWidget);
      expect(find.text('Sample Template'), findsOneWidget);
    });

    testWidgets('Navigating to Opening Balances tab renders Double-Entry meter', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: DataMigrationHubPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap Opening Balances tab
      final tabFinder = find.widgetWithText(Tab, 'Opening Balances');
      await tester.ensureVisible(tabFinder);
      await tester.tap(tabFinder);
      await tester.pumpAndSettle();

      expect(find.text('Opening Financial Position & Double-Entry Equilibrium'), findsOneWidget);
      expect(find.text('Total Opening Debit'), findsOneWidget);
      expect(find.text('Total Opening Credit'), findsOneWidget);
      expect(find.text('₹0.00 (Balanced)'), findsOneWidget);
    });

    testWidgets('Navigating to Go-Live Cutover tab renders readiness banner and checklist', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: DataMigrationHubPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap Go-Live Cutover tab
      final tabFinder = find.widgetWithText(Tab, 'Go-Live Cutover');
      await tester.ensureVisible(tabFinder);
      await tester.tap(tabFinder);
      await tester.pumpAndSettle();

      expect(find.text('Mandatory Pre-Cutover Checklist'), findsOneWidget);
      expect(find.text('Pre-Cutover Full Database Backup'), findsOneWidget);
      expect(find.text('Opening Balances Reconciled (Debit = Credit)'), findsOneWidget);
      expect(find.text('Disaster Recovery Standard Operating Procedure (SOP)'), findsOneWidget);
    });
  });
}

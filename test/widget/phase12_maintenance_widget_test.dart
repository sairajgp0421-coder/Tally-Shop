import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/features/maintenance/presentation/maintenance_dashboard_page.dart';

void main() {
  group('Phase 12 — Maintenance & Monitoring Hub Widget Tests', () {
    testWidgets('MaintenanceDashboardPage renders title, refresh action, and all 5 tabs', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MaintenanceDashboardPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Title & Subtitle
      expect(find.text('Continuous Maintenance & System Monitoring Hub'), findsOneWidget);
      expect(find.text('Refresh Audit'), findsOneWidget);

      // All 5 tabs
      expect(find.byType(Tab), findsNWidgets(5));
      expect(find.widgetWithText(Tab, 'System & Health'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Diagnostics Audit'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Business Anomalies'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Error Log'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Release Notes & SOP'), findsOneWidget);

      // Verify System & Health contents (Tab 0)
      expect(find.text('Tally Shop — Production Release v1.0.0'), findsOneWidget);
      expect(find.text('PRODUCTION LIVE'), findsOneWidget);
      expect(find.text('Accounting Health'), findsWidgets);
      expect(find.text('Inventory Health'), findsWidgets);
      expect(find.text('Backup Status'), findsWidgets);
    });

    testWidgets('Switching tabs to Release Notes & SOP renders changelog & SOP references', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MaintenanceDashboardPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap on Tab 4: "Release Notes & SOP"
      final releaseNotesTab = find.widgetWithText(Tab, 'Release Notes & SOP');
      expect(releaseNotesTab, findsOneWidget);
      await tester.tap(releaseNotesTab);
      await tester.pumpAndSettle();

      // Verify release notes info rendered
      expect(find.text('Safe Bug-Fix & Maintenance Workflow (SOP)'), findsOneWidget);
      expect(find.text('Release History & Changelog'), findsOneWidget);
      expect(find.text('Version 1.0.0 (v1.0.0)'), findsOneWidget);
    });

    testWidgets('Switching tabs to Business Anomalies and Error Log renders expected layout', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MaintenanceDashboardPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap Business Anomalies
      final anomalyTab = find.widgetWithText(Tab, 'Business Anomalies');
      await tester.tap(anomalyTab);
      await tester.pumpAndSettle();

      expect(find.text('Business Anomaly Warnings (Owner Investigation Panel)'), findsOneWidget);

      // Tap Error Log
      final errorLogTab = find.widgetWithText(Tab, 'Error Log');
      await tester.tap(errorLogTab);
      await tester.pumpAndSettle();

      expect(find.text('Application Error Log Register'), findsOneWidget);
    });
  });
}

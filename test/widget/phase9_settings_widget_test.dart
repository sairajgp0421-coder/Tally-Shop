import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/features/settings/presentation/settings_view.dart';

void main() {
  Widget createWidgetUnderTest() {
    return const ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: SettingsView(),
        ),
      ),
    );
  }

  testWidgets('SettingsView renders title and all 8 configuration tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Verify Title and Subtitle
    expect(find.text('SYSTEM SETTINGS & PRODUCTION CONTROL'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Verify 8 Tabs
    expect(find.text('Company Profile'), findsOneWidget);
    expect(find.text('Financial Year'), findsOneWidget);
    expect(find.text('Accounting Policies'), findsOneWidget);
    expect(find.text('Inventory Policies'), findsOneWidget);
    expect(find.text('Invoice & Numbering'), findsOneWidget);
    expect(find.text('Audit Trail'), findsOneWidget);
    expect(find.text('Backup & Restore'), findsOneWidget);
    expect(find.text('System Health'), findsOneWidget);

    // Verify Initial Company Profile Content
    expect(find.text('BUSINESS & LEGAL IDENTITY'), findsOneWidget);
    expect(find.text('Save Company Profile'), findsOneWidget);
  });

  testWidgets('SettingsView navigates to Audit Trail tab and displays audit banner', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Tap on Audit Trail Tab
    final auditTab = find.text('Audit Trail');
    expect(auditTab, findsOneWidget);
    await tester.ensureVisible(auditTab);
    await tester.pumpAndSettle();
    await tester.tap(auditTab);
    await tester.pumpAndSettle();

    // Verify Audit Trail banner
    expect(find.textContaining('IMMUTABLE COMPLIANCE AUDIT TRAIL'), findsOneWidget);
    expect(find.text('TRIGGER ACTIVE'), findsOneWidget);
  });

  testWidgets('SettingsView navigates to Backup & Restore tab and displays backup actions', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Tap on Backup & Restore Tab
    final backupTab = find.text('Backup & Restore');
    expect(backupTab, findsOneWidget);
    await tester.ensureVisible(backupTab);
    await tester.pumpAndSettle();
    await tester.tap(backupTab);
    await tester.pumpAndSettle();

    // Verify Backup & Restore section
    expect(find.text('DATABASE SNAPSHOT & DISASTER RECOVERY'), findsOneWidget);
    expect(find.text('Create Instant Backup'), findsOneWidget);
    expect(find.text('Restore from Backup'), findsOneWidget);
  });

  testWidgets('SettingsView navigates to System Health tab and shows diagnostics metrics', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Tap on System Health Tab
    final healthTab = find.text('System Health');
    expect(healthTab, findsOneWidget);
    await tester.ensureVisible(healthTab);
    await tester.pumpAndSettle();
    await tester.tap(healthTab);
    await tester.pumpAndSettle();

    // Verify System Health metrics
    expect(find.text('SYSTEM HEALTH & INTEGRITY DIAGNOSTICS'), findsOneWidget);
    expect(find.text('Double-Entry Accounting'), findsOneWidget);
    expect(find.text('Inventory Balancing'), findsOneWidget);
    expect(find.text('Document Numbering'), findsOneWidget);
    expect(find.text('Run Full Diagnostics'), findsOneWidget);
  });
}

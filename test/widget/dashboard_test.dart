import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/theme/app_theme.dart';
import 'package:tally_shop/features/dashboard/presentation/dashboard_page.dart';

void main() {
  group('Phase 7 — Dashboard & Business Analytics UI Widget Tests', () {
    testWidgets('DashboardPage renders header, KPI cards, liquidity strip, and quick actions', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: DashboardPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. Header Strip
      expect(find.text('BUSINESS PERFORMANCE DASHBOARD'), findsWidgets);
      expect(find.text('FY 2026–27'), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);

      // 2. Quick Actions
      expect(find.text('Quick Actions:'), findsOneWidget);
      expect(find.text('+ Sales (F8)'), findsOneWidget);
      expect(find.text('+ Purchase (F9)'), findsOneWidget);
      expect(find.text('+ Receipt (F6)'), findsOneWidget);
      expect(find.text('+ Payment (F5)'), findsOneWidget);
      expect(find.text('Stock Adjustment (Alt+F7)'), findsOneWidget);

      // 3. Primary KPI Metrics
      expect(find.text('SALES (TURNOVER)'), findsOneWidget);
      expect(find.text('PURCHASES'), findsOneWidget);
      expect(find.text('CUSTOMER RECEIVABLES'), findsOneWidget);
      expect(find.text('SUPPLIER PAYABLES'), findsOneWidget);

      // 4. Liquidity Strip
      expect(find.text('LIQUID ASSETS & CASH FLOW POSITION (LEDGER):'), findsOneWidget);
      expect(find.textContaining('Cash in Hand:'), findsOneWidget);
      expect(find.textContaining('Bank Accounts:'), findsOneWidget);
      expect(find.textContaining('Total Liquid:'), findsOneWidget);

      // 5. Operations Snapshot & Trends
      expect(find.text("TODAY'S OPERATIONS SNAPSHOT"), findsOneWidget);
      expect(find.text('SALES VS PURCHASE ACTIVITY'), findsOneWidget);

      // 6. Inventory & Top Products
      expect(find.text('TOP SELLING PRODUCTS (BY SALES VALUE)'), findsOneWidget);
      expect(find.text('STOCK HEALTH & ALERTS'), findsOneWidget);

      // 7. Receivables & Payables
      expect(find.text('CUSTOMER RECEIVABLES (SUNDRY DEBTORS)'), findsOneWidget);
      expect(find.text('SUPPLIER PAYABLES (SUNDRY CREDITORS)'), findsOneWidget);

      // 8. Recent Transactions
      expect(find.text('RECENT POSTED TRANSACTIONS'), findsOneWidget);
    });

    testWidgets('DashboardPage Quick Action triggers navigation callback', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      String? navigatedRoute;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: DashboardPage(
                onNavigate: (route) {
                  navigatedRoute = route;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap on + Sales (F8)
      await tester.tap(find.text('+ Sales (F8)'));
      await tester.pumpAndSettle();

      expect(navigatedRoute, '/transactions/sales');
    });
  });
}

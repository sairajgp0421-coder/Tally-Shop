import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/report_models.dart';
import 'package:tally_shop/features/accounting/presentation/trial_balance_page.dart';
import 'package:tally_shop/features/accounting/presentation/profit_loss_page.dart';
import 'package:tally_shop/features/accounting/presentation/balance_sheet_page.dart';
import 'package:tally_shop/features/reports/presentation/reports_hub_page.dart';
import 'package:tally_shop/features/reports/providers/reports_provider.dart';

void main() {
  group('Phase 8 — Financial Reports UI Widget Tests', () {
    testWidgets('TrialBalancePage renders header, balancing badge, and table', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final dummyReport = TrialBalanceReport(
        rows: const [
          TrialBalanceRow(
            accountId: 'acc-1',
            accountName: 'Cash in Hand',
            groupName: 'Cash',
            groupNature: 'ASSET',
            closingDebit: 15000.0,
          ),
          TrialBalanceRow(
            accountId: 'acc-2',
            accountName: 'Owner Capital',
            groupName: 'Equity',
            groupNature: 'EQUITY',
            closingCredit: 15000.0,
          ),
        ],
        totalOpeningDebit: 0,
        totalOpeningCredit: 0,
        totalPeriodDebit: 15000.0,
        totalPeriodCredit: 15000.0,
        totalClosingDebit: 15000.0,
        totalClosingCredit: 15000.0,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trialBalanceProvider.overrideWith((ref, arg) async => dummyReport),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: TrialBalancePage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('TRIAL BALANCE'), findsOneWidget);
      expect(find.text('Cash in Hand'), findsOneWidget);
      expect(find.text('Owner Capital'), findsOneWidget);
      expect(find.textContaining('BOOKS RECONCILED'), findsOneWidget);
      expect(find.text('Print / PDF'), findsOneWidget);
    });

    testWidgets('ProfitLossPage renders Trading account and Net profit cards', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const dummyPnl = ProfitAndLossReport(
        sales: 100000.0,
        purchases: 60000.0,
        openingStock: 0.0,
        closingStock: 10000.0,
        cogs: 50000.0,
        grossProfit: 50000.0,
        indirectExpenses: 15000.0,
        netProfit: 35000.0,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profitAndLossProvider.overrideWith((ref, arg) async => dummyPnl),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ProfitLossPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('PROFIT & LOSS STATEMENT'), findsOneWidget);
      expect(find.text('I. TRADING ACCOUNT (GROSS MARGIN)'), findsOneWidget);
      expect(find.text('II. OPERATING EXPENSES & NET PROFIT'), findsOneWidget);
      expect(find.text('Print / PDF'), findsOneWidget);
    });

    testWidgets('BalanceSheetPage renders Assets and Liabilities columns', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const dummyBs = BalanceSheetReport(
        cash: 25000.0,
        bank: 50000.0,
        receivables: 25000.0,
        inventory: 20000.0,
        totalAssets: 120000.0,
        payables: 20000.0,
        capital: 80000.0,
        retainedEarnings: 20000.0,
        totalLiabilities: 120000.0,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            balanceSheetProvider.overrideWith((ref, arg) async => dummyBs),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: BalanceSheetPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('BALANCE SHEET'), findsOneWidget);
      expect(find.text('ASSETS'), findsOneWidget);
      expect(find.text('LIABILITIES & CAPITAL'), findsOneWidget);
      expect(find.textContaining('ACCOUNTING EQUATION BALANCED'), findsOneWidget);
    });

    testWidgets('ReportsHubPage renders tab bar with registers, parties, and inventory tabs', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ReportsHubPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('BUSINESS REPORTING & REGISTERS HUB'), findsOneWidget);
      expect(find.text('VOUCHER REGISTERS'), findsOneWidget);
      expect(find.text('PARTY OUTSTANDING'), findsOneWidget);
      expect(find.text('INVENTORY VALUATION'), findsOneWidget);
    });
  });
}

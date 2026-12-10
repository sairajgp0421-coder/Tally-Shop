import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/constants/voucher_types.dart';
import 'package:tally_shop/core/theme/app_theme.dart';
import 'package:tally_shop/features/transactions/presentation/day_book_page.dart';
import 'package:tally_shop/features/transactions/presentation/transactions_hub_page.dart';
import 'package:tally_shop/features/transactions/presentation/voucher_entry_page.dart';

Widget createTestApp(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('Phase 5 — Transactions & Central Accounting UI Tests', () {
    testWidgets('TransactionsHubPage displays KPIs, filters, and transaction table', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createTestApp(const TransactionsHubPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. Verify Page Titles and Breadcrumbs
      expect(find.text('Transactions Central Register'), findsOneWidget);

      // 2. Verify KPI Cards
      expect(find.text('Total Sales'), findsOneWidget);
      expect(find.text('Total Purchases'), findsOneWidget);
      expect(find.text('Receipts Collected'), findsOneWidget);
      expect(find.text('Payments Made'), findsOneWidget);

      // 3. Verify Filter Chips
      expect(find.text('All Vouchers'), findsOneWidget);
      expect(find.text('SAL (F8)'), findsOneWidget);
      expect(find.text('PUR (F9)'), findsOneWidget);

      // 4. Verify Table Headers
      expect(find.text('Voucher #'), findsOneWidget);
      expect(find.text('Party / Contact'), findsOneWidget);
      expect(find.text('Total Amount'), findsOneWidget);
    });

    testWidgets('VoucherEntryPage renders live double-entry balancing strip and items', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createTestApp(const VoucherEntryPage(initialType: VoucherType.sale)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. Header & Title
      expect(find.text('Sales Voucher (F8)'), findsWidgets);
      expect(find.text('VOUCHER NUMBER'), findsOneWidget);
      expect(find.text('VOUCHER DATE'), findsOneWidget);

      // 2. Line Items Table Header
      expect(find.text('INVOICE LINE ITEMS (TRANSACTION-DRIVEN STOCK)'), findsOneWidget);
      expect(find.text('Add Item Row'), findsOneWidget);

      // 3. Live Double-Entry Balancing Strip
      expect(find.textContaining('Total Debit:'), findsOneWidget);
      expect(find.textContaining('Total Credit:'), findsOneWidget);
      expect(find.text('Post Voucher (Ctrl+S)'), findsOneWidget);
    });

    testWidgets('DayBookPage displays daily vouchers and reconciliation banner', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createTestApp(const DayBookPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 1. Title & Header
      expect(find.textContaining('Day Book'), findsWidgets);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Pick Date'), findsOneWidget);

      // 2. Daily Balancing Reconciliation Strip
      expect(find.text('Day Book Balancing Reconciliation:'), findsOneWidget);
      expect(find.textContaining('Total Debit:'), findsOneWidget);
      expect(find.textContaining('Total Credit:'), findsOneWidget);
    });
  });
}

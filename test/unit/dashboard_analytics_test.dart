import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/dashboard_analytics.dart';
import 'package:tally_shop/features/dashboard/data/dashboard_repository.dart';

void main() {
  group('Phase 7 — Dashboard Analytics & Periods Tests', () {
    test('DashboardPeriod calculations return valid date intervals', () {
      final refDate = DateTime(2026, 9, 5); // 5 Sep 2026

      // Today
      final todayRange = DashboardPeriod.today.getDateRange(refDate);
      expect(todayRange.start, DateTime(2026, 9, 5));
      expect(todayRange.end, DateTime(2026, 9, 5));

      // Yesterday
      final yestRange = DashboardPeriod.yesterday.getDateRange(refDate);
      expect(yestRange.start, DateTime(2026, 9, 4));
      expect(yestRange.end, DateTime(2026, 9, 4));

      // This Month
      final monthRange = DashboardPeriod.thisMonth.getDateRange(refDate);
      expect(monthRange.start, DateTime(2026, 9, 1));
      expect(monthRange.end, DateTime(2026, 9, 5));

      // Indian Financial Year (starts April 1)
      final fyRange = DashboardPeriod.thisFinancialYear.getDateRange(refDate);
      expect(fyRange.start, DateTime(2026, 4, 1));
      expect(fyRange.end, DateTime(2027, 3, 31));
    });

    test('DashboardFinancialSummary model serializes from JSON correctly', () {
      final json = {
        'sales': 125000.50,
        'purchases': 82000.00,
        'receipts': 65000.00,
        'payments': 45000.00,
        'expenses': 8500.00,
        'receivables': 24000.00,
        'payables': 18000.00,
        'cash_balance': 15200.00,
        'bank_balance': 48500.00,
        'total_liquid': 63700.00,
        'stock_value': 95000.00,
        'low_stock_count': 3,
        'out_of_stock_count': 1,
      };

      final summary = DashboardFinancialSummary.fromJson(json);

      expect(summary.sales, 125000.50);
      expect(summary.purchases, 82000.00);
      expect(summary.receipts, 65000.00);
      expect(summary.payments, 45000.00);
      expect(summary.expenses, 8500.00);
      expect(summary.receivables, 24000.00);
      expect(summary.payables, 18000.00);
      expect(summary.cashBalance, 15200.00);
      expect(summary.bankBalance, 48500.00);
      expect(summary.totalLiquid, 63700.00);
      expect(summary.stockValue, 95000.00);
      expect(summary.lowStockCount, 3);
      expect(summary.outOfStockCount, 1);
    });

    test('SalesVsPurchaseTrendPoint model serializes from JSON correctly', () {
      final json = {
        'point_date': '2026-09-01T00:00:00.000',
        'label': '01-Sep',
        'sales_amount': 15000.0,
        'purchase_amount': 12000.0,
      };

      final point = SalesVsPurchaseTrendPoint.fromJson(json);
      expect(point.label, '01-Sep');
      expect(point.salesAmount, 15000.0);
      expect(point.purchaseAmount, 12000.0);
    });

    test('TopSellingProduct model parses correctly', () {
      final json = {
        'product_id': 'prod-001',
        'product_name': 'Ratlami Sev 500g',
        'sku': 'NAM-001',
        'quantity_sold': 45.0,
        'sales_value': 6750.0,
        'unit_name': 'PAC',
      };

      final top = TopSellingProduct.fromJson(json);
      expect(top.productId, 'prod-001');
      expect(top.productName, 'Ratlami Sev 500g');
      expect(top.sku, 'NAM-001');
      expect(top.quantitySold, 45.0);
      expect(top.salesValue, 6750.0);
      expect(top.unitName, 'PAC');
    });
  });

  group('Phase 7 — SupabaseDashboardRepository Local / Prepared Mode Tests', () {
    late IDashboardRepository repo;

    setUp(() {
      repo = SupabaseDashboardRepository();
    });

    test('getFinancialSummary loads telemetry metrics', () async {
      final summary = await repo.getFinancialSummary(DashboardPeriod.thisFinancialYear);

      expect(summary, isNotNull);
      expect(summary.totalLiquid, summary.cashBalance + summary.bankBalance);
      expect(summary.stockValue, greaterThanOrEqualTo(0.0));
      expect(summary.lowStockCount, greaterThanOrEqualTo(0));
      expect(summary.outOfStockCount, greaterThanOrEqualTo(0));
    });

    test('getSalesVsPurchaseTrend returns trend points across the period', () async {
      final trend = await repo.getSalesVsPurchaseTrend(DashboardPeriod.thisMonth);

      expect(trend, isA<List<SalesVsPurchaseTrendPoint>>());
      expect(trend.isNotEmpty, isTrue);
      for (final p in trend) {
        expect(p.salesAmount, greaterThanOrEqualTo(0.0));
        expect(p.purchaseAmount, greaterThanOrEqualTo(0.0));
      }
    });

    test('getTopSellingProducts returns ranked products by sales value', () async {
      final topProducts = await repo.getTopSellingProducts(DashboardPeriod.thisMonth, limit: 5);

      expect(topProducts, isA<List<TopSellingProduct>>());
      expect(topProducts.length, lessThanOrEqualTo(5));
      if (topProducts.length >= 2) {
        expect(topProducts[0].salesValue, greaterThanOrEqualTo(topProducts[1].salesValue));
      }
    });

    test('getTopReceivables and getTopPayables return outstanding party lists', () async {
      final receivables = await repo.getTopReceivables(limit: 5);
      final payables = await repo.getTopPayables(limit: 5);

      expect(receivables, isA<List<PartyOutstanding>>());
      expect(payables, isA<List<PartyOutstanding>>());
      expect(receivables.isNotEmpty, isTrue);
      expect(payables.isNotEmpty, isTrue);

      for (final r in receivables) {
        expect(r.contactType, 'CUSTOMER');
        expect(r.outstandingBalance, greaterThan(0.0));
      }

      for (final p in payables) {
        expect(p.contactType, 'SUPPLIER');
        expect(p.outstandingBalance, greaterThan(0.0));
      }
    });

    test('getRecentTransactions returns recent posted vouchers', () async {
      final recent = await repo.getRecentTransactions(limit: 8);

      expect(recent, isA<List<dynamic>>());
      expect(recent.length, lessThanOrEqualTo(8));
    });
  });
}

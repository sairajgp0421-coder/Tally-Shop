enum DashboardPeriod {
  today('Today'),
  yesterday('Yesterday'),
  thisWeek('This Week'),
  thisMonth('This Month'),
  previousMonth('Previous Month'),
  thisFinancialYear('This Financial Year'),
  custom('Custom Range');

  final String label;
  const DashboardPeriod(this.label);

  DateTimeRange getDateRange([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    switch (this) {
      case DashboardPeriod.today:
        return DateTimeRange(start: today, end: today);
      case DashboardPeriod.yesterday:
        final yest = today.subtract(const Duration(days: 1));
        return DateTimeRange(start: yest, end: yest);
      case DashboardPeriod.thisWeek:
        final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
        return DateTimeRange(start: startOfWeek, end: today);
      case DashboardPeriod.thisMonth:
        final startOfMonth = DateTime(today.year, today.month, 1);
        return DateTimeRange(start: startOfMonth, end: today);
      case DashboardPeriod.previousMonth:
        final startOfPrevMonth = DateTime(today.year, today.month - 1, 1);
        final endOfPrevMonth = DateTime(today.year, today.month, 0);
        return DateTimeRange(start: startOfPrevMonth, end: endOfPrevMonth);
      case DashboardPeriod.thisFinancialYear:
        // Indian Fiscal Year starts April 1st
        final fyStartYear = today.month >= 4 ? today.year : today.year - 1;
        final startOfFy = DateTime(fyStartYear, 4, 1);
        final endOfFy = DateTime(fyStartYear + 1, 3, 31);
        return DateTimeRange(start: startOfFy, end: endOfFy);
      case DashboardPeriod.custom:
        return DateTimeRange(start: today.subtract(const Duration(days: 30)), end: today);
    }
  }
}

class DateTimeRange {
  final DateTime start;
  final DateTime end;
  const DateTimeRange({required this.start, required this.end});
}

class DashboardFinancialSummary {
  final double sales;
  final double purchases;
  final double receipts;
  final double payments;
  final double expenses;
  final double receivables;
  final double payables;
  final double cashBalance;
  final double bankBalance;
  final double totalLiquid;
  final double stockValue;
  final int lowStockCount;
  final int outOfStockCount;

  const DashboardFinancialSummary({
    this.sales = 0.0,
    this.purchases = 0.0,
    this.receipts = 0.0,
    this.payments = 0.0,
    this.expenses = 0.0,
    this.receivables = 0.0,
    this.payables = 0.0,
    this.cashBalance = 0.0,
    this.bankBalance = 0.0,
    this.totalLiquid = 0.0,
    this.stockValue = 0.0,
    this.lowStockCount = 0,
    this.outOfStockCount = 0,
  });

  factory DashboardFinancialSummary.fromJson(Map<String, dynamic> json) {
    return DashboardFinancialSummary(
      sales: (json['sales'] as num?)?.toDouble() ?? 0.0,
      purchases: (json['purchases'] as num?)?.toDouble() ?? 0.0,
      receipts: (json['receipts'] as num?)?.toDouble() ?? 0.0,
      payments: (json['payments'] as num?)?.toDouble() ?? 0.0,
      expenses: (json['expenses'] as num?)?.toDouble() ?? 0.0,
      receivables: (json['receivables'] as num?)?.toDouble() ?? 0.0,
      payables: (json['payables'] as num?)?.toDouble() ?? 0.0,
      cashBalance: (json['cash_balance'] as num?)?.toDouble() ?? 0.0,
      bankBalance: (json['bank_balance'] as num?)?.toDouble() ?? 0.0,
      totalLiquid: (json['total_liquid'] as num?)?.toDouble() ?? 0.0,
      stockValue: (json['stock_value'] as num?)?.toDouble() ?? 0.0,
      lowStockCount: (json['low_stock_count'] as num?)?.toInt() ?? 0,
      outOfStockCount: (json['out_of_stock_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class SalesVsPurchaseTrendPoint {
  final DateTime pointDate;
  final String label;
  final double salesAmount;
  final double purchaseAmount;

  const SalesVsPurchaseTrendPoint({
    required this.pointDate,
    required this.label,
    required this.salesAmount,
    required this.purchaseAmount,
  });

  factory SalesVsPurchaseTrendPoint.fromJson(Map<String, dynamic> json) {
    return SalesVsPurchaseTrendPoint(
      pointDate: DateTime.parse(json['point_date'] as String),
      label: json['label'] as String? ?? (json['point_date'] as String),
      salesAmount: (json['sales_amount'] as num?)?.toDouble() ?? 0.0,
      purchaseAmount: (json['purchase_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class TopSellingProduct {
  final String productId;
  final String productName;
  final String? sku;
  final double quantitySold;
  final double salesValue;
  final String unitName;

  const TopSellingProduct({
    required this.productId,
    required this.productName,
    this.sku,
    required this.quantitySold,
    required this.salesValue,
    this.unitName = 'Units',
  });

  factory TopSellingProduct.fromJson(Map<String, dynamic> json) {
    return TopSellingProduct(
      productId: json['product_id'] as String,
      productName: json['product_name'] as String,
      sku: json['sku'] as String?,
      quantitySold: (json['quantity_sold'] as num?)?.toDouble() ?? 0.0,
      salesValue: (json['sales_value'] as num?)?.toDouble() ?? 0.0,
      unitName: json['unit_name'] as String? ?? 'Units',
    );
  }
}

class PartyOutstanding {
  final String contactId;
  final String contactName;
  final String contactType; // 'CUSTOMER' or 'SUPPLIER'
  final double outstandingBalance;

  const PartyOutstanding({
    required this.contactId,
    required this.contactName,
    required this.contactType,
    required this.outstandingBalance,
  });
}

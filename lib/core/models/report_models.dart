class ReportFilterParams {
  final String? companyId;
  final DateTime dateFrom;
  final DateTime dateTo;
  final String? financialYearId;
  final String? financialYearName;
  final String? accountId;
  final String? accountName;
  final String? contactId;
  final String? contactName;
  final String? productId;
  final String? productName;
  final String? categoryId;
  final String? voucherType;
  final String? searchQuery;
  final int page;
  final int pageSize;

  const ReportFilterParams({
    this.companyId,
    required this.dateFrom,
    required this.dateTo,
    this.financialYearId,
    this.financialYearName = 'FY 2026-27',
    this.accountId,
    this.accountName,
    this.contactId,
    this.contactName,
    this.productId,
    this.productName,
    this.categoryId,
    this.voucherType,
    this.searchQuery,
    this.page = 1,
    this.pageSize = 50,
  });

  ReportFilterParams copyWith({
    DateTime? dateFrom,
    DateTime? dateTo,
    String? financialYearId,
    String? financialYearName,
    String? accountId,
    String? accountName,
    String? contactId,
    String? contactName,
    String? productId,
    String? productName,
    String? categoryId,
    String? voucherType,
    String? searchQuery,
    int? page,
    int? pageSize,
  }) {
    return ReportFilterParams(
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      financialYearId: financialYearId ?? this.financialYearId,
      financialYearName: financialYearName ?? this.financialYearName,
      accountId: accountId ?? this.accountId,
      accountName: accountName ?? this.accountName,
      contactId: contactId ?? this.contactId,
      contactName: contactName ?? this.contactName,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      categoryId: categoryId ?? this.categoryId,
      voucherType: voucherType ?? this.voucherType,
      searchQuery: searchQuery ?? this.searchQuery,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
    );
  }
}

// ----------------------------------------------------------------------------
// 1. TRIAL BALANCE
// ----------------------------------------------------------------------------
class TrialBalanceRow {
  final String accountId;
  final String accountName;
  final String accountCode;
  final String groupName;
  final String groupNature;
  final double openingDebit;
  final double openingCredit;
  final double periodDebit;
  final double periodCredit;
  final double closingDebit;
  final double closingCredit;

  const TrialBalanceRow({
    required this.accountId,
    required this.accountName,
    this.accountCode = '',
    required this.groupName,
    required this.groupNature,
    this.openingDebit = 0.0,
    this.openingCredit = 0.0,
    this.periodDebit = 0.0,
    this.periodCredit = 0.0,
    this.closingDebit = 0.0,
    this.closingCredit = 0.0,
  });

  factory TrialBalanceRow.fromJson(Map<String, dynamic> json) {
    return TrialBalanceRow(
      accountId: json['account_id'] as String,
      accountName: json['account_name'] as String,
      accountCode: json['account_code'] as String? ?? '',
      groupName: json['group_name'] as String? ?? 'General',
      groupNature: json['group_nature'] as String? ?? 'ASSET',
      openingDebit: (json['opening_debit'] as num?)?.toDouble() ?? 0.0,
      openingCredit: (json['opening_credit'] as num?)?.toDouble() ?? 0.0,
      periodDebit: (json['period_debit'] as num?)?.toDouble() ?? 0.0,
      periodCredit: (json['period_credit'] as num?)?.toDouble() ?? 0.0,
      closingDebit: (json['closing_debit'] as num?)?.toDouble() ?? 0.0,
      closingCredit: (json['closing_credit'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class TrialBalanceReport {
  final List<TrialBalanceRow> rows;
  final double totalOpeningDebit;
  final double totalOpeningCredit;
  final double totalPeriodDebit;
  final double totalPeriodCredit;
  final double totalClosingDebit;
  final double totalClosingCredit;

  const TrialBalanceReport({
    required this.rows,
    required this.totalOpeningDebit,
    required this.totalOpeningCredit,
    required this.totalPeriodDebit,
    required this.totalPeriodCredit,
    required this.totalClosingDebit,
    required this.totalClosingCredit,
  });

  bool get isBalanced => (totalClosingDebit - totalClosingCredit).abs() < 0.01;
}

// ----------------------------------------------------------------------------
// 2. PROFIT & LOSS
// ----------------------------------------------------------------------------
class ProfitAndLossReport {
  final double sales;
  final double purchases;
  final double openingStock;
  final double closingStock;
  final double directExpenses;
  final double directIncome;
  final double cogs;
  final double grossProfit;
  final double indirectExpenses;
  final double indirectIncome;
  final double netProfit;
  final Map<String, double> expenseBreakdown;
  final Map<String, double> incomeBreakdown;

  const ProfitAndLossReport({
    this.sales = 0.0,
    this.purchases = 0.0,
    this.openingStock = 0.0,
    this.closingStock = 0.0,
    this.directExpenses = 0.0,
    this.directIncome = 0.0,
    this.cogs = 0.0,
    this.grossProfit = 0.0,
    this.indirectExpenses = 0.0,
    this.indirectIncome = 0.0,
    this.netProfit = 0.0,
    this.expenseBreakdown = const {},
    this.incomeBreakdown = const {},
  });

  factory ProfitAndLossReport.fromJson(Map<String, dynamic> json) {
    return ProfitAndLossReport(
      sales: (json['sales'] as num?)?.toDouble() ?? 0.0,
      purchases: (json['purchases'] as num?)?.toDouble() ?? 0.0,
      openingStock: (json['opening_stock'] as num?)?.toDouble() ?? 0.0,
      closingStock: (json['closing_stock'] as num?)?.toDouble() ?? 0.0,
      directExpenses: (json['direct_expenses'] as num?)?.toDouble() ?? 0.0,
      directIncome: (json['direct_income'] as num?)?.toDouble() ?? 0.0,
      cogs: (json['cogs'] as num?)?.toDouble() ?? 0.0,
      grossProfit: (json['gross_profit'] as num?)?.toDouble() ?? 0.0,
      indirectExpenses: (json['indirect_expenses'] as num?)?.toDouble() ?? 0.0,
      indirectIncome: (json['indirect_income'] as num?)?.toDouble() ?? 0.0,
      netProfit: (json['net_profit'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ----------------------------------------------------------------------------
// 3. BALANCE SHEET
// ----------------------------------------------------------------------------
class BalanceSheetReport {
  final double cash;
  final double bank;
  final double receivables;
  final double inventory;
  final double fixedAssets;
  final double otherAssets;
  final double totalAssets;

  final double payables;
  final double loans;
  final double otherLiabilities;
  final double capital;
  final double retainedEarnings;
  final double totalLiabilities;

  const BalanceSheetReport({
    this.cash = 0.0,
    this.bank = 0.0,
    this.receivables = 0.0,
    this.inventory = 0.0,
    this.fixedAssets = 0.0,
    this.otherAssets = 0.0,
    this.totalAssets = 0.0,
    this.payables = 0.0,
    this.loans = 0.0,
    this.otherLiabilities = 0.0,
    this.capital = 0.0,
    this.retainedEarnings = 0.0,
    this.totalLiabilities = 0.0,
  });

  bool get isBalanced => (totalAssets - totalLiabilities).abs() < 0.05;

  factory BalanceSheetReport.fromJson(Map<String, dynamic> json) {
    final assets = json['assets'] as Map<String, dynamic>? ?? {};
    final liab = json['liabilities'] as Map<String, dynamic>? ?? {};

    return BalanceSheetReport(
      cash: (assets['cash'] as num?)?.toDouble() ?? 0.0,
      bank: (assets['bank'] as num?)?.toDouble() ?? 0.0,
      receivables: (assets['receivables'] as num?)?.toDouble() ?? 0.0,
      inventory: (assets['inventory'] as num?)?.toDouble() ?? 0.0,
      fixedAssets: (assets['fixed_assets'] as num?)?.toDouble() ?? 0.0,
      otherAssets: (assets['other_assets'] as num?)?.toDouble() ?? 0.0,
      totalAssets: (assets['total_assets'] as num?)?.toDouble() ?? 0.0,
      payables: (liab['payables'] as num?)?.toDouble() ?? 0.0,
      loans: (liab['loans'] as num?)?.toDouble() ?? 0.0,
      otherLiabilities: (liab['other_liabilities'] as num?)?.toDouble() ?? 0.0,
      capital: (liab['capital'] as num?)?.toDouble() ?? 0.0,
      retainedEarnings: (liab['retained_earnings'] as num?)?.toDouble() ?? 0.0,
      totalLiabilities: (liab['total_liabilities'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ----------------------------------------------------------------------------
// 4. GENERAL LEDGER STATEMENT
// ----------------------------------------------------------------------------
class LedgerStatementRow {
  final String entryId;
  final String voucherId;
  final String voucherNo;
  final String voucherType;
  final DateTime date;
  final String particular;
  final String? narration;
  final double debit;
  final double credit;
  final double runningBalance;

  const LedgerStatementRow({
    required this.entryId,
    required this.voucherId,
    required this.voucherNo,
    required this.voucherType,
    required this.date,
    required this.particular,
    this.narration,
    this.debit = 0.0,
    this.credit = 0.0,
    required this.runningBalance,
  });

  factory LedgerStatementRow.fromJson(Map<String, dynamic> json) {
    return LedgerStatementRow(
      entryId: json['entry_id'] as String? ?? json['id'] as String? ?? '',
      voucherId: json['voucher_id'] as String? ?? '',
      voucherNo: json['voucher_no'] as String? ?? '',
      voucherType: json['voucher_type'] as String? ?? 'JOURNAL',
      date: DateTime.parse(json['entry_date'] as String),
      particular: json['particular'] as String? ?? 'Ledger Posting',
      narration: json['narration'] as String?,
      debit: (json['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
      runningBalance: (json['running_balance'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LedgerStatementReport {
  final String accountId;
  final String accountName;
  final String accountCode;
  final String groupName;
  final double openingBalance;
  final String openingBalanceType; // 'DR' or 'CR'
  final List<LedgerStatementRow> entries;
  final double totalDebit;
  final double totalCredit;
  final double closingBalance;
  final String closingBalanceType;

  const LedgerStatementReport({
    required this.accountId,
    required this.accountName,
    this.accountCode = '',
    this.groupName = '',
    this.openingBalance = 0.0,
    this.openingBalanceType = 'DR',
    required this.entries,
    this.totalDebit = 0.0,
    this.totalCredit = 0.0,
    this.closingBalance = 0.0,
    this.closingBalanceType = 'DR',
  });
}

// ----------------------------------------------------------------------------
// 5. REGISTERS (Sales, Purchase, Receipt, Payment, Expense, Journal, Notes)
// ----------------------------------------------------------------------------
class RegisterRow {
  final String voucherId;
  final String voucherNo;
  final String voucherType;
  final DateTime date;
  final String partyName;
  final double subtotal;
  final double discount;
  final double tax;
  final double totalAmount;
  final String paymentMode;
  final String status;
  final String? referenceNo;
  final String? narration;

  const RegisterRow({
    required this.voucherId,
    required this.voucherNo,
    required this.voucherType,
    required this.date,
    required this.partyName,
    this.subtotal = 0.0,
    this.discount = 0.0,
    this.tax = 0.0,
    required this.totalAmount,
    this.paymentMode = 'Cash',
    this.status = 'POSTED',
    this.referenceNo,
    this.narration,
  });
}

class RegisterReport {
  final String registerType;
  final List<RegisterRow> rows;
  final double totalSubtotal;
  final double totalDiscount;
  final double totalTax;
  final double grandTotal;

  const RegisterReport({
    required this.registerType,
    required this.rows,
    this.totalSubtotal = 0.0,
    this.totalDiscount = 0.0,
    this.totalTax = 0.0,
    this.grandTotal = 0.0,
  });
}

// ----------------------------------------------------------------------------
// 6. PARTY OUTSTANDING (Customer / Supplier)
// ----------------------------------------------------------------------------
class PartyOutstandingRow {
  final String contactId;
  final String contactName;
  final String contactType; // 'CUSTOMER' or 'SUPPLIER'
  final String? mobile;
  final String? gstin;
  final double openingBalance;
  final double totalInvoiced;
  final double totalPaid;
  final double outstandingBalance;
  final DateTime? lastTransactionDate;

  const PartyOutstandingRow({
    required this.contactId,
    required this.contactName,
    required this.contactType,
    this.mobile,
    this.gstin,
    this.openingBalance = 0.0,
    this.totalInvoiced = 0.0,
    this.totalPaid = 0.0,
    required this.outstandingBalance,
    this.lastTransactionDate,
  });

  double get openingDebit => openingBalance >= 0 ? openingBalance : 0.0;
  double get openingCredit => openingBalance < 0 ? -openingBalance : 0.0;
  double get periodDebit => contactType == 'SUPPLIER' ? totalPaid : totalInvoiced;
  double get periodCredit => contactType == 'SUPPLIER' ? totalInvoiced : totalPaid;
  double get closingDebit => contactType == 'SUPPLIER'
      ? (outstandingBalance < 0 ? -outstandingBalance : 0.0)
      : (outstandingBalance >= 0 ? outstandingBalance : 0.0);
  double get closingCredit => contactType == 'SUPPLIER'
      ? (outstandingBalance >= 0 ? outstandingBalance : 0.0)
      : (outstandingBalance < 0 ? -outstandingBalance : 0.0);
  double get outstandingDue => outstandingBalance;

  double get totalSales => totalInvoiced;
  double get totalPurchases => totalInvoiced;
  double get totalReceipts => totalPaid;
  double get totalPayments => totalPaid;
}

class PartyOutstandingReport {
  final String contactType;
  final List<PartyOutstandingRow> rows;
  final double totalOutstanding;

  const PartyOutstandingReport({
    required this.contactType,
    required this.rows,
    this.totalOutstanding = 0.0,
  });

  String get reportType => contactType;
  double get totalSales => rows.fold(0.0, (s, r) => s + r.totalInvoiced);
  double get totalPurchases => rows.fold(0.0, (s, r) => s + r.totalInvoiced);
  double get totalReceipts => rows.fold(0.0, (s, r) => s + r.totalPaid);
  double get totalPayments => rows.fold(0.0, (s, r) => s + r.totalPaid);
  double get totalOutstandingDue => totalOutstanding;
  double get totalOpeningDebit => rows.fold(0.0, (s, r) => s + r.openingDebit);
  double get totalOpeningCredit => rows.fold(0.0, (s, r) => s + r.openingCredit);
  double get totalPeriodDebit => rows.fold(0.0, (s, r) => s + r.periodDebit);
  double get totalPeriodCredit => rows.fold(0.0, (s, r) => s + r.periodCredit);
  double get totalClosingDebit => rows.fold(0.0, (s, r) => s + r.closingDebit);
  double get totalClosingCredit => rows.fold(0.0, (s, r) => s + r.closingCredit);
}

// ----------------------------------------------------------------------------
// 7. INVENTORY REPORTS (Stock Summary, Valuation, Movements)
// ----------------------------------------------------------------------------
class StockSummaryReportRow {
  final String productId;
  final String productName;
  final String? sku;
  final String categoryName;
  final String unitName;
  final double openingQty;
  final double inwardQty;
  final double outwardQty;
  final double closingQty;
  final double averageCost;
  final double totalValue;
  final double minimumStock;

  const StockSummaryReportRow({
    required this.productId,
    required this.productName,
    this.sku,
    this.categoryName = 'General',
    this.unitName = 'Units',
    this.openingQty = 0.0,
    this.inwardQty = 0.0,
    this.outwardQty = 0.0,
    required this.closingQty,
    this.averageCost = 0.0,
    this.totalValue = 0.0,
    this.minimumStock = 0.0,
  });
}

class ProductMovementReportRow {
  final String productId;
  final String productName;
  final double quantity;
  final double totalValue;
  final String unitName;

  const ProductMovementReportRow({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.totalValue,
    this.unitName = 'Units',
  });
}

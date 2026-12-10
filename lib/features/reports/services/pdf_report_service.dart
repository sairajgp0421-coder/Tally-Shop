import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/models/report_models.dart';

class PdfReportService {
  static final NumberFormat _inrPdfFormat = NumberFormat('#,##,##0.00', 'en_IN');

  static String formatAmount(double amount) {
    return 'Rs. ${_inrPdfFormat.format(amount)}';
  }

  static pw.Widget _buildHeader({
    required String shopName,
    required String reportTitle,
    required String financialYear,
    required DateTime dateFrom,
    required DateTime dateTo,
    String? gstin,
    String? subtitle,
  }) {
    final dateFormat = DateFormat('dd-MMM-yyyy');
    final periodStr = '${dateFormat.format(dateFrom)} to ${dateFormat.format(dateTo)}';

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey700, width: 1.5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    shopName.toUpperCase(),
                    style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                  ),
                  if (gstin != null && gstin.isNotEmpty)
                    pw.Text('GSTIN: $gstin', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('FINANCIAL YEAR: $financialYear', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Period: $periodStr', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                reportTitle.toUpperCase(),
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
              ),
              if (subtitle != null)
                pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context) {
    final now = DateFormat('dd-MMM-yyyy HH:mm').format(DateTime.now());
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Generated: $now | Antigravity Private Tally Engine', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // 1. TRIAL BALANCE PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateTrialBalancePdf(
    TrialBalanceReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: 'TRIAL BALANCE',
          subtitle: 'Double-Entry Mathematical Balance Statement',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: [
              'ACCOUNT HEAD',
              'GROUP',
              'OPENING DR',
              'OPENING CR',
              'PERIOD DR',
              'PERIOD CR',
              'CLOSING DR',
              'CLOSING CR',
            ],
            data: report.rows.map((r) {
              return [
                r.accountName,
                r.groupName,
                r.openingDebit > 0 ? formatAmount(r.openingDebit) : '-',
                r.openingCredit > 0 ? formatAmount(r.openingCredit) : '-',
                r.periodDebit > 0 ? formatAmount(r.periodDebit) : '-',
                r.periodCredit > 0 ? formatAmount(r.periodCredit) : '-',
                r.closingDebit > 0 ? formatAmount(r.closingDebit) : '-',
                r.closingCredit > 0 ? formatAmount(r.closingCredit) : '-',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: const pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.black, width: 1),
                bottom: pw.BorderSide(color: PdfColors.black, width: 2),
              ),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Text('TOTAL CLOSING BALANCE:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                    'Debit: ${formatAmount(report.totalClosingDebit)}',
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.blue900),
                  ),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                    'Credit: ${formatAmount(report.totalClosingCredit)}',
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.teal900),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            report.isBalanced
                ? 'RECONCILIATION PASSED: Total Debit perfectly matches Total Credit.'
                : 'WARNING: Trial Balance differs by ${formatAmount((report.totalClosingDebit - report.totalClosingCredit).abs())}.',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: report.isBalanced ? PdfColors.green900 : PdfColors.red900,
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 2. PROFIT & LOSS STATEMENT PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateProfitAndLossPdf(
    ProfitAndLossReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: 'PROFIT & LOSS STATEMENT',
          subtitle: 'Trading, Gross Profit & Net Operating Profit',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          // Trading Account Section
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            color: PdfColors.blue100,
            child: pw.Text('I. TRADING ACCOUNT (GROSS MARGIN)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.blue900)),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headers: ['PARTICULARS', 'AMOUNT (Rs.)'],
            data: [
              ['Sales Turnover (Invoiced Revenue)', formatAmount(report.sales)],
              ['Direct Income', formatAmount(report.directIncome)],
              ['Opening Stock', formatAmount(report.openingStock)],
              ['Add: Purchases Inward', formatAmount(report.purchases)],
              ['Add: Direct Expenses', formatAmount(report.directExpenses)],
              ['Less: Closing Stock Valuation (Inventory Engine)', '(${formatAmount(report.closingStock)})'],
              ['COST OF GOODS SOLD (COGS)', formatAmount(report.cogs)],
              ['GROSS PROFIT', formatAmount(report.grossProfit)],
            ],
          ),
          pw.SizedBox(height: 14),

          // Operating P&L Section
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            color: PdfColors.teal100,
            child: pw.Text('II. OPERATING EXPENSES & NET PROFIT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.teal900)),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headers: ['PARTICULARS', 'AMOUNT (Rs.)'],
            data: [
              ['Gross Profit Carried Forward', formatAmount(report.grossProfit)],
              ['Add: Indirect / Non-Operating Income', formatAmount(report.indirectIncome)],
              ['Less: Operating Expenses (Rent, Utilities, Admin)', '(${formatAmount(report.indirectExpenses)})'],
              ...report.expenseBreakdown.entries.map((e) => ['  - ${e.key}', formatAmount(e.value)]),
              ['NET PROFIT / (LOSS)', formatAmount(report.netProfit)],
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 3. BALANCE SHEET PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateBalanceSheetPdf(
    BalanceSheetReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: 'BALANCE SHEET',
          subtitle: 'Statement of Financial Position: Assets = Liabilities + Capital',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Left Column: Assets
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.all(6),
                      color: PdfColors.blue50,
                      child: pw.Text('ASSETS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.blue900)),
                    ),
                    pw.SizedBox(height: 6),
                    pw.TableHelper.fromTextArray(
                      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                      cellStyle: const pw.TextStyle(fontSize: 8.5),
                      headers: ['ASSET HEAD', 'AMOUNT (Rs.)'],
                      data: [
                        ['Cash in Hand', formatAmount(report.cash)],
                        ['Bank Accounts', formatAmount(report.bank)],
                        ['Customer Receivables (Debtors)', formatAmount(report.receivables)],
                        ['Closing Inventory Valuation', formatAmount(report.inventory)],
                        ['Fixed Assets (Furniture & Fixtures)', formatAmount(report.fixedAssets)],
                        ['Other Current Assets', formatAmount(report.otherAssets)],
                        ['TOTAL ASSETS', formatAmount(report.totalAssets)],
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 14),

              // Right Column: Liabilities & Capital
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.all(6),
                      color: PdfColors.amber50,
                      child: pw.Text('LIABILITIES & CAPITAL', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.amber900)),
                    ),
                    pw.SizedBox(height: 6),
                    pw.TableHelper.fromTextArray(
                      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                      cellStyle: const pw.TextStyle(fontSize: 8.5),
                      headers: ['LIABILITY HEAD', 'AMOUNT (Rs.)'],
                      data: [
                        ['Supplier Payables (Creditors)', formatAmount(report.payables)],
                        ['Loans & Borrowings', formatAmount(report.loans)],
                        ['Other Liabilities', formatAmount(report.otherLiabilities)],
                        ['Owner Capital / Equity', formatAmount(report.capital)],
                        ['Retained Earnings (Cumulative P&L)', formatAmount(report.retainedEarnings)],
                        ['TOTAL LIABILITIES & EQUITY', formatAmount(report.totalLiabilities)],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: report.isBalanced ? PdfColors.green50 : PdfColors.red50,
              border: pw.Border.all(color: report.isBalanced ? PdfColors.green800 : PdfColors.red800),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('ACCOUNTING EQUATION:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text(
                  report.isBalanced
                      ? 'Total Assets (${formatAmount(report.totalAssets)}) = Total Liabilities + Capital (${formatAmount(report.totalLiabilities)}) [BALANCED]'
                      : 'Difference Detected: ${formatAmount((report.totalAssets - report.totalLiabilities).abs())}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: report.isBalanced ? PdfColors.green900 : PdfColors.red900),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 4. ACCOUNT LEDGER STATEMENT PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateLedgerPdf(
    LedgerStatementReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();
    final dateFormat = DateFormat('dd-MMM-yyyy');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: 'ACCOUNT LEDGER STATEMENT',
          subtitle: 'Account: ${report.accountName} (${report.accountCode})',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          // Opening Balance Banner
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: PdfColors.grey100,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('OPENING BALANCE (As on ${dateFormat.format(params.dateFrom)}):', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text('${formatAmount(report.openingBalance)} ${report.openingBalanceType}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.blue900)),
              ],
            ),
          ),
          pw.SizedBox(height: 8),

          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: ['DATE', 'VOUCHER #', 'TYPE', 'PARTICULARS', 'DEBIT (Rs.)', 'CREDIT (Rs.)', 'RUNNING BAL (Rs.)'],
            data: report.entries.map((e) {
              return [
                dateFormat.format(e.date),
                e.voucherNo,
                e.voucherType,
                e.particular,
                e.debit > 0 ? formatAmount(e.debit) : '-',
                e.credit > 0 ? formatAmount(e.credit) : '-',
                '${formatAmount(e.runningBalance.abs())} ${e.runningBalance >= 0 ? "DR" : "CR"}',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 8),

          // Closing Summary Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: const pw.BoxDecoration(
              color: PdfColors.grey200,
              border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 1)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTALS: Debit: ${formatAmount(report.totalDebit)} | Credit: ${formatAmount(report.totalCredit)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text('CLOSING BALANCE: ${formatAmount(report.closingBalance)} ${report.closingBalanceType}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.blue900)),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 5. REGISTERS PDF (Sales, Purchase, etc.)
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateRegisterPdf(
    RegisterReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();
    final dateFormat = DateFormat('dd-MMM-yyyy');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: '${report.registerType} REGISTER',
          subtitle: 'Chronological Vouchers & Tax Breakdown',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: ['DATE', 'VOUCHER #', 'PARTY / ACCOUNT', 'PAYMENT MODE', 'TAXABLE (Rs.)', 'GST TAX (Rs.)', 'TOTAL AMOUNT (Rs.)', 'STATUS'],
            data: report.rows.map((r) {
              return [
                dateFormat.format(r.date),
                r.voucherNo,
                r.partyName,
                r.paymentMode,
                formatAmount(r.subtotal),
                formatAmount(r.tax),
                formatAmount(r.totalAmount),
                r.status,
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL RECORDS: ${report.rows.length}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text(
                  'Taxable: ${formatAmount(report.totalSubtotal)} | Tax: ${formatAmount(report.totalTax)} | GRAND TOTAL: ${formatAmount(report.grandTotal)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.blue900),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 6. PARTY OUTSTANDING PDF & FINANCIAL SUMMARY PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generatePartyFinancialSummaryPdf(
    PartyOutstandingReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) {
    return generatePartyOutstandingPdf(report, params, shopName: shopName, gstin: gstin);
  }

  static Future<Uint8List> generatePartyOutstandingPdf(
    PartyOutstandingReport report,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();
    final title = report.contactType.toUpperCase() == 'CUSTOMER'
        ? 'CUSTOMER RECEIVABLES OUTSTANDING'
        : 'SUPPLIER PAYABLES OUTSTANDING';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: title,
          subtitle: 'Ledger Balances & Outstanding Analysis',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headers: ['PARTY NAME', 'CONTACT NO', 'GSTIN', 'OPENING (Rs.)', 'BILLED (Rs.)', 'PAID (Rs.)', 'OUTSTANDING (Rs.)'],
            data: report.rows.map((r) {
              return [
                r.contactName,
                r.mobile ?? '-',
                r.gstin ?? '-',
                formatAmount(r.openingBalance),
                formatAmount(r.totalInvoiced),
                formatAmount(r.totalPaid),
                formatAmount(r.outstandingBalance),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL PARTIES: ${report.rows.length}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text('TOTAL OUTSTANDING: ${formatAmount(report.totalOutstanding)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.blue900)),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 7. STOCK SUMMARY & VALUATION PDF
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateStockSummaryPdf(
    List<StockSummaryReportRow> list,
    ReportFilterParams params, {
    String shopName = 'Vijayrath Store',
    String gstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();
    final double totalVal = list.fold(0.0, (sum, r) => sum + r.totalValue);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          shopName: shopName,
          reportTitle: 'INVENTORY STOCK SUMMARY & VALUATION',
          subtitle: 'Weighted Average Cost Valuation Report',
          financialYear: params.financialYearName ?? 'FY 2026-27',
          dateFrom: params.dateFrom,
          dateTo: params.dateTo,
          gstin: gstin,
        ),
        footer: _buildFooter,
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headers: ['PRODUCT NAME', 'SKU', 'CATEGORY', 'UNIT', 'CLOSING STOCK', 'MIN STOCK', 'AVG COST (Rs.)', 'STOCK VALUE (Rs.)'],
            data: list.map((r) {
              return [
                r.productName,
                r.sku ?? '-',
                r.categoryName,
                r.unitName,
                '${r.closingQty} ${r.unitName}',
                '${r.minimumStock} ${r.unitName}',
                formatAmount(r.averageCost),
                formatAmount(r.totalValue),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL PRODUCTS: ${list.length}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text('TOTAL CLOSING VALUATION: ${formatAmount(totalVal)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.blue900)),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }
}

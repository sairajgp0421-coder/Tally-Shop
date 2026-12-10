import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/report_models.dart';
import 'package:tally_shop/core/models/voucher.dart';
import 'package:tally_shop/core/models/voucher_item.dart';
import 'package:tally_shop/features/reports/services/invoice_print_service.dart';
import 'package:tally_shop/features/reports/services/pdf_report_service.dart';

void main() {
  group('Phase 8 - Financial Calculations & Reconciliation Unit Tests', () {
    test('Trial Balance Reconciliation: Total Debit matches Total Credit', () {
      final rows = [
        const TrialBalanceRow(
          accountId: 'acc-1',
          accountName: 'Cash',
          groupName: 'Current Assets',
          groupNature: 'ASSET',
          closingDebit: 25000.0,
          closingCredit: 0.0,
        ),
        const TrialBalanceRow(
          accountId: 'acc-2',
          accountName: 'HDFC Bank',
          groupName: 'Bank Accounts',
          groupNature: 'ASSET',
          closingDebit: 45000.0,
          closingCredit: 0.0,
        ),
        const TrialBalanceRow(
          accountId: 'acc-3',
          accountName: 'Owner Capital',
          groupName: 'Capital Accounts',
          groupNature: 'EQUITY',
          closingDebit: 0.0,
          closingCredit: 70000.0,
        ),
      ];

      final report = TrialBalanceReport(
        rows: rows,
        totalOpeningDebit: 0,
        totalOpeningCredit: 0,
        totalPeriodDebit: 70000.0,
        totalPeriodCredit: 70000.0,
        totalClosingDebit: 70000.0,
        totalClosingCredit: 70000.0,
      );

      expect(report.isBalanced, isTrue);
      expect(report.totalClosingDebit, equals(report.totalClosingCredit));
    });

    test('Profit & Loss Logic: Gross Profit = Sales + Direct Income - COGS', () {
      const sales = 150000.0;
      const purchases = 90000.0;
      const openingStock = 10000.0;
      const closingStock = 20000.0;
      const directExpenses = 5000.0;

      // COGS = Opening + Purchases + Direct Expenses - Closing Stock
      // 10,000 + 90,000 + 5,000 - 20,000 = 85,000
      const cogs = openingStock + purchases + directExpenses - closingStock;
      expect(cogs, equals(85000.0));

      // Gross Profit = Sales - COGS = 150,000 - 85,000 = 65,000
      const grossProfit = sales - cogs;
      expect(grossProfit, equals(65000.0));

      // Operating Expenses: Rent (12000), Electricity (3000)
      const indirectExpenses = 15000.0;
      const netProfit = grossProfit - indirectExpenses;
      expect(netProfit, equals(50000.0));

      const pnl = ProfitAndLossReport(
        sales: sales,
        purchases: purchases,
        openingStock: openingStock,
        closingStock: closingStock,
        directExpenses: directExpenses,
        cogs: cogs,
        grossProfit: grossProfit,
        indirectExpenses: indirectExpenses,
        netProfit: netProfit,
      );

      expect(pnl.grossProfit, equals(65000.0));
      expect(pnl.netProfit, equals(50000.0));
    });

    test('Balance Sheet Equation: Assets = Liabilities + Capital + Retained Earnings', () {
      const cash = 20000.0;
      const bank = 50000.0;
      const receivables = 15000.0;
      const inventory = 25000.0;
      const fixedAssets = 40000.0;
      const totalAssets = cash + bank + receivables + inventory + fixedAssets; // 150,000

      const payables = 30000.0;
      const capital = 100000.0;
      const retainedEarnings = 20000.0;
      const totalLiabilities = payables + capital + retainedEarnings; // 150,000

      final bs = BalanceSheetReport(
        cash: cash,
        bank: bank,
        receivables: receivables,
        inventory: inventory,
        fixedAssets: fixedAssets,
        totalAssets: totalAssets,
        payables: payables,
        capital: capital,
        retainedEarnings: retainedEarnings,
        totalLiabilities: totalLiabilities,
      );

      expect(bs.isBalanced, isTrue);
      expect(bs.totalAssets, equals(bs.totalLiabilities));
    });

    test('Ledger Statement: Running balance calculation and net balance type', () {
      final now = DateTime.now();
      final entries = [
        LedgerStatementRow(
          entryId: 'e1',
          voucherId: 'v1',
          voucherNo: 'SAL-001',
          voucherType: 'SALE',
          date: now,
          particular: 'Goods sold on credit',
          debit: 5000.0,
          credit: 0.0,
          runningBalance: 5000.0,
        ),
        LedgerStatementRow(
          entryId: 'e2',
          voucherId: 'v2',
          voucherNo: 'RCP-001',
          voucherType: 'RECEIPT',
          date: now,
          particular: 'Part payment received',
          debit: 0.0,
          credit: 2000.0,
          runningBalance: 3000.0,
        ),
      ];

      final report = LedgerStatementReport(
        accountId: 'acc-cust-1',
        accountName: 'Sharma Enterprise',
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        entries: entries,
        totalDebit: 5000.0,
        totalCredit: 2000.0,
        closingBalance: 3000.0,
        closingBalanceType: 'DR',
      );

      expect(report.closingBalance, equals(3000.0));
      expect(report.closingBalanceType, equals('DR'));
    });
  });

  group('Phase 8 - PDF & Print Generation Unit Tests', () {
    final filter = ReportFilterParams(
      dateFrom: DateTime(2026, 4, 1),
      dateTo: DateTime(2027, 3, 31),
      financialYearName: 'FY 2026-27',
    );

    test('Generate Trial Balance PDF produces valid byte stream', () async {
      final report = TrialBalanceReport(
        rows: const [
          TrialBalanceRow(
            accountId: '1',
            accountName: 'Cash in Hand',
            groupName: 'Cash',
            groupNature: 'ASSET',
            closingDebit: 10000,
          ),
          TrialBalanceRow(
            accountId: '2',
            accountName: 'Capital',
            groupName: 'Capital',
            groupNature: 'EQUITY',
            closingCredit: 10000,
          ),
        ],
        totalOpeningDebit: 0,
        totalOpeningCredit: 0,
        totalPeriodDebit: 10000,
        totalPeriodCredit: 10000,
        totalClosingDebit: 10000,
        totalClosingCredit: 10000,
      );

      final bytes = await PdfReportService.generateTrialBalancePdf(
        report,
        filter,
        shopName: 'Test Grocery Mart',
      );

      expect(bytes, isNotNull);
      expect(bytes.isNotEmpty, isTrue);
      // PDF file magic header: %PDF
      expect(String.fromCharCodes(bytes.take(4)), equals('%PDF'));
    });

    test('Generate Profit & Loss PDF produces valid byte stream', () async {
      const pnl = ProfitAndLossReport(
        sales: 100000,
        purchases: 60000,
        openingStock: 0,
        closingStock: 10000,
        cogs: 50000,
        grossProfit: 50000,
        indirectExpenses: 10000,
        netProfit: 40000,
      );

      final bytes = await PdfReportService.generateProfitAndLossPdf(
        pnl,
        filter,
        shopName: 'Test Grocery Mart',
      );

      expect(bytes, isNotNull);
      expect(bytes.isNotEmpty, isTrue);
      expect(String.fromCharCodes(bytes.take(4)), equals('%PDF'));
    });

    test('Generate Balance Sheet PDF produces valid byte stream', () async {
      const bs = BalanceSheetReport(
        cash: 20000,
        bank: 30000,
        receivables: 10000,
        inventory: 40000,
        totalAssets: 100000,
        payables: 20000,
        capital: 60000,
        retainedEarnings: 20000,
        totalLiabilities: 100000,
      );

      final bytes = await PdfReportService.generateBalanceSheetPdf(
        bs,
        filter,
        shopName: 'Test Grocery Mart',
      );

      expect(bytes, isNotNull);
      expect(bytes.isNotEmpty, isTrue);
      expect(String.fromCharCodes(bytes.take(4)), equals('%PDF'));
    });

    test('Generate Voucher Document PDF (Tax Invoice) produces valid byte stream', () async {
      final now = DateTime.now();
      final voucher = Voucher(
        id: 'v-101',
        companyId: 'comp-1',
        financialYearId: 'fy-1',
        voucherNo: 'INV-2026-001',
        voucherType: 'SALE',
        voucherDate: now,
        contactName: 'Ramesh Patel',
        totalAmount: 1180.0,
        status: 'POSTED',
        createdBy: 'user-1',
        createdAt: now,
        updatedAt: now,
        voucherItems: [
          VoucherItem(
            id: 'vi-1',
            voucherId: 'v-101',
            productId: 'p-1',
            productName: 'Basmati Rice 5kg',
            quantity: 2.0,
            unitRate: 500.0,
            taxAmount: 180.0,
            totalAmount: 1180.0,
            createdAt: now,
          ),
        ],
        ledgerEntries: [
          LedgerEntry(
            id: 'le-1',
            voucherId: 'v-101',
            accountId: 'acc-cust',
            accountName: 'Ramesh Patel',
            entryDate: now,
            debit: 1180.0,
            credit: 0.0,
            createdAt: now,
          ),
          LedgerEntry(
            id: 'le-2',
            voucherId: 'v-101',
            accountId: 'acc-sales',
            accountName: 'Sales Account',
            entryDate: now,
            debit: 0.0,
            credit: 1000.0,
            createdAt: now,
          ),
          LedgerEntry(
            id: 'le-3',
            voucherId: 'v-101',
            accountId: 'acc-gst',
            accountName: 'Output GST',
            entryDate: now,
            debit: 0.0,
            credit: 180.0,
            createdAt: now,
          ),
        ],
      );

      final bytes = await InvoicePrintService.generateVoucherDocumentPdf(
        voucher,
        shopName: 'Test Grocery Mart',
      );

      expect(bytes, isNotNull);
      expect(bytes.isNotEmpty, isTrue);
      expect(String.fromCharCodes(bytes.take(4)), equals('%PDF'));
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/report_models.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/page_container.dart';
import '../../reports/presentation/widgets/pdf_preview_dialog.dart';
import '../../reports/providers/reports_provider.dart';
import '../../reports/services/pdf_report_service.dart';

class ProfitLossPage extends ConsumerWidget {
  const ProfitLossPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(activeReportFilterProvider);
    final pnlAsync = ref.watch(profitAndLossProvider(filter));
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'PROFIT & LOSS STATEMENT',
      subtitle: 'Trading, Cost of Goods Sold, Gross Margin & Net Operating Profit',
      breadcrumbs: const ['Home', 'Accounting', 'Profit & Loss'],
      isScrollable: true,
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: DateTimeRange(start: filter.dateFrom, end: filter.dateTo),
            );
            if (picked != null) {
              ref.read(activeReportFilterProvider.notifier).state =
                  filter.copyWith(dateFrom: picked.start, dateTo: picked.end);
            }
          },
          icon: const Icon(Icons.calendar_today, size: 14),
          label: Text(
            '${dateFormat.format(filter.dateFrom)} → ${dateFormat.format(filter.dateTo)}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        pnlAsync.maybeWhen(
          data: (report) => ElevatedButton.icon(
            onPressed: () {
              PdfPreviewDialog.show(
                context,
                title: 'Profit and Loss Statement',
                onGeneratePdf: () => PdfReportService.generateProfitAndLossPdf(report, filter),
              );
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('Print / PDF'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: pnlAsync.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        error: (e, s) => Center(child: Text('Error loading P&L: $e', style: const TextStyle(color: AppColors.error))),
        data: (pnl) => _buildPnlContent(context, pnl),
      ),
    );
  }

  Widget _buildPnlContent(BuildContext context, ProfitAndLossReport pnl) {
    final isGrossPositive = pnl.grossProfit >= 0;
    final isNetPositive = pnl.netProfit >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Summary KPI Strip
        Row(
          children: [
            Expanded(child: _buildMetricCard('SALES REVENUE', pnl.sales, Colors.blue.shade800, Icons.trending_up)),
            const SizedBox(width: 12),
            Expanded(child: _buildMetricCard('COGS', pnl.cogs, Colors.orange.shade800, Icons.shopping_bag_outlined)),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                isGrossPositive ? 'GROSS PROFIT' : 'GROSS LOSS',
                pnl.grossProfit.abs(),
                isGrossPositive ? Colors.green.shade800 : Colors.red.shade800,
                Icons.pie_chart_outline,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                isNetPositive ? 'NET PROFIT' : 'NET LOSS',
                pnl.netProfit.abs(),
                isNetPositive ? Colors.teal.shade800 : Colors.red.shade800,
                Icons.account_balance_wallet_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Two Cards: Trading Account and Net Profit Account
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 900;
            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildTradingCard(pnl)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildOperatingCard(pnl)),
                ],
              );
            }
            return Column(
              children: [
                _buildTradingCard(pnl),
                const SizedBox(height: 16),
                _buildOperatingCard(pnl),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricCard(String title, double amount, Color color, IconData icon) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              CurrencyUtils.formatCurrency(amount),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTradingCard(ProfitAndLossReport pnl) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'I. TRADING ACCOUNT (GROSS MARGIN)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
            ),
            const SizedBox(height: 8),
            const Divider(),
            _buildRow('Sales Turnover (Gross Revenue)', pnl.sales, isPositive: true),
            _buildRow('Direct Operating Incomes', pnl.directIncome, isPositive: true),
            const Divider(),
            _buildRow('Opening Stock Valuation', pnl.openingStock),
            _buildRow('Purchases Inward', pnl.purchases),
            _buildRow('Direct Expenses (Freight/Wages)', pnl.directExpenses),
            _buildRow('Less: Closing Stock Valuation', -pnl.closingStock, isDeduction: true),
            const Divider(),
            _buildRow('Cost of Goods Sold (COGS)', pnl.cogs, isBold: true, color: Colors.orange.shade900),
            const Divider(thickness: 1.5),
            _buildRow(
              pnl.grossProfit >= 0 ? 'GROSS PROFIT' : 'GROSS LOSS',
              pnl.grossProfit,
              isBold: true,
              isTotal: true,
              color: pnl.grossProfit >= 0 ? Colors.green.shade800 : Colors.red.shade800,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOperatingCard(ProfitAndLossReport pnl) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'II. OPERATING EXPENSES & NET PROFIT',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
            ),
            const SizedBox(height: 8),
            const Divider(),
            _buildRow('Gross Profit b/f', pnl.grossProfit, isBold: true),
            _buildRow('Indirect / Non-Operating Income', pnl.indirectIncome, isPositive: true),
            const Divider(),
            _buildRow('Operating Expenses (Total)', pnl.indirectExpenses),
            ...pnl.expenseBreakdown.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _buildRow('• ${e.key}', e.value, isSubItem: true),
                )),
            const Divider(thickness: 1.5),
            _buildRow(
              pnl.netProfit >= 0 ? 'NET OPERATING PROFIT' : 'NET OPERATING LOSS',
              pnl.netProfit,
              isBold: true,
              isTotal: true,
              color: pnl.netProfit >= 0 ? Colors.teal.shade800 : Colors.red.shade800,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(
    String label,
    double amount, {
    bool isBold = false,
    bool isPositive = false,
    bool isDeduction = false,
    bool isTotal = false,
    bool isSubItem = false,
    Color? color,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isSubItem ? 2 : 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 13 : (isSubItem ? 11 : 12),
              fontWeight: (isBold || isTotal) ? FontWeight.bold : FontWeight.normal,
              color: color ?? (isSubItem ? AppColors.textMuted : AppColors.textPrimary),
            ),
          ),
          Text(
            isDeduction ? '(${CurrencyUtils.formatCurrency(amount.abs())})' : CurrencyUtils.formatCurrency(amount),
            style: TextStyle(
              fontSize: isTotal ? 14 : (isSubItem ? 11 : 12),
              fontWeight: (isBold || isTotal) ? FontWeight.bold : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

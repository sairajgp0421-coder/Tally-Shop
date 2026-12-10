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

class BalanceSheetPage extends ConsumerWidget {
  const BalanceSheetPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(activeReportFilterProvider);
    final bsAsync = ref.watch(balanceSheetProvider(filter));
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'BALANCE SHEET',
      subtitle: 'Statement of Financial Position: Assets = Liabilities + Capital',
      breadcrumbs: const ['Home', 'Accounting', 'Balance Sheet'],
      isScrollable: true,
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: filter.dateTo,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
            );
            if (picked != null) {
              ref.read(activeReportFilterProvider.notifier).state =
                  filter.copyWith(dateTo: picked);
            }
          },
          icon: const Icon(Icons.event, size: 14),
          label: Text('As of ${dateFormat.format(filter.dateTo)}', style: const TextStyle(fontSize: 12)),
        ),
        const SizedBox(width: 8),
        bsAsync.maybeWhen(
          data: (report) => ElevatedButton.icon(
            onPressed: () {
              PdfPreviewDialog.show(
                context,
                title: 'Balance Sheet',
                onGeneratePdf: () => PdfReportService.generateBalanceSheetPdf(report, filter),
              );
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('Print / PDF'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: bsAsync.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        error: (e, s) => Center(child: Text('Error loading Balance Sheet: $e', style: const TextStyle(color: AppColors.error))),
        data: (bs) => _buildBalanceSheetContent(context, bs),
      ),
    );
  }

  Widget _buildBalanceSheetContent(BuildContext context, BalanceSheetReport bs) {
    final isBalanced = bs.isBalanced;
    final diff = (bs.totalAssets - bs.totalLiabilities).abs();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Accounting Equation Verification Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isBalanced ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: isBalanced ? Colors.green.shade300 : Colors.red.shade300),
          ),
          child: Row(
            children: [
              Icon(
                isBalanced ? Icons.check_circle : Icons.warning_amber_rounded,
                color: isBalanced ? Colors.green.shade800 : Colors.red.shade800,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isBalanced
                      ? 'ACCOUNTING EQUATION BALANCED: Total Assets (${CurrencyUtils.formatCurrency(bs.totalAssets)}) = Liabilities & Capital (${CurrencyUtils.formatCurrency(bs.totalLiabilities)})'
                      : 'EQUATION DISCREPANCY: Difference of ${CurrencyUtils.formatCurrency(diff)} between Assets and Liabilities/Equity',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isBalanced ? Colors.green.shade900 : Colors.red.shade900,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2-Column T-Format Balance Sheet
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 900;
            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildAssetsCard(bs)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildLiabilitiesCard(bs)),
                ],
              );
            }
            return Column(
              children: [
                _buildAssetsCard(bs),
                const SizedBox(height: 16),
                _buildLiabilitiesCard(bs),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildAssetsCard(BalanceSheetReport bs) {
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
              'ASSETS',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
            ),
            const SizedBox(height: 8),
            const Divider(),
            _buildSectionHeader('CURRENT ASSETS'),
            _buildRow('Cash-in-Hand', bs.cash),
            _buildRow('Bank Balances', bs.bank),
            _buildRow('Trade Receivables (Debtors)', bs.receivables),
            _buildRow('Closing Stock / Inventory Valuation', bs.inventory),
            _buildRow('Other Current Assets', bs.otherAssets),
            const SizedBox(height: 12),
            _buildSectionHeader('NON-CURRENT / FIXED ASSETS'),
            _buildRow('Fixed Assets (Equipment/Fixtures)', bs.fixedAssets),
            const Divider(thickness: 2),
            _buildRow('TOTAL ASSETS', bs.totalAssets, isTotal: true, color: Colors.blue.shade900),
          ],
        ),
      ),
    );
  }

  Widget _buildLiabilitiesCard(BalanceSheetReport bs) {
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
              'LIABILITIES & CAPITAL',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
            ),
            const SizedBox(height: 8),
            const Divider(),
            _buildSectionHeader('CURRENT & TERM LIABILITIES'),
            _buildRow('Trade Payables (Creditors)', bs.payables),
            _buildRow('Loans & Borrowings', bs.loans),
            _buildRow('Other Current Liabilities', bs.otherLiabilities),
            const SizedBox(height: 12),
            _buildSectionHeader('EQUITY & RESERVES'),
            _buildRow('Owner Capital / Shareholder Equity', bs.capital),
            _buildRow('Retained Earnings (Cumulative Net Profit)', bs.retainedEarnings),
            const Divider(thickness: 2),
            _buildRow('TOTAL LIABILITIES & EQUITY', bs.totalLiabilities, isTotal: true, color: Colors.indigo.shade900),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Text(
        title,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildRow(String label, double amount, {bool isTotal = false, Color? color}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isTotal ? 6 : 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isTotal ? 13 : 12,
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
                color: color ?? AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            CurrencyUtils.formatCurrency(amount),
            style: TextStyle(
              fontSize: isTotal ? 14 : 12,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

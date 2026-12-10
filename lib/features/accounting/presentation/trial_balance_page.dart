import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/page_container.dart';
import '../../reports/presentation/widgets/pdf_preview_dialog.dart';
import '../../reports/providers/reports_provider.dart';
import '../../reports/services/pdf_report_service.dart';

class TrialBalancePage extends ConsumerWidget {
  const TrialBalancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(activeReportFilterProvider);
    final trialAsync = ref.watch(trialBalanceProvider(filter));
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'TRIAL BALANCE',
      subtitle: 'Double-entry mathematical reconciliation of all ledger balances',
      breadcrumbs: const ['Home', 'Accounting', 'Trial Balance'],
      isScrollable: false,
      actions: [
        // Date Pickers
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

        // PDF & Print Button
        trialAsync.maybeWhen(
          data: (report) => ElevatedButton.icon(
            onPressed: () {
              PdfPreviewDialog.show(
                context,
                title: 'Trial Balance Report',
                onGeneratePdf: () => PdfReportService.generateTrialBalancePdf(report, filter),
              );
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('Print / PDF'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: Column(
        children: [
          // Reconciliation Status Banner
          trialAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (e, s) => Container(
              padding: const EdgeInsets.all(12),
              color: Colors.red.shade50,
              child: Text('Error loading Trial Balance: $e', style: const TextStyle(color: AppColors.error)),
            ),
            data: (report) {
              final isBalanced = report.isBalanced;
              final diff = (report.totalClosingDebit - report.totalClosingCredit).abs();

              return Card(
                color: isBalanced ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: isBalanced ? Colors.green.shade300 : Colors.red.shade300),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Icon(
                          isBalanced ? Icons.check_circle : Icons.warning_amber_rounded,
                          color: isBalanced ? Colors.green.shade800 : Colors.red.shade800,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          isBalanced
                              ? 'BOOKS RECONCILED: Total Closing Debit matches Total Closing Credit'
                              : 'IMBALANCE DETECTED: Variance of ${CurrencyUtils.formatCurrency(diff)} between Debit and Credit',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isBalanced ? Colors.green.shade900 : Colors.red.shade900,
                          ),
                        ),
                        const SizedBox(width: 24),
                        Text(
                          'Total Debit: ${CurrencyUtils.formatCurrency(report.totalClosingDebit)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          'Total Credit: ${CurrencyUtils.formatCurrency(report.totalClosingCredit)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),

          // Main Table
          Expanded(
            child: trialAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Center(child: Text('Error: $e')),
              data: (report) {
                if (report.rows.isEmpty) {
                  return const Card(
                    child: Center(child: Text('No active accounts found with movements.')),
                  );
                }

                return Card(
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 40,
                        dataRowMinHeight: 38,
                        dataRowMaxHeight: 42,
                        headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                        columns: const [
                          DataColumn(label: Text('ACCOUNT HEAD', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('GROUP / NATURE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('OPENING DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('OPENING CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('PERIOD DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('PERIOD CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('CLOSING DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.indigo))),
                          DataColumn(numeric: true, label: Text('CLOSING CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.teal))),
                        ],
                        rows: report.rows.map((r) {
                          return DataRow(
                            cells: [
                              DataCell(Text(r.accountName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                              DataCell(Text('${r.groupName} (${r.groupNature})', style: const TextStyle(fontSize: 11, color: AppColors.textMuted))),
                              DataCell(Text(r.openingDebit > 0 ? CurrencyUtils.formatCurrency(r.openingDebit) : '-', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(r.openingCredit > 0 ? CurrencyUtils.formatCurrency(r.openingCredit) : '-', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(r.periodDebit > 0 ? CurrencyUtils.formatCurrency(r.periodDebit) : '-', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(r.periodCredit > 0 ? CurrencyUtils.formatCurrency(r.periodCredit) : '-', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(
                                r.closingDebit > 0 ? CurrencyUtils.formatCurrency(r.closingDebit) : '-',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo),
                              )),
                              DataCell(Text(
                                r.closingCredit > 0 ? CurrencyUtils.formatCurrency(r.closingCredit) : '-',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal),
                              )),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

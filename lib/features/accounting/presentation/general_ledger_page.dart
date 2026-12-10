import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/report_models.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../../reports/presentation/widgets/pdf_preview_dialog.dart';
import '../../reports/providers/reports_provider.dart';
import '../../reports/services/pdf_report_service.dart';

class GeneralLedgerPage extends ConsumerStatefulWidget {
  final String? initialAccountId;
  const GeneralLedgerPage({super.key, this.initialAccountId});

  @override
  ConsumerState<GeneralLedgerPage> createState() => _GeneralLedgerPageState();
}

class _GeneralLedgerPageState extends ConsumerState<GeneralLedgerPage> {
  String? _selectedAccountId;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.initialAccountId;
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(activeReportFilterProvider);
    final accountsAsync = ref.watch(accountsNotifierProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy');

    // Auto-select initial or first account
    final accounts = accountsAsync.value ?? [];
    if (_selectedAccountId == null && accounts.isNotEmpty) {
      _selectedAccountId = accounts.first.id;
    }

    final activeFilter = filter.copyWith(accountId: _selectedAccountId);
    final statementAsync = _selectedAccountId == null
        ? null
        : ref.watch(ledgerStatementProvider(activeFilter));

    return PageContainer(
      title: 'GENERAL LEDGER ACCOUNT STATEMENT',
      subtitle: 'Chronological postings, debit, credit and running balance',
      breadcrumbs: const ['Home', 'Accounting', 'Ledger'],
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

        // PDF Print
        statementAsync?.maybeWhen(
          data: (report) => ElevatedButton.icon(
            onPressed: () {
              PdfPreviewDialog.show(
                context,
                title: 'Ledger Statement - ${report.accountName}',
                onGeneratePdf: () => PdfReportService.generateLedgerPdf(report, activeFilter),
              );
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('Print / PDF'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
          orElse: () => const SizedBox.shrink(),
        ) ?? const SizedBox.shrink(),
      ],
      child: Column(
        children: [
          // Filter Selector Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: const BorderSide(color: AppColors.borderLight),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Text('Select Account Head:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedAccountId,
                      hint: const Text('Choose an account head'),
                      items: accounts.map((acc) {
                        return DropdownMenuItem<String>(
                          value: acc.id,
                          child: Text('${acc.name} (${acc.code ?? "ACC"})', style: const TextStyle(fontSize: 13)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedAccountId = val);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Ledger Table / Results
          Expanded(
            child: statementAsync == null
                ? const Center(child: Text('Please select an account head to view statement.'))
                : statementAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, s) => Center(child: Text('Error loading statement: $e', style: const TextStyle(color: AppColors.error))),
                    data: (report) => _buildLedgerStatementView(context, report, dateFormat),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerStatementView(BuildContext context, LedgerStatementReport report, DateFormat dateFormat) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Ribbon
          Container(
            padding: const EdgeInsets.all(12),
            color: AppColors.backgroundLight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Account: ${report.accountName} (${report.accountCode})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
                ),
                Text(
                  'Opening Balance: ${CurrencyUtils.formatCurrency(report.openingBalance)} ${report.openingBalanceType}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Table of entries
          Expanded(
            child: report.entries.isEmpty
                ? const Center(child: Text('No transaction entries found for this account in selected period.'))
                : SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 38,
                        dataRowMinHeight: 36,
                        dataRowMaxHeight: 40,
                        headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                        columns: const [
                          DataColumn(label: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('VOUCHER #', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('TYPE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('PARTICULARS / NARRATION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('DEBIT (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('CREDIT (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('RUNNING BAL (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        ],
                        rows: report.entries.map((e) {
                          final isDr = e.runningBalance >= 0;
                          return DataRow(
                            cells: [
                              DataCell(Text(dateFormat.format(e.date), style: const TextStyle(fontSize: 11))),
                              DataCell(Text(e.voucherNo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11))),
                              DataCell(Text(e.voucherType, style: const TextStyle(fontSize: 11))),
                              DataCell(
                                SizedBox(
                                  width: 250,
                                  child: Text(
                                    e.narration != null && e.narration!.isNotEmpty
                                        ? '${e.particular} (${e.narration})'
                                        : e.particular,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                              DataCell(Text(e.debit > 0 ? CurrencyUtils.formatCurrency(e.debit) : '-', style: const TextStyle(fontSize: 11))),
                              DataCell(Text(e.credit > 0 ? CurrencyUtils.formatCurrency(e.credit) : '-', style: const TextStyle(fontSize: 11))),
                              DataCell(Text(
                                '${CurrencyUtils.formatCurrency(e.runningBalance.abs())} ${isDr ? "DR" : "CR"}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  color: isDr ? Colors.indigo : Colors.teal,
                                ),
                              )),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
          ),
          const Divider(height: 1),

          // Footer Strip with Totals and Closing Balance
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFFF1F5F9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'PERIOD TOTALS: Debit: ${CurrencyUtils.formatCurrency(report.totalDebit)} | Credit: ${CurrencyUtils.formatCurrency(report.totalCredit)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                Text(
                  'CLOSING BALANCE: ${CurrencyUtils.formatCurrency(report.closingBalance)} ${report.closingBalanceType}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

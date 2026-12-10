import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/page_container.dart';
import 'widgets/pdf_preview_dialog.dart';
import '../providers/reports_provider.dart';
import '../services/pdf_report_service.dart';

class PartyFinancialSummaryPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const PartyFinancialSummaryPage({super.key, this.onNavigate});

  @override
  ConsumerState<PartyFinancialSummaryPage> createState() => _PartyFinancialSummaryPageState();
}

class _PartyFinancialSummaryPageState extends ConsumerState<PartyFinancialSummaryPage> {
  String _selectedReportType = 'ALL'; // 'ALL', 'CUSTOMER', 'SUPPLIER'
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(activeReportFilterProvider);
    final partyReportAsync = ref.watch(
      partyFinancialSummaryProvider((params: filter, reportType: _selectedReportType)),
    );
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'PARTY FINANCIAL SUMMARY',
      subtitle: 'Consolidated customer receivables, supplier payables & ledger movements (One Party = One Ledger)',
      breadcrumbs: const ['Home', 'Reports', 'Party Financial Summary'],
      isScrollable: false,
      actions: [
        // Date range picker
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

        // PDF & Print
        partyReportAsync.maybeWhen(
          data: (report) => ElevatedButton.icon(
            onPressed: () {
              PdfPreviewDialog.show(
                context,
                title: '${report.reportType} Financial Summary',
                onGeneratePdf: () => PdfReportService.generatePartyFinancialSummaryPdf(report, filter),
              );
            },
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('Export PDF / Print'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: Column(
        children: [
          // Filter & KPI Banner
          Row(
            children: [
              // Segmented Filter
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All Parties'), icon: Icon(Icons.people_outline, size: 16)),
                  ButtonSegment(value: 'CUSTOMER', label: Text('Customers'), icon: Icon(Icons.person_outline, size: 16)),
                  ButtonSegment(value: 'SUPPLIER', label: Text('Suppliers'), icon: Icon(Icons.local_shipping_outlined, size: 16)),
                ],
                selected: {_selectedReportType},
                onSelectionChanged: (set) {
                  setState(() => _selectedReportType = set.first);
                },
              ),
              const SizedBox(width: 16),
              // Search input
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by party name, phone, or GSTIN...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                setState(() => _searchController.clear());
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Summary Metrics Cards
          partyReportAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (error, stack) => const SizedBox.shrink(),
            data: (report) {
              return Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'TOTAL SALES',
                      report.totalSales,
                      Colors.blue.shade800,
                      Icons.trending_up,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      'TOTAL PURCHASES',
                      report.totalPurchases,
                      Colors.orange.shade800,
                      Icons.shopping_bag_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      'RECEIPTS COLLECTED',
                      report.totalReceipts,
                      Colors.teal.shade800,
                      Icons.arrow_downward,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      'PAYMENTS MADE',
                      report.totalPayments,
                      Colors.purple.shade800,
                      Icons.arrow_upward,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      'TOTAL OUTSTANDING DUE',
                      report.totalOutstandingDue,
                      Colors.red.shade800,
                      Icons.pending_actions_outlined,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Main Table
          Expanded(
            child: partyReportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, s) => Center(child: Text('Error loading Party Summary: $e')),
              data: (report) {
                final query = _searchController.text.trim().toLowerCase();
                final filteredRows = report.rows.where((r) {
                  if (query.isEmpty) return true;
                  return r.contactName.toLowerCase().contains(query) ||
                      (r.mobile != null && r.mobile!.toLowerCase().contains(query)) ||
                      (r.gstin != null && r.gstin!.toLowerCase().contains(query));
                }).toList();

                if (filteredRows.isEmpty) {
                  return const Card(
                    child: Center(child: Text('No party records match the selected criteria.')),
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
                          DataColumn(label: Text('PARTY NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('TYPE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('OPENING DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('OPENING CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('PERIOD DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('PERIOD CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('CLOSING DR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.indigo))),
                          DataColumn(numeric: true, label: Text('CLOSING CR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.teal))),
                          DataColumn(numeric: true, label: Text('OUTSTANDING DUE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.red))),
                          DataColumn(label: Text('ACTIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        ],
                        rows: [
                          ...filteredRows.map((r) {
                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    r.contactName,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: r.contactType == 'CUSTOMER'
                                          ? Colors.blue.shade50
                                          : (r.contactType == 'SUPPLIER' ? Colors.orange.shade50 : Colors.purple.shade50),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      r.contactType,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: r.contactType == 'CUSTOMER'
                                            ? Colors.blue.shade900
                                            : (r.contactType == 'SUPPLIER' ? Colors.orange.shade900 : Colors.purple.shade900),
                                      ),
                                    ),
                                  ),
                                ),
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
                                DataCell(Text(
                                  r.outstandingDue > 0 ? CurrencyUtils.formatCurrency(r.outstandingDue) : '₹0.00',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: r.outstandingDue > 0 ? Colors.red.shade900 : Colors.green.shade800,
                                  ),
                                )),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'View Party Ledger (A9)',
                                        icon: const Icon(Icons.book_outlined, size: 16),
                                        onPressed: () {
                                          widget.onNavigate?.call('/accounting/party-ledger');
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'View Bill-wise Outstanding (A8)',
                                        icon: const Icon(Icons.pending_actions_outlined, size: 16),
                                        onPressed: () {
                                          widget.onNavigate?.call('/accounting/outstanding');
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }),
                          // Totals Row
                          DataRow(
                            color: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                            cells: [
                              const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primaryHeader))),
                              DataCell(Text('${filteredRows.length} Parties', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted))),
                              DataCell(Text(CurrencyUtils.formatCurrency(report.totalOpeningDebit), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                              DataCell(Text(CurrencyUtils.formatCurrency(report.totalOpeningCredit), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                              DataCell(Text(CurrencyUtils.formatCurrency(report.totalPeriodDebit), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                              DataCell(Text(CurrencyUtils.formatCurrency(report.totalPeriodCredit), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                              DataCell(Text(
                                CurrencyUtils.formatCurrency(report.totalClosingDebit),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo),
                              )),
                              DataCell(Text(
                                CurrencyUtils.formatCurrency(report.totalClosingCredit),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal),
                              )),
                              DataCell(Text(
                                CurrencyUtils.formatCurrency(report.totalOutstandingDue),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.red),
                              )),
                              const DataCell(SizedBox.shrink()),
                            ],
                          ),
                        ],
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

  Widget _buildMetricCard(String title, double amount, Color color, IconData icon) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              CurrencyUtils.formatCurrency(amount),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

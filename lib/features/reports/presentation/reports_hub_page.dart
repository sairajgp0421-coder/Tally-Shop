import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/report_models.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/page_container.dart';
import '../presentation/widgets/pdf_preview_dialog.dart';
import '../providers/reports_provider.dart';
import '../services/pdf_report_service.dart';

class ReportsHubPage extends ConsumerStatefulWidget {
  const ReportsHubPage({super.key});

  @override
  ConsumerState<ReportsHubPage> createState() => _ReportsHubPageState();
}

class _ReportsHubPageState extends ConsumerState<ReportsHubPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedRegisterType = 'SALE';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(activeReportFilterProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'BUSINESS REPORTING & REGISTERS HUB',
      subtitle: 'Voucher registers, customer receivables, supplier payables and stock summaries',
      breadcrumbs: const ['Home', 'Reports'],
      isScrollable: false,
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
      ],
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            labelColor: AppColors.primaryHeader,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.primaryHeader,
            tabs: const [
              Tab(text: 'VOUCHER REGISTERS', icon: Icon(Icons.menu_book, size: 18)),
              Tab(text: 'PARTY OUTSTANDING', icon: Icon(Icons.people_alt_outlined, size: 18)),
              Tab(text: 'INVENTORY VALUATION', icon: Icon(Icons.inventory_2_outlined, size: 18)),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRegistersTab(filter, dateFormat),
                _buildPartyOutstandingTab(filter),
                _buildInventoryReportsTab(filter),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB 1: REGISTERS
  // --------------------------------------------------------------------------
  Widget _buildRegistersTab(ReportFilterParams filter, DateFormat dateFormat) {
    final regAsync = ref.watch(
      registerReportProvider((params: filter, registerType: _selectedRegisterType)),
    );

    return Column(
      children: [
        // Sub-selector chip row
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildRegisterChip('Sales Register', 'SALE'),
                  _buildRegisterChip('Purchase Register', 'PURCHASE'),
                  _buildRegisterChip('Receipt Register', 'RECEIPT'),
                  _buildRegisterChip('Payment Register', 'PAYMENT'),
                  _buildRegisterChip('Expense Register', 'EXPENSE'),
                  _buildRegisterChip('Journal Register', 'JOURNAL'),
                  _buildRegisterChip('Credit Note', 'CREDIT_NOTE'),
                  _buildRegisterChip('Debit Note', 'DEBIT_NOTE'),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Table Content
        Expanded(
          child: regAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Center(child: Text('Error: $e')),
            data: (register) => Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${register.registerType} REGISTER (${register.rows.length} Vouchers)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primaryHeader),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            PdfPreviewDialog.show(
                              context,
                              title: '${register.registerType} Register',
                              onGeneratePdf: () => PdfReportService.generateRegisterPdf(register, filter),
                            );
                          },
                          icon: const Icon(Icons.picture_as_pdf, size: 14),
                          label: const Text('Export PDF / Print', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: register.rows.isEmpty
                        ? const Center(child: Text('No vouchers found matching this filter.'))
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
                                  DataColumn(label: Text('PARTY / ACCOUNT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('MODE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(numeric: true, label: Text('TAXABLE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(numeric: true, label: Text('TAX (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(numeric: true, label: Text('TOTAL (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                ],
                                rows: register.rows.map((r) {
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(dateFormat.format(r.date), style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(r.voucherNo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                      DataCell(Text(r.partyName, style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(r.paymentMode, style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(CurrencyUtils.formatCurrency(r.subtotal), style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(CurrencyUtils.formatCurrency(r.tax), style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(CurrencyUtils.formatCurrency(r.totalAmount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                      DataCell(Text(r.status, style: const TextStyle(fontSize: 11, color: Colors.green))),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                  ),
                  const Divider(height: 1),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: const Color(0xFFF1F5F9),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Taxable Total: ${CurrencyUtils.formatCurrency(register.totalSubtotal)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        Text('Tax Total: ${CurrencyUtils.formatCurrency(register.totalTax)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        Text('GRAND TOTAL: ${CurrencyUtils.formatCurrency(register.grandTotal)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterChip(String label, String type) {
    final isSel = _selectedRegisterType == type;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 11, fontWeight: isSel ? FontWeight.bold : FontWeight.normal)),
        selected: isSel,
        selectedColor: AppColors.primary.withAlpha(40),
        onSelected: (val) {
          if (val) setState(() => _selectedRegisterType = type);
        },
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB 2: PARTY OUTSTANDING
  // --------------------------------------------------------------------------
  Widget _buildPartyOutstandingTab(ReportFilterParams filter) {
    final custAsync = ref.watch(partyOutstandingProvider((params: filter, contactType: 'CUSTOMER')));
    final suppAsync = ref.watch(partyOutstandingProvider((params: filter, contactType: 'SUPPLIER')));

    return SingleChildScrollView(
      child: Column(
        children: [
          custAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (e, s) => Center(child: Text('Error: $e')),
            data: (cust) => _buildPartyCard('CUSTOMER RECEIVABLES (SUNDRY DEBTORS)', cust, filter, true),
          ),
          const SizedBox(height: 16),
          suppAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (e, s) => Center(child: Text('Error: $e')),
            data: (supp) => _buildPartyCard('SUPPLIER PAYABLES (SUNDRY CREDITORS)', supp, filter, false),
          ),
        ],
      ),
    );
  }

  Widget _buildPartyCard(String title, PartyOutstandingReport report, ReportFilterParams filter, bool isCustomer) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader)),
                    const SizedBox(height: 2),
                    Text(
                      'Total Outstanding Due: ${CurrencyUtils.formatCurrency(report.totalOutstanding)}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isCustomer ? Colors.indigo.shade900 : Colors.red.shade900),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    PdfPreviewDialog.show(
                      context,
                      title: title,
                      onGeneratePdf: () => PdfReportService.generatePartyOutstandingPdf(report, filter),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf, size: 14),
                  label: const Text('Export PDF / Print', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                ),
              ],
            ),
            const Divider(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 38,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 40,
                headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                columns: const [
                  DataColumn(label: Text('PARTY NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(label: Text('MOBILE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(label: Text('GSTIN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(numeric: true, label: Text('OPENING (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(numeric: true, label: Text('BILLED (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(numeric: true, label: Text('PAID (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  DataColumn(numeric: true, label: Text('OUTSTANDING DUE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                ],
                rows: report.rows.map((r) {
                  return DataRow(
                    cells: [
                      DataCell(Text(r.contactName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11))),
                      DataCell(Text(r.mobile ?? '-', style: const TextStyle(fontSize: 11))),
                      DataCell(Text(r.gstin ?? '-', style: const TextStyle(fontSize: 11))),
                      DataCell(Text(CurrencyUtils.formatCurrency(r.openingBalance), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(CurrencyUtils.formatCurrency(r.totalInvoiced), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(CurrencyUtils.formatCurrency(r.totalPaid), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(
                        CurrencyUtils.formatCurrency(r.outstandingBalance),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: r.outstandingBalance > 0 ? (isCustomer ? Colors.indigo : Colors.red) : Colors.black,
                        ),
                      )),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB 3: INVENTORY VALUATION
  // --------------------------------------------------------------------------
  Widget _buildInventoryReportsTab(ReportFilterParams filter) {
    final stockAsync = ref.watch(stockSummaryReportProvider(filter));

    return SingleChildScrollView(
      child: stockAsync.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        error: (e, s) => Center(child: Text('Error: $e')),
        data: (stockRows) {
          final totalVal = stockRows.fold(0.0, (sum, r) => sum + r.totalValue);

          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: const BorderSide(color: AppColors.borderLight),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'STOCK VALUATION & CLOSING INVENTORY',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Total Inventory Value: ${CurrencyUtils.formatCurrency(totalVal)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          PdfPreviewDialog.show(
                            context,
                            title: 'Stock Summary Report',
                            onGeneratePdf: () => PdfReportService.generateStockSummaryPdf(stockRows, filter),
                          );
                        },
                        icon: const Icon(Icons.picture_as_pdf, size: 14),
                        label: const Text('Export PDF / Print', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 38,
                      dataRowMinHeight: 36,
                      dataRowMaxHeight: 40,
                      headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                      columns: const [
                        DataColumn(label: Text('PRODUCT NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(label: Text('SKU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(label: Text('CATEGORY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(label: Text('UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(numeric: true, label: Text('CLOSING QTY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(numeric: true, label: Text('AVG COST (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        DataColumn(numeric: true, label: Text('TOTAL VALUATION (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      ],
                      rows: stockRows.map((r) {
                        return DataRow(
                          cells: [
                            DataCell(Text(r.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11))),
                            DataCell(Text(r.sku ?? '-', style: const TextStyle(fontSize: 11))),
                            DataCell(Text(r.categoryName, style: const TextStyle(fontSize: 11))),
                            DataCell(Text(r.unitName, style: const TextStyle(fontSize: 11))),
                            DataCell(Text(
                              '${r.closingQty.toStringAsFixed(1)} ${r.unitName}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: r.closingQty <= r.minimumStock ? Colors.red : Colors.black,
                              ),
                            )),
                            DataCell(Text(CurrencyUtils.formatCurrency(r.averageCost), style: const TextStyle(fontSize: 11))),
                            DataCell(Text(
                              CurrencyUtils.formatCurrency(r.totalValue),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.blue),
                            )),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

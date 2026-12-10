import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/register_models.dart';
import '../../../core/models/report_models.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../../reports/presentation/widgets/pdf_preview_dialog.dart';
import '../../reports/services/pdf_report_service.dart';
import '../providers/voucher_provider.dart';
import 'widgets/voucher_details_dialog.dart';

class DayBookPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const DayBookPage({super.key, this.onNavigate});

  @override
  ConsumerState<DayBookPage> createState() => _DayBookPageState();
}

class _DayBookPageState extends ConsumerState<DayBookPage> {
  late DateTime _fromDate;
  late DateTime _toDate;
  String? _selectedContactId;
  String _selectedVoucherType = 'ALL';
  String _selectedStatus = 'POSTED';
  final _searchController = TextEditingController();

  bool _isLoading = false;
  DayBookReportData? _reportData;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Default to Today
    _fromDate = DateTime(now.year, now.month, now.day);
    _toDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDayBook());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDayBook() async {
    setState(() => _isLoading = true);
    final repo = ref.read(voucherRepositoryProvider);

    try {
      final res = await repo.getDayBook(
        companyId: '00000000-0000-0000-0000-000000000001',
        fromDate: _fromDate,
        toDate: _toDate,
        contactId: _selectedContactId,
        voucherTypeFilter: _selectedVoucherType,
        statusFilter: _selectedStatus,
        searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
      );
      if (mounted) {
        setState(() {
          _reportData = res;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load Day Book: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _applyDatePreset(String preset) {
    final now = DateTime.now();
    DateTime start;
    DateTime end;

    switch (preset) {
      case 'TODAY':
        start = DateTime(now.year, now.month, now.day);
        end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case 'YESTERDAY':
        final yest = now.subtract(const Duration(days: 1));
        start = DateTime(yest.year, yest.month, yest.day);
        end = DateTime(yest.year, yest.month, yest.day, 23, 59, 59);
        break;
      case 'THIS_WEEK':
        final monday = now.subtract(Duration(days: now.weekday - 1));
        start = DateTime(monday.year, monday.month, monday.day);
        end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case 'THIS_MONTH':
        start = DateTime(now.year, now.month, 1);
        end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        break;
      case 'THIS_FY':
        final startYear = now.month >= 4 ? now.year : now.year - 1;
        start = DateTime(startYear, 4, 1);
        end = DateTime(startYear + 1, 3, 31, 23, 59, 59);
        break;
      default:
        return;
    }

    setState(() {
      _fromDate = start;
      _toDate = end;
    });
    _loadDayBook();
  }

  Future<void> _showVoucherDetails(String voucherId) async {
    final repo = ref.read(voucherRepositoryProvider);
    try {
      final v = await repo.getVoucherById(voucherId);
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => VoucherDetailsDialog(voucher: v),
        );
      }
    } catch (_) {}
  }

  void _navigateToPartyLedger(String? contactId) {
    if (contactId == null || contactId.isEmpty) return;
    if (widget.onNavigate != null) {
      widget.onNavigate!('/accounting/party-ledger?contactId=$contactId');
    }
  }

  Color _getVoucherTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'SALE':
      case 'SALES':
        return Colors.green.shade700;
      case 'PURCHASE':
      case 'PURCHASES':
        return Colors.blue.shade700;
      case 'RECEIPT':
        return Colors.teal.shade700;
      case 'PAYMENT':
        return Colors.orange.shade800;
      case 'JOURNAL':
        return Colors.purple.shade700;
      case 'CONTRA':
        return Colors.indigo.shade700;
      case 'EXPENSE':
        return Colors.deepOrange.shade700;
      case 'DEBIT_NOTE':
        return Colors.brown.shade700;
      case 'CREDIT_NOTE':
        return Colors.cyan.shade800;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final partiesAsync = ref.watch(partiesNotifierProvider);
    final parties = partiesAsync.value ?? [];
    final df = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'DAY BOOK (DAILY TRANSACTION JOURNAL)',
      subtitle: 'Chronological business-wide double-entry journal of accounting vouchers with Dr/Cr balancing',
      breadcrumbs: const ['Home', 'Accounting', 'Day Book'],
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Today',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('TODAY'),
        ),
        const SizedBox(width: 6),
        AppButton(
          label: 'Yesterday',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('YESTERDAY'),
        ),
        const SizedBox(width: 6),
        AppButton(
          label: 'This Week',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('THIS_WEEK'),
        ),
        const SizedBox(width: 6),
        AppButton(
          label: 'This Month',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('THIS_MONTH'),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: DateTimeRange(start: _fromDate, end: _toDate),
            );
            if (picked != null) {
              setState(() {
                _fromDate = picked.start;
                _toDate = DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59);
              });
              _loadDayBook();
            }
          },
          icon: const Icon(Icons.calendar_month, size: 14),
          label: Text(
            '${df.format(_fromDate)} → ${df.format(_toDate)}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 8),
        AppButton(
          label: 'Export PDF / Print',
          icon: Icons.picture_as_pdf_outlined,
          variant: AppButtonVariant.secondary,
          onPressed: () {
            if (_reportData == null || _reportData!.entries.isEmpty) return;
            final regReport = RegisterReport(
              registerType: 'DAY BOOK',
              rows: _reportData!.entries.map((e) {
                return RegisterRow(
                  voucherId: e.id,
                  voucherNo: e.voucherNo,
                  voucherType: e.voucherType,
                  date: e.voucherDate,
                  partyName: e.contactName ?? e.particulars,
                  subtotal: e.totalAmount,
                  tax: 0.0,
                  totalAmount: e.totalAmount,
                  status: e.status,
                  referenceNo: e.referenceNo,
                  narration: e.particulars,
                );
              }).toList(),
              totalSubtotal: _reportData!.totalDebit,
              totalTax: 0.0,
              grandTotal: _reportData!.totalDebit,
            );
            final filter = ReportFilterParams(
              dateFrom: _fromDate,
              dateTo: _toDate,
            );
            PdfPreviewDialog.show(
              context,
              title: 'Day Book (${df.format(_fromDate)} to ${df.format(_toDate)})',
              onGeneratePdf: () => PdfReportService.generateRegisterPdf(regReport, filter),
            );
          },
        ),
      ],
      child: Column(
        children: [
          // Filter Bar
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: AppColors.borderLight),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  // Voucher Type Filter
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedVoucherType,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Voucher Type',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'ALL', child: Text('All Types')),
                        DropdownMenuItem(value: 'SALE', child: Text('Sales Invoice')),
                        DropdownMenuItem(value: 'PURCHASE', child: Text('Purchase Bill')),
                        DropdownMenuItem(value: 'RECEIPT', child: Text('Receipt')),
                        DropdownMenuItem(value: 'PAYMENT', child: Text('Payment')),
                        DropdownMenuItem(value: 'JOURNAL', child: Text('Journal')),
                        DropdownMenuItem(value: 'CONTRA', child: Text('Contra')),
                        DropdownMenuItem(value: 'EXPENSE', child: Text('Expense')),
                        DropdownMenuItem(value: 'DEBIT_NOTE', child: Text('Debit Note')),
                        DropdownMenuItem(value: 'CREDIT_NOTE', child: Text('Credit Note')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedVoucherType = val);
                          _loadDayBook();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Party Filter
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String?>(
                      initialValue: _selectedContactId,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Filter Party',
                        prefixIcon: Icon(Icons.people_outline, size: 18),
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Parties'),
                        ),
                        ...parties.map((p) => DropdownMenuItem<String?>(
                              value: p.id,
                              child: Text('${p.name} (${p.contactType.name.toUpperCase()})', overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedContactId = val);
                        _loadDayBook();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Status Filter
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedStatus,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'POSTED', child: Text('Posted')),
                        DropdownMenuItem(value: 'ALL', child: Text('All (Inc. Cancelled)')),
                        DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled Only')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedStatus = val);
                          _loadDayBook();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Search Box
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search Voucher #, Ref, Party...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  _loadDayBook();
                                },
                              )
                            : null,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      onSubmitted: (_) => _loadDayBook(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh Day Book',
                    onPressed: _loadDayBook,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // KPI Summary Cards
          if (_reportData != null) _buildSummaryCards(_reportData!),
          const SizedBox(height: 8),

          // Table Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reportData == null || _reportData!.entries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.menu_book, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'No transactions recorded for the selected period & filters.',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Record transactions or widen your date range to view daily entries here.',
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      )
                    : Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: AppColors.borderLight),
                        ),
                        child: AppTable(
                          columns: const [
                            DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Voucher #', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Particulars / Party', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Ref #', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Debit (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                            DataColumn(label: Text('Credit (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                          ],
                          rows: _reportData!.entries.map((e) {
                            final isCancelled = e.status == 'CANCELLED';
                            return DataRow(
                              color: WidgetStateProperty.resolveWith<Color?>((states) {
                                if (isCancelled) return Colors.red.shade50.withValues(alpha: 0.5);
                                return null;
                              }),
                              cells: [
                                DataCell(Text(AppFormatters.formatDate(e.voucherDate), style: const TextStyle(fontSize: 12))),
                                DataCell(
                                  InkWell(
                                    onTap: () => _showVoucherDetails(e.id),
                                    child: Text(
                                      e.voucherNo,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primaryHeader,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _getVoucherTypeColor(e.voucherType).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: _getVoucherTypeColor(e.voucherType).withValues(alpha: 0.4)),
                                    ),
                                    child: Text(
                                      e.voucherType,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _getVoucherTypeColor(e.voucherType),
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  e.contactId != null
                                      ? InkWell(
                                          onTap: () => _navigateToPartyLedger(e.contactId),
                                          child: Text(
                                            e.particulars,
                                            style: const TextStyle(
                                              color: AppColors.primaryHeader,
                                              fontWeight: FontWeight.w500,
                                              decoration: TextDecoration.underline,
                                            ),
                                          ),
                                        )
                                      : Text(e.particulars, style: const TextStyle(fontSize: 12)),
                                ),
                                DataCell(Text(e.referenceNo ?? '—', style: const TextStyle(fontSize: 12))),
                                DataCell(
                                  Text(
                                    AppFormatters.formatCurrency(e.debitAmount),
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    AppFormatters.formatCurrency(e.creditAmount),
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isCancelled ? Colors.red.shade100 : Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      e.status,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isCancelled ? Colors.red.shade900 : Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.visibility_outlined, size: 16),
                                        tooltip: 'View Voucher Details',
                                        onPressed: () => _showVoucherDetails(e.id),
                                      ),
                                      if (e.contactId != null)
                                        IconButton(
                                          icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
                                          tooltip: 'Party Ledger',
                                          onPressed: () => _navigateToPartyLedger(e.contactId),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
          ),
          const SizedBox(height: 8),

          // Daily Balancing Reconciliation Strip
          if (_reportData != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(6),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.balance, color: Colors.amberAccent, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Day Book Double-Entry Reconciliation:',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(width: 24),
                    Row(
                      children: [
                        Text(
                          'Total Debit: ${AppFormatters.formatCurrency(_reportData!.totalDebit)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(width: 24),
                        Text(
                          'Total Credit: ${AppFormatters.formatCurrency(_reportData!.totalCredit)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(width: 24),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _reportData!.reconciles ? Colors.green : Colors.red,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _reportData!.reconciles ? 'MATCHED (Dr = Cr)' : 'UNMATCHED',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards(DayBookReportData data) {
    return Row(
      children: [
        _buildMetricCard('TOTAL TRANSACTIONS', '${data.totalCount}', Icons.receipt_long, Colors.blueGrey),
        const SizedBox(width: 10),
        _buildMetricCard('TOTAL DEBIT', AppFormatters.formatCurrency(data.totalDebit), Icons.arrow_downward, Colors.indigo),
        const SizedBox(width: 10),
        _buildMetricCard('TOTAL CREDIT', AppFormatters.formatCurrency(data.totalCredit), Icons.arrow_upward, Colors.teal),
        const SizedBox(width: 10),
        _buildMetricCard(
          'DOUBLE-ENTRY STATUS',
          data.reconciles ? 'BALANCED' : 'UNBALANCED',
          Icons.verified_outlined,
          data.reconciles ? Colors.green : Colors.red,
        ),
      ],
    );
  }

  Widget _buildMetricCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.borderLight),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

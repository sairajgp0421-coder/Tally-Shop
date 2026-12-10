import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/register_models.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../../transactions/presentation/widgets/voucher_details_dialog.dart';
import '../../transactions/providers/voucher_provider.dart';

class SalesRegisterPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const SalesRegisterPage({super.key, this.onNavigate});

  @override
  ConsumerState<SalesRegisterPage> createState() => _SalesRegisterPageState();
}

class _SalesRegisterPageState extends ConsumerState<SalesRegisterPage> {
  late DateTime _fromDate;
  late DateTime _toDate;
  String? _selectedCustomerId;
  String _selectedStatus = 'POSTED';
  final _searchController = TextEditingController();

  bool _isLoading = false;
  RegisterReportData? _reportData;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Default to This Month
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRegister());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRegister() async {
    setState(() => _isLoading = true);
    final repo = ref.read(voucherRepositoryProvider);

    try {
      final res = await repo.getSalesRegister(
        companyId: '00000000-0000-0000-0000-000000000001',
        fromDate: _fromDate,
        toDate: _toDate,
        contactId: _selectedCustomerId,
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
          SnackBar(content: Text('Failed to load sales register: $e'), backgroundColor: Colors.red),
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
    _loadRegister();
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

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersNotifierProvider);
    final customers = customersAsync.value ?? [];

    final df = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'SALES REGISTER',
      subtitle: 'Authoritative register of customer sales invoices, taxable turnover, output taxes and collection status',
      breadcrumbs: const ['Home', 'Accounting', 'Sales Register'],
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Today',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('TODAY'),
        ),
        const SizedBox(width: 6),
        AppButton(
          label: 'This Month',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('THIS_MONTH'),
        ),
        const SizedBox(width: 6),
        AppButton(
          label: 'This FY',
          variant: AppButtonVariant.secondary,
          onPressed: () => _applyDatePreset('THIS_FY'),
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
              _loadRegister();
            }
          },
          icon: const Icon(Icons.calendar_month, size: 14),
          label: Text(
            '${df.format(_fromDate)} → ${df.format(_toDate)}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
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
                  // Customer Dropdown
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String?>(
                      initialValue: _selectedCustomerId,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Filter Customer',
                        prefixIcon: Icon(Icons.people_outline, size: 18),
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Customers'),
                        ),
                        ...customers.map((c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(c.name, overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedCustomerId = val);
                        _loadRegister();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Status Dropdown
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
                          _loadRegister();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Search Box
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search Invoice #, Customer, Ref...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  _loadRegister();
                                },
                              )
                            : null,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      onSubmitted: (_) => _loadRegister(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh Register',
                    onPressed: _loadRegister,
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
                            Icon(Icons.point_of_sale_outlined, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text(
                              'No sales invoices found for the selected period & filters.',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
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
                            DataColumn(label: Text('Invoice #', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Customer', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Ref #', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Taxable (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                            DataColumn(label: Text('Tax (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                            DataColumn(label: Text('Total (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                            DataColumn(label: Text('Receivable (₹)', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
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
                                  InkWell(
                                    onTap: () => _navigateToPartyLedger(e.partyId),
                                    child: Text(
                                      e.partyName,
                                      style: const TextStyle(
                                        color: AppColors.primaryHeader,
                                        fontWeight: FontWeight.w500,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(Text(e.referenceNo ?? '—', style: const TextStyle(fontSize: 12))),
                                DataCell(Text(AppFormatters.formatCurrency(e.taxableAmount))),
                                DataCell(Text(AppFormatters.formatCurrency(e.taxAmount))),
                                DataCell(
                                  Text(
                                    AppFormatters.formatCurrency(e.totalAmount),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                DataCell(
                                  e.isFullySettled
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: Colors.green.shade300),
                                          ),
                                          child: const Text('Settled', style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold)),
                                        )
                                      : Text(
                                          AppFormatters.formatCurrency(e.outstandingAmount),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: e.isOverdue ? Colors.red : Colors.green.shade800,
                                          ),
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
                                        tooltip: 'View Sales Invoice',
                                        onPressed: () => _showVoucherDetails(e.id),
                                      ),
                                      if (e.partyId != null)
                                        IconButton(
                                          icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
                                          tooltip: 'Party Ledger',
                                          onPressed: () => _navigateToPartyLedger(e.partyId),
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
        ],
      ),
    );
  }

  Widget _buildSummaryCards(RegisterReportData data) {
    return Row(
      children: [
        _buildMetricCard('INVOICES COUNT', '${data.totalDocuments}', Icons.description_outlined, Colors.blueGrey),
        const SizedBox(width: 8),
        _buildMetricCard('TAXABLE SALES', AppFormatters.formatCurrency(data.totalTaxable), Icons.calculate_outlined, AppColors.primaryHeader),
        const SizedBox(width: 8),
        _buildMetricCard('OUTPUT TAX (GST)', AppFormatters.formatCurrency(data.totalTax), Icons.account_balance_outlined, Colors.purple),
        const SizedBox(width: 8),
        _buildMetricCard('TOTAL SALES', AppFormatters.formatCurrency(data.totalValue), Icons.point_of_sale_outlined, Colors.green.shade800),
        const SizedBox(width: 8),
        _buildMetricCard('RECEIVABLE PENDING', AppFormatters.formatCurrency(data.totalOutstanding), Icons.pending_actions_outlined, Colors.orange.shade800),
      ],
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                  Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

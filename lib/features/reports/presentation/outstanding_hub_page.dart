import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/billwise_outstanding.dart';
import '../../../core/models/contact.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../../transactions/providers/voucher_provider.dart';

class OutstandingHubPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const OutstandingHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<OutstandingHubPage> createState() => _OutstandingHubPageState();
}

class _OutstandingHubPageState extends ConsumerState<OutstandingHubPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();

  String _statusFilter = 'ALL'; // ALL, UNPAID, PARTIALLY_PAID, FULLY_PAID, OVERDUE
  String? _selectedContactId;

  bool _isLoading = false;
  OutstandingSummary _summary = const OutstandingSummary();
  List<BillWiseOutstandingItem> _customerItems = [];
  List<BillWiseOutstandingItem> _supplierItems = [];

  static const String _defaultCompanyId = '00000000-0000-0000-0000-000000000001';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    _loadOutstandingData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOutstandingData() async {
    setState(() => _isLoading = true);
    final repo = ref.read(voucherRepositoryProvider);

    try {
      final summary = await repo.getOutstandingSummary(companyId: _defaultCompanyId);
      final cust = await repo.getBillWiseOutstanding(
        companyId: _defaultCompanyId,
        voucherType: 'SALE',
        contactId: _selectedContactId,
        statusFilter: _statusFilter,
      );
      final supp = await repo.getBillWiseOutstanding(
        companyId: _defaultCompanyId,
        voucherType: 'PURCHASE',
        contactId: _selectedContactId,
        statusFilter: _statusFilter,
      );

      if (mounted) {
        setState(() {
          _summary = summary;
          _customerItems = cust;
          _supplierItems = supp;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSettlementHistory(BillWiseOutstandingItem item) {
    showDialog(
      context: context,
      builder: (ctx) => _BillSettlementHistoryDialog(
        item: item,
        companyId: _defaultCompanyId,
        onNavigate: widget.onNavigate,
        onSettlementChanged: _loadOutstandingData,
      ),
    );
  }

  List<BillWiseOutstandingItem> _filterItems(List<BillWiseOutstandingItem> items) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return items;

    return items.where((item) {
      final matchNo = item.voucherNo.toLowerCase().contains(query);
      final matchParty = item.contactName.toLowerCase().contains(query);
      final matchRef = item.referenceNo?.toLowerCase().contains(query) ?? false;
      return matchNo || matchParty || matchRef;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(partiesNotifierProvider);
    final isCustomerTab = _tabController.index == 0;
    final currentList = _filterItems(isCustomerTab ? _customerItems : _supplierItems);

    return PageContainer(
      title: 'Bill-wise Outstanding',
      subtitle: 'Real-time receivable & payable tracking with partial settlement history',
      breadcrumbs: const ['Home', 'Accounting', 'Bill-wise Outstanding'],
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Refresh',
          icon: Icons.refresh,
          variant: AppButtonVariant.secondary,
          onPressed: _isLoading ? null : _loadOutstandingData,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. KPI Summary Cards
          _buildSummaryCards(),
          const SizedBox(height: 16),

          // 2. Tabs & Filters Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TabBar(
                        controller: _tabController,
                        labelColor: AppColors.primary,
                        unselectedLabelColor: AppColors.textMuted,
                        indicatorColor: AppColors.primary,
                        indicatorWeight: 3,
                        tabs: [
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.call_received, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Customer Receivables (${_customerItems.length})',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.call_made, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Supplier Payables (${_supplierItems.length})',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    // Search box
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by Party, Invoice/Bill #, or Ref...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Party Filter
                    Expanded(
                      flex: 3,
                      child: contactsAsync.when(
                        data: (contacts) {
                          final eligibleContacts = contacts.where((c) {
                            if (isCustomerTab) {
                              return c.contactType == ContactType.customer || c.contactType == ContactType.both;
                            } else {
                              return c.contactType == ContactType.supplier || c.contactType == ContactType.both;
                            }
                          }).toList();

                          final isSelectedEligible = eligibleContacts.any((c) => c.id == _selectedContactId);
                          final effectiveContactId = isSelectedEligible ? _selectedContactId : null;

                          return DropdownButtonFormField<String?>(
                            initialValue: effectiveContactId,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: isCustomerTab ? 'Filter Customer' : 'Filter Supplier',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            items: [
                              const DropdownMenuItem(value: null, child: Text('All Parties')),
                              ...eligibleContacts.map((c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name, overflow: TextOverflow.ellipsis),
                                  )),
                            ],
                            onChanged: (val) {
                              setState(() => _selectedContactId = val);
                              _loadOutstandingData();
                            },
                          );
                        },
                        loading: () => const SizedBox(height: 38),
                        error: (_, _) => const SizedBox(height: 38),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Status Filter
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: _statusFilter,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: 'Settlement Status',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'ALL', child: Text('All Statuses')),
                          DropdownMenuItem(value: 'UNPAID', child: Text('Unpaid Only')),
                          DropdownMenuItem(value: 'PARTIALLY_PAID', child: Text('Partially Paid')),
                          DropdownMenuItem(value: 'FULLY_PAID', child: Text('Fully Settled')),
                          DropdownMenuItem(value: 'OVERDUE', child: Text('Overdue Only')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _statusFilter = val);
                            _loadOutstandingData();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Outstanding Data Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : currentList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_outline, size: 48, color: Colors.green.shade300),
                            const SizedBox(height: 12),
                            Text(
                              isCustomerTab
                                  ? 'No outstanding customer receivables matching filter.'
                                  : 'No outstanding supplier payables matching filter.',
                              style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SingleChildScrollView(
                            child: AppTable(
                              columns: const [
                                DataColumn(label: Text('PARTY NAME')),
                                DataColumn(label: Text('DOC NO')),
                                DataColumn(label: Text('BILL DATE')),
                                DataColumn(label: Text('DUE DATE')),
                                DataColumn(label: Text('ORIGINAL (₹)'), numeric: true),
                                DataColumn(label: Text('SETTLED (₹)'), numeric: true),
                                DataColumn(label: Text('OUTSTANDING (₹)'), numeric: true),
                                DataColumn(label: Text('STATUS')),
                                DataColumn(label: Text('OVERDUE')),
                                DataColumn(label: Text('ACTIONS')),
                              ],
                              rows: currentList.map((item) {
                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        item.contactName,
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        item.voucherNo,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                      ),
                                    ),
                                    DataCell(Text(AppFormatters.formatDate(item.voucherDate))),
                                    DataCell(
                                      Text(
                                        item.dueDate != null ? AppFormatters.formatDate(item.dueDate!) : '-',
                                        style: TextStyle(
                                          color: item.isOverdue ? AppColors.error : null,
                                          fontWeight: item.isOverdue ? FontWeight.bold : null,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text(AppFormatters.formatCurrency(item.originalAmount))),
                                    DataCell(
                                      Text(
                                        AppFormatters.formatCurrency(item.settledAmount),
                                        style: TextStyle(
                                          color: item.settledAmount > 0 ? Colors.green.shade700 : null,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        AppFormatters.formatCurrency(item.outstandingAmount),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: item.outstandingAmount > 0
                                              ? (isCustomerTab ? Colors.indigo.shade900 : Colors.red.shade900)
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                    DataCell(_buildStatusBadge(item.status)),
                                    DataCell(_buildOverdueBadge(item.isOverdue, item.daysOverdue)),
                                    DataCell(
                                      IconButton(
                                        icon: const Icon(Icons.history, size: 20, color: AppColors.primary),
                                        tooltip: 'View Settlement History',
                                        onPressed: () => _showSettlementHistory(item),
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Row(
      children: [
        // Receivables Card
        Expanded(
          child: _buildKpiCard(
            title: 'CUSTOMER RECEIVABLES',
            amount: _summary.totalCustomerReceivable,
            subtext: '${_summary.unpaidInvoicesCount} unpaid invoices',
            badgeText: _summary.overdueCustomerReceivable > 0
                ? '${AppFormatters.formatCurrency(_summary.overdueCustomerReceivable)} overdue'
                : 'Zero overdue',
            badgeColor: _summary.overdueCustomerReceivable > 0 ? AppColors.error : AppColors.success,
            icon: Icons.call_received,
            accentColor: Colors.indigo,
          ),
        ),
        const SizedBox(width: 12),

        // Payables Card
        Expanded(
          child: _buildKpiCard(
            title: 'SUPPLIER PAYABLES',
            amount: _summary.totalSupplierPayable,
            subtext: '${_summary.unpaidBillsCount} unpaid bills',
            badgeText: _summary.overdueSupplierPayable > 0
                ? '${AppFormatters.formatCurrency(_summary.overdueSupplierPayable)} overdue'
                : 'Zero overdue',
            badgeColor: _summary.overdueSupplierPayable > 0 ? AppColors.error : AppColors.success,
            icon: Icons.call_made,
            accentColor: Colors.deepOrange,
          ),
        ),
        const SizedBox(width: 12),

        // Net Working Position Card
        Expanded(
          child: _buildKpiCard(
            title: 'NET OUTSTANDING POSITION',
            amount: _summary.netPosition.abs(),
            subtext: _summary.netPosition >= 0 ? 'Net Inflow Position' : 'Net Outflow Position',
            badgeText: _summary.netPosition >= 0 ? 'Positive Surplus' : 'Net Liability',
            badgeColor: _summary.netPosition >= 0 ? AppColors.success : Colors.purple,
            icon: Icons.account_balance,
            accentColor: _summary.netPosition >= 0 ? Colors.teal : Colors.purple,
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String title,
    required double amount,
    required String subtext,
    required String badgeText,
    required Color badgeColor,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
              ),
              Icon(icon, size: 20, color: accentColor),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppFormatters.formatCurrency(amount),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: accentColor),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(subtext, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color fg;
    String label;

    switch (status.toUpperCase()) {
      case 'FULLY_PAID':
        bg = AppColors.success.withValues(alpha: 0.1);
        fg = AppColors.success;
        label = 'FULLY SETTLED';
        break;
      case 'PARTIALLY_PAID':
        bg = Colors.amber.shade100;
        fg = Colors.amber.shade900;
        label = 'PARTIAL';
        break;
      case 'UNPAID':
      default:
        bg = AppColors.error.withValues(alpha: 0.1);
        fg = AppColors.error;
        label = 'UNPAID';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildOverdueBadge(bool isOverdue, int days) {
    if (!isOverdue) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(4)),
        child: const Text('ON TIME', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold)),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
      child: Text(
        '$days DAYS OVERDUE',
        style: const TextStyle(color: AppColors.error, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// Dialog presenting the full settlement history and allocations for a bill/invoice.
class _BillSettlementHistoryDialog extends ConsumerStatefulWidget {
  final BillWiseOutstandingItem item;
  final String companyId;
  final ValueChanged<String>? onNavigate;
  final VoidCallback onSettlementChanged;

  const _BillSettlementHistoryDialog({
    required this.item,
    required this.companyId,
    this.onNavigate,
    required this.onSettlementChanged,
  });

  @override
  ConsumerState<_BillSettlementHistoryDialog> createState() => _BillSettlementHistoryDialogState();
}

class _BillSettlementHistoryDialogState extends ConsumerState<_BillSettlementHistoryDialog> {
  bool _isLoading = true;
  List<BillSettlementHistoryItem> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final repo = ref.read(voucherRepositoryProvider);
    try {
      final res = await repo.getBillSettlementHistory(
        companyId: widget.companyId,
        voucherId: widget.item.voucherId,
      );
      if (mounted) {
        setState(() {
          _history = res;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isCustomer = item.voucherType == 'SALE';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 750, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isCustomer ? Icons.receipt_long : Icons.inventory_2,
                            color: AppColors.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${isCustomer ? "Sales Invoice" : "Purchase Bill"} Settlement History',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Document No: ${item.voucherNo}  |  Party: ${item.contactName}',
                        style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Summary Info Bar
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildInfoColumn('Bill Date', AppFormatters.formatDate(item.voucherDate)),
                    _buildInfoColumn(
                      'Due Date',
                      item.dueDate != null ? AppFormatters.formatDate(item.dueDate!) : '-',
                    ),
                    _buildInfoColumn('Original Amount', AppFormatters.formatCurrency(item.originalAmount)),
                    _buildInfoColumn(
                      isCustomer ? 'Received' : 'Paid',
                      AppFormatters.formatCurrency(item.settledAmount),
                      color: Colors.green.shade800,
                    ),
                    _buildInfoColumn(
                      'Outstanding',
                      AppFormatters.formatCurrency(item.outstandingAmount),
                      color: item.outstandingAmount > 0 ? AppColors.error : Colors.grey,
                      isBold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                'Allocated Settlements:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),

              // Allocation History Table
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _history.isEmpty
                        ? Center(
                            child: Text(
                              'No settlement vouchers allocated yet for this document.',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                          )
                        : SingleChildScrollView(
                            child: AppTable(
                              columns: const [
                                DataColumn(label: Text('DATE')),
                                DataColumn(label: Text('VOUCHER NO')),
                                DataColumn(label: Text('TYPE')),
                                DataColumn(label: Text('MODE')),
                                DataColumn(label: Text('REFERENCE')),
                                DataColumn(label: Text('ALLOCATED (₹)'), numeric: true),
                              ],
                              rows: _history.map((h) {
                                return DataRow(
                                  cells: [
                                    DataCell(Text(AppFormatters.formatDate(h.settlementDate))),
                                    DataCell(Text(h.settlementVoucherNo, style: const TextStyle(fontWeight: FontWeight.w600))),
                                    DataCell(Text(h.settlementType)),
                                    DataCell(Text(h.paymentMode ?? '-')),
                                    DataCell(Text(h.referenceNo ?? '-')),
                                    DataCell(
                                      Text(
                                        AppFormatters.formatCurrency(h.allocatedAmount),
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
              ),
              const SizedBox(height: 16),

              // Bottom Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    label: 'Close',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  if (item.outstandingAmount > 0.001) ...[
                    const SizedBox(width: 8),
                    AppButton(
                      label: isCustomer ? 'Record Receipt' : 'Record Payment',
                      icon: isCustomer ? Icons.call_received : Icons.call_made,
                      variant: AppButtonVariant.primary,
                      onPressed: () {
                        Navigator.of(context).pop();
                        final route = isCustomer ? '/transactions/receipt' : '/transactions/payment';
                        widget.onNavigate?.call(route);
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoColumn(String label, String value, {Color? color, bool isBold = false}) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

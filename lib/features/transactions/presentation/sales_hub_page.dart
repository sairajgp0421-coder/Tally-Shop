import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/voucher.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/voucher_provider.dart';
import 'widgets/voucher_details_dialog.dart';

class SalesHubPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const SalesHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<SalesHubPage> createState() => _SalesHubPageState();
}

class _SalesHubPageState extends ConsumerState<SalesHubPage> {
  final _searchController = TextEditingController();
  String _selectedTypeFilter = 'ALL'; // ALL, CREDIT, CASH, BANK
  String _selectedStatusFilter = 'ALL'; // ALL, POSTED, DRAFT, CANCELLED

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showVoucherDetails(Voucher voucher) {
    showDialog(
      context: context,
      builder: (_) => VoucherDetailsDialog(voucher: voucher),
    );
  }

  Future<void> _confirmCancelVoucher(Voucher voucher) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.error),
            const SizedBox(width: 8),
            Text('Cancel Sales Invoice ${voucher.voucherNo}?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancelling this posted sales invoice will restore outward inventory by creating compensating inward stock movements and mark the transaction cancelled in the audit log.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason for Cancellation *',
                hintText: 'e.g. Order cancelled by buyer, wrong customer billing, billing revision',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Invoice'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Please enter a cancellation reason')),
                );
                return;
              }
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Confirm Cancellation', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final repo = ref.read(voucherRepositoryProvider);
        await repo.cancelVoucher(voucher.id, reasonController.text.trim());
        ref.invalidate(vouchersListProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Sales Invoice ${voucher.voucherNo} cancelled and stock restored.'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to cancel invoice: $e'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vouchersAsync = ref.watch(vouchersListProvider);

    return PageContainer(
      title: 'Sales Register (F8)',
      subtitle: 'Customer invoices, output GST, stock-out movements, and customer receivables ledger',
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Day Book',
          icon: Icons.today,
          variant: AppButtonVariant.secondary,
          onPressed: () => widget.onNavigate?.call('/accounting/day-book'),
        ),
        const SizedBox(width: 8),
        AppButton(
          label: 'New Sales Invoice (F8)',
          icon: Icons.point_of_sale,
          variant: AppButtonVariant.primary,
          onPressed: () => widget.onNavigate?.call('/transactions/sale'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. KPI Summary Cards
          vouchersAsync.maybeWhen(
            data: (vouchers) => _buildKpiRow(vouchers),
            orElse: () => const SizedBox(height: 70),
          ),
          const SizedBox(height: 16),

          // 2. Filter Toolbar
          _buildFilterToolbar(),
          const SizedBox(height: 12),

          // 3. Sales Table
          Expanded(
            child: vouchersAsync.when(
              data: (allVouchers) {
                // Filter specifically for SALE vouchers
                var sales = allVouchers.where((v) => v.voucherType == 'SALE').toList();

                // Sales Type Filter
                if (_selectedTypeFilter != 'ALL') {
                  sales = sales.where((v) {
                    final type = v.salesType ?? 'CREDIT';
                    return type.toUpperCase() == _selectedTypeFilter;
                  }).toList();
                }

                // Status Filter
                if (_selectedStatusFilter != 'ALL') {
                  sales = sales.where((v) => v.status.toUpperCase() == _selectedStatusFilter).toList();
                }

                // Search query
                final query = _searchController.text.trim().toLowerCase();
                if (query.isNotEmpty) {
                  sales = sales.where((v) =>
                      v.voucherNo.toLowerCase().contains(query) ||
                      (v.contactName?.toLowerCase().contains(query) ?? false) ||
                      (v.referenceNo?.toLowerCase().contains(query) ?? false) ||
                      (v.narration?.toLowerCase().contains(query) ?? false)).toList();
                }

                if (sales.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'No Sales Invoices found matching the current filters.',
                          style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          label: 'Create New Sales Invoice',
                          icon: Icons.add,
                          onPressed: () => widget.onNavigate?.call('/transactions/sale'),
                        ),
                      ],
                    ),
                  );
                }

                return AppTable(
                  columns: const [
                    DataColumn(label: Text('DATE')),
                    DataColumn(label: Text('INVOICE #')),
                    DataColumn(label: Text('CUSTOMER PARTY')),
                    DataColumn(label: Text('SALES TYPE')),
                    DataColumn(label: Text('STATUS')),
                    DataColumn(label: Text('SUBTOTAL (₹)', textAlign: TextAlign.right)),
                    DataColumn(label: Text('TAX (₹)', textAlign: TextAlign.right)),
                    DataColumn(label: Text('GRAND TOTAL (₹)', textAlign: TextAlign.right)),
                    DataColumn(label: Text('ACTIONS')),
                  ],
                  rows: sales.map((voucher) {
                    final sType = voucher.salesType ?? 'CREDIT';
                    final isPosted = voucher.status == 'POSTED';
                    final isDraft = voucher.status == 'DRAFT';

                    return DataRow(
                      cells: [
                        DataCell(Text(AppFormatters.formatDate(voucher.voucherDate))),
                        DataCell(
                          InkWell(
                            onTap: () => _showVoucherDetails(voucher),
                            child: Text(
                              voucher.voucherNo,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryHeader,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  voucher.contactName ?? (sType == 'CASH' ? 'Cash Customer' : '—'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (voucher.contactType == 'BOTH')
                                Container(
                                  margin: const EdgeInsets.only(left: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: Colors.purple.shade50,
                                    borderRadius: BorderRadius.circular(3),
                                    border: Border.all(color: Colors.purple.shade200),
                                  ),
                                  child: Text(
                                    'BOTH',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.purple.shade800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DataCell(_buildTypeBadge(sType)),
                        DataCell(_buildStatusBadge(voucher.status)),
                        DataCell(Text(AppFormatters.formatCurrency(voucher.subtotal ?? (voucher.totalAmount - (voucher.taxAmount ?? 0.0))))),
                        DataCell(Text(AppFormatters.formatCurrency(voucher.taxAmount ?? 0.0))),
                        DataCell(
                          Text(
                            AppFormatters.formatCurrency(voucher.totalAmount),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.visibility, size: 18, color: AppColors.primaryHeader),
                                tooltip: 'View Details',
                                onPressed: () => _showVoucherDetails(voucher),
                              ),
                              if (isPosted)
                                IconButton(
                                  icon: const Icon(Icons.cancel_outlined, size: 18, color: AppColors.error),
                                  tooltip: 'Cancel Invoice & Restore Stock',
                                  onPressed: () => _confirmCancelVoucher(voucher),
                                ),
                              if (isDraft)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(3),
                                    border: Border.all(color: Colors.orange.shade200),
                                  ),
                                  child: const Text('DRAFT', style: TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Failed to load sales: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiRow(List<Voucher> allVouchers) {
    final sales = allVouchers.where((v) => v.voucherType == 'SALE' && v.status == 'POSTED').toList();
    final totalSales = sales.fold<double>(0.0, (s, v) => s + v.totalAmount);
    final creditSales = sales.where((v) => (v.salesType ?? 'CREDIT') == 'CREDIT').fold<double>(0.0, (s, v) => s + v.totalAmount);
    final totalTax = sales.fold<double>(0.0, (s, v) => s + (v.taxAmount ?? 0.0));

    return Row(
      children: [
        Expanded(child: _buildSummaryCard('Total Sales (Gross)', AppFormatters.formatCurrency(totalSales), Icons.shopping_bag, AppColors.primaryHeader)),
        const SizedBox(width: 12),
        Expanded(child: _buildSummaryCard('Credit Receivables', AppFormatters.formatCurrency(creditSales), Icons.account_balance_wallet, Colors.teal)),
        const SizedBox(width: 12),
        Expanded(child: _buildSummaryCard('Output GST Collected', AppFormatters.formatCurrency(totalTax), Icons.receipt_long, Colors.indigo)),
        const SizedBox(width: 12),
        Expanded(child: _buildSummaryCard('Posted Invoices', '${sales.length}', Icons.check_circle_outline, AppColors.success)),
      ],
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          // Search box
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 36,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by invoice #, customer, reference...',
                  hintStyle: const TextStyle(fontSize: 12),
                  prefixIcon: const Icon(Icons.search, size: 16, color: AppColors.textMuted),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 14),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: const BorderSide(color: AppColors.borderLight)),
                ),
                style: const TextStyle(fontSize: 12),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Sales Type chips
          const Text('Type:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
          const SizedBox(width: 6),
          ...['ALL', 'CREDIT', 'CASH', 'BANK'].map((type) {
            final isSelected = _selectedTypeFilter == type;
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FilterChip(
                label: Text(type, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedTypeFilter = type),
                selectedColor: AppColors.primaryHeader.withValues(alpha: 0.15),
                checkmarkColor: AppColors.primaryHeader,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            );
          }),
          const SizedBox(width: 16),

          // Status chips
          const Text('Status:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
          const SizedBox(width: 6),
          ...['ALL', 'POSTED', 'DRAFT', 'CANCELLED'].map((status) {
            final isSelected = _selectedStatusFilter == status;
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FilterChip(
                label: Text(status, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedStatusFilter = status),
                selectedColor: Colors.blueGrey.shade100,
                checkmarkColor: AppColors.primaryHeader,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTypeBadge(String type) {
    Color bg;
    Color fg;
    switch (type.toUpperCase()) {
      case 'CREDIT':
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade800;
        break;
      case 'CASH':
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        break;
      case 'BANK':
        bg = Colors.purple.shade50;
        fg = Colors.purple.shade800;
        break;
      default:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(3), border: Border.all(color: fg.withValues(alpha: 0.3))),
      child: Text(type, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg)),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color fg;
    switch (status.toUpperCase()) {
      case 'POSTED':
        bg = Colors.green.shade50;
        fg = AppColors.success;
        break;
      case 'DRAFT':
        bg = Colors.orange.shade50;
        fg = Colors.orange.shade800;
        break;
      case 'CANCELLED':
        bg = Colors.red.shade50;
        fg = AppColors.error;
        break;
      default:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(3), border: Border.all(color: fg.withValues(alpha: 0.3))),
      child: Text(status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}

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

class ReceiptsHubPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const ReceiptsHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<ReceiptsHubPage> createState() => _ReceiptsHubPageState();
}

class _ReceiptsHubPageState extends ConsumerState<ReceiptsHubPage> {
  final _searchController = TextEditingController();
  String _selectedModeFilter = 'ALL'; // ALL, CASH, BANK, CHEQUE, UPI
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
            Text('Cancel Receipt ${voucher.voucherNo}?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancelling this posted receipt will release any invoice allocations, reverse cash/bank inflows, and restore the customer receivable.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason for Cancellation *',
                hintText: 'e.g. Dishonored cheque, payment reversal, wrong account',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Receipt'),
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
              content: Text('Receipt voucher ${voucher.voucherNo} has been cancelled.'),
              backgroundColor: AppColors.warning,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to cancel receipt: $e'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vouchersAsync = ref.watch(vouchersListProvider);

    return PageContainer(
      title: 'Receipt Register',
      subtitle: 'Record incoming customer receipts, settle sales invoices, and manage cash & bank collections',
      breadcrumbs: const ['Home', 'Transactions', 'Receipts'],
      isScrollable: false,
      actions: [
        AppButton(
          label: 'New Receipt (F6)',
          icon: Icons.add,
          variant: AppButtonVariant.primary,
          onPressed: () {
            if (widget.onNavigate != null) {
              widget.onNavigate!('/transactions/receipt');
            }
          },
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Metric Summary Cards
          vouchersAsync.maybeWhen(
            data: (vouchers) => _buildSummaryCards(vouchers),
            orElse: () => const SizedBox(height: 80),
          ),
          const SizedBox(height: 16),

          // 2. Filters Bar
          _buildFilterBar(),
          const SizedBox(height: 14),

          // 3. Receipts Table
          Expanded(
            child: vouchersAsync.when(
              data: (vouchers) {
                final filtered = _filterVouchers(vouchers);
                return _buildReceiptsTable(filtered);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text('Error loading receipts: $err', style: const TextStyle(color: AppColors.error)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards(List<Voucher> vouchers) {
    final receipts = vouchers.where((v) => v.voucherType == 'RECEIPT').toList();
    final posted = receipts.where((v) => v.status == 'POSTED').toList();
    final totalReceived = posted.fold<double>(0.0, (sum, v) => sum + v.totalAmount);
    final bankReceived = posted
        .where((v) => (v.paymentMode ?? 'BANK').toUpperCase() != 'CASH')
        .fold<double>(0.0, (sum, v) => sum + v.totalAmount);
    final cashReceived = posted
        .where((v) => (v.paymentMode ?? '').toUpperCase() == 'CASH')
        .fold<double>(0.0, (sum, v) => sum + v.totalAmount);
    final draftsCount = receipts.where((v) => v.status == 'DRAFT').length;

    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            title: 'Total Collected',
            value: AppFormatters.formatCurrency(totalReceived),
            subtitle: '${posted.length} posted receipts',
            color: AppColors.success,
            icon: Icons.account_balance_wallet_outlined,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _MetricCard(
            title: 'Bank Collections',
            value: AppFormatters.formatCurrency(bankReceived),
            subtitle: 'Net Banking / NEFT / UPI',
            color: AppColors.info,
            icon: Icons.account_balance_outlined,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _MetricCard(
            title: 'Cash Inflow',
            value: AppFormatters.formatCurrency(cashReceived),
            subtitle: 'Cash Counter Inflow',
            color: AppColors.primary,
            icon: Icons.attach_money_outlined,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _MetricCard(
            title: 'Draft Receipts',
            value: draftsCount.toString(),
            subtitle: 'Unposted receipts',
            color: draftsCount > 0 ? AppColors.warning : Colors.grey,
            icon: Icons.edit_note_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search receipt no, customer name, reference, UTR...',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
                border: InputBorder.none,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 16),
          // Mode filter
          DropdownButton<String>(
            value: _selectedModeFilter,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('All Modes')),
              DropdownMenuItem(value: 'BANK', child: Text('Bank / Online')),
              DropdownMenuItem(value: 'CASH', child: Text('Cash Only')),
              DropdownMenuItem(value: 'CHEQUE', child: Text('Cheque')),
              DropdownMenuItem(value: 'UPI', child: Text('UPI / QR')),
            ],
            onChanged: (val) => setState(() => _selectedModeFilter = val ?? 'ALL'),
          ),
          const SizedBox(width: 16),
          // Status filter
          DropdownButton<String>(
            value: _selectedStatusFilter,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('All Statuses')),
              DropdownMenuItem(value: 'POSTED', child: Text('Posted')),
              DropdownMenuItem(value: 'DRAFT', child: Text('Draft')),
              DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled')),
            ],
            onChanged: (val) => setState(() => _selectedStatusFilter = val ?? 'ALL'),
          ),
        ],
      ),
    );
  }

  List<Voucher> _filterVouchers(List<Voucher> vouchers) {
    final query = _searchController.text.trim().toLowerCase();

    return vouchers.where((v) {
      if (v.voucherType != 'RECEIPT') return false;

      // Status filter
      if (_selectedStatusFilter != 'ALL' && v.status != _selectedStatusFilter) {
        return false;
      }

      // Mode filter
      if (_selectedModeFilter != 'ALL') {
        final mode = (v.paymentMode ?? 'BANK').toUpperCase();
        if (mode != _selectedModeFilter) return false;
      }

      // Search query
      if (query.isNotEmpty) {
        final vNo = v.voucherNo.toLowerCase();
        final cName = (v.contactName ?? '').toLowerCase();
        final ref = (v.referenceNo ?? '').toLowerCase();
        final narr = (v.narration ?? '').toLowerCase();
        if (!vNo.contains(query) &&
            !cName.contains(query) &&
            !ref.contains(query) &&
            !narr.contains(query)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Widget _buildReceiptsTable(List<Voucher> vouchers) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: AppTable(
        columns: const [
          DataColumn(label: Text('DATE')),
          DataColumn(label: Text('RECEIPT #')),
          DataColumn(label: Text('RECEIVED FROM (CUSTOMER)')),
          DataColumn(label: Text('MODE / INTO')),
          DataColumn(label: Text('REFERENCE / UTR')),
          DataColumn(label: Text('AMOUNT (₹)'), numeric: true),
          DataColumn(label: Text('STATUS')),
          DataColumn(label: Text('ACTIONS')),
        ],
        rows: vouchers.map((voucher) {
          final isCancelled = voucher.status == 'CANCELLED';
          final isDraft = voucher.status == 'DRAFT';

          return DataRow(
            cells: [
              DataCell(
                Text(
                  AppFormatters.formatDate(voucher.voucherDate),
                  style: TextStyle(
                    decoration: isCancelled ? TextDecoration.lineThrough : null,
                    color: isCancelled ? Colors.grey : AppColors.textPrimary,
                  ),
                ),
              ),
              DataCell(
                Text(
                  voucher.voucherNo,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
                ),
              ),
              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      voucher.contactName ?? 'Direct Income / Customer',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        decoration: isCancelled ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (voucher.contactType != null)
                      Text(
                        voucher.contactType!,
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                      ),
                  ],
                ),
              ),
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (voucher.paymentMode ?? 'BANK').toUpperCase() == 'CASH'
                        ? AppColors.success.withValues(alpha: 0.1)
                        : AppColors.info.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    voucher.paymentMode ?? 'BANK',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: (voucher.paymentMode ?? 'BANK').toUpperCase() == 'CASH'
                          ? AppColors.success
                          : AppColors.info,
                    ),
                  ),
                ),
              ),
              DataCell(Text(voucher.referenceNo ?? '—', style: const TextStyle(fontSize: 12))),
              DataCell(
                Text(
                  AppFormatters.formatCurrency(voucher.totalAmount),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    decoration: isCancelled ? TextDecoration.lineThrough : null,
                    color: isCancelled ? Colors.grey : AppColors.textPrimary,
                  ),
                ),
              ),
              DataCell(_buildStatusBadge(voucher.status)),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.visibility_outlined, size: 18, color: AppColors.primary),
                      tooltip: 'View Receipt Details',
                      onPressed: () => _showVoucherDetails(voucher),
                    ),
                    if (!isCancelled && !isDraft)
                      IconButton(
                        icon: const Icon(Icons.cancel_outlined, size: 18, color: AppColors.error),
                        tooltip: 'Cancel Receipt Voucher',
                        onPressed: () => _confirmCancelVoucher(voucher),
                      ),
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    Color bg;
    switch (status.toUpperCase()) {
      case 'POSTED':
        color = AppColors.success;
        bg = AppColors.success.withValues(alpha: 0.1);
        break;
      case 'DRAFT':
        color = AppColors.warning;
        bg = AppColors.warning.withValues(alpha: 0.1);
        break;
      case 'CANCELLED':
        color = AppColors.error;
        bg = AppColors.error.withValues(alpha: 0.1);
        break;
      default:
        color = Colors.grey;
        bg = Colors.grey.withValues(alpha: 0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

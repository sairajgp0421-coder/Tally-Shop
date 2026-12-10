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

class PurchasesHubPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const PurchasesHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<PurchasesHubPage> createState() => _PurchasesHubPageState();
}

class _PurchasesHubPageState extends ConsumerState<PurchasesHubPage> {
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
            Text('Cancel Purchase ${voucher.voucherNo}?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancelling this posted purchase bill will reverse the recorded inward stock movements and mark the transaction cancelled in the audit log.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason for Cancellation *',
                hintText: 'e.g. Returned to vendor, duplicate entry, billing error',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Bill'),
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
              content: Text('Purchase ${voucher.voucherNo} cancelled and stock reversed.'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to cancel voucher: $e'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vouchersAsync = ref.watch(vouchersListProvider);

    return PageContainer(
      title: 'Purchases Register (F9)',
      subtitle: 'Supplier bills, input GST, stock-in movements, and supplier payables ledger',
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
          label: 'New Purchase Bill (F9)',
          icon: Icons.add_shopping_cart,
          variant: AppButtonVariant.primary,
          onPressed: () => widget.onNavigate?.call('/transactions/purchase'),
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

          // 3. Purchase Table
          Expanded(
            child: vouchersAsync.when(
              data: (allVouchers) {
                // Filter specifically for PURCHASE vouchers
                var purchases = allVouchers.where((v) => v.voucherType == 'PURCHASE').toList();

                // Purchase Type Filter
                if (_selectedTypeFilter != 'ALL') {
                  purchases = purchases.where((v) {
                    final type = v.purchaseType ?? 'CREDIT';
                    return type.toUpperCase() == _selectedTypeFilter;
                  }).toList();
                }

                // Status Filter
                if (_selectedStatusFilter != 'ALL') {
                  purchases = purchases.where((v) => v.status.toUpperCase() == _selectedStatusFilter).toList();
                }

                // Search query
                final query = _searchController.text.trim().toLowerCase();
                if (query.isNotEmpty) {
                  purchases = purchases.where((v) =>
                      v.voucherNo.toLowerCase().contains(query) ||
                      (v.contactName?.toLowerCase().contains(query) ?? false) ||
                      (v.referenceNo?.toLowerCase().contains(query) ?? false) ||
                      (v.narration?.toLowerCase().contains(query) ?? false)).toList();
                }

                if (purchases.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_bag_outlined, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'No Purchase Bills found matching the current filters.',
                          style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          label: 'Record New Purchase Bill',
                          icon: Icons.add,
                          onPressed: () => widget.onNavigate?.call('/transactions/purchase'),
                        ),
                      ],
                    ),
                  );
                }

                return AppTable(
                  columns: const [
                    DataColumn(label: Text('DATE')),
                    DataColumn(label: Text('VOUCHER #')),
                    DataColumn(label: Text('SUPPLIER PARTY')),
                    DataColumn(label: Text('SUPPLIER BILL #')),
                    DataColumn(label: Text('PAYMENT TYPE')),
                    DataColumn(label: Text('STATUS')),
                    DataColumn(label: Text('GRAND TOTAL (₹)', textAlign: TextAlign.right)),
                    DataColumn(label: Text('ACTIONS')),
                  ],
                  rows: purchases.map((voucher) {
                    final pType = voucher.purchaseType ?? 'CREDIT';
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
                                  voucher.contactName ?? '—',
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
                                      color: Colors.purple.shade700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(voucher.referenceNo?.isNotEmpty == true ? voucher.referenceNo! : '—'),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: _getPurchaseTypeColor(pType).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: _getPurchaseTypeColor(pType).withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              pType,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _getPurchaseTypeColor(pType),
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: _getStatusColor(voucher.status).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              voucher.status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _getStatusColor(voucher.status),
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            AppFormatters.formatCurrency(voucher.totalAmount),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.visibility_outlined, size: 18),
                                tooltip: 'Inspect Bill & Postings',
                                onPressed: () => _showVoucherDetails(voucher),
                              ),
                              if (isPosted)
                                IconButton(
                                  icon: const Icon(Icons.cancel_outlined, size: 18, color: AppColors.error),
                                  tooltip: 'Cancel Purchase',
                                  onPressed: () => _confirmCancelVoucher(voucher),
                                ),
                              if (isDraft)
                                IconButton(
                                  icon: const Icon(Icons.edit_note, size: 18, color: Colors.blue),
                                  tooltip: 'Edit Draft',
                                  onPressed: () => widget.onNavigate?.call('/transactions/purchase'),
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
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Color _getPurchaseTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'CREDIT':
        return Colors.blue.shade800;
      case 'CASH':
        return Colors.green.shade800;
      case 'BANK':
        return Colors.indigo.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'POSTED':
        return Colors.green.shade700;
      case 'DRAFT':
        return Colors.orange.shade800;
      case 'CANCELLED':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  Widget _buildKpiRow(List<Voucher> vouchers) {
    double totalPurchases = 0;
    double creditPurchases = 0;
    double cashPurchases = 0;
    double bankPurchases = 0;
    int draftCount = 0;

    for (final v in vouchers) {
      if (v.voucherType != 'PURCHASE') continue;
      if (v.status == 'DRAFT') {
        draftCount++;
        continue;
      }
      if (v.status != 'POSTED') continue;

      totalPurchases += v.totalAmount;
      final pType = (v.purchaseType ?? 'CREDIT').toUpperCase();
      if (pType == 'CREDIT') {
        creditPurchases += v.totalAmount;
      } else if (pType == 'CASH') {
        cashPurchases += v.totalAmount;
      } else if (pType == 'BANK') {
        bankPurchases += v.totalAmount;
      }
    }

    return Row(
      children: [
        Expanded(child: _kpiCard('Total Purchases', totalPurchases, Colors.blue)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Credit (Payables)', creditPurchases, Colors.orange)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Cash Purchases', cashPurchases, Colors.green)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Bank Purchases', bankPurchases, Colors.indigo)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCountCard('Draft Bills', draftCount, Colors.purple)),
      ],
    );
  }

  Widget _kpiCard(String label, double amount, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            AppFormatters.formatCurrency(amount),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color.shade800),
          ),
        ],
      ),
    );
  }

  Widget _kpiCountCard(String label, int count, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color.shade800),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar() {
    return Row(
      children: [
        // Purchase Type filter
        Wrap(
          spacing: 6,
          children: ['ALL', 'CREDIT', 'CASH', 'BANK'].map((type) {
            final isSelected = _selectedTypeFilter == type;
            return ChoiceChip(
              label: Text(type == 'ALL' ? 'All Types' : type, style: const TextStyle(fontSize: 11)),
              selected: isSelected,
              onSelected: (_) => setState(() => _selectedTypeFilter = type),
            );
          }).toList(),
        ),
        const SizedBox(width: 16),

        // Status filter
        Wrap(
          spacing: 6,
          children: ['ALL', 'POSTED', 'DRAFT', 'CANCELLED'].map((status) {
            final isSelected = _selectedStatusFilter == status;
            return ChoiceChip(
              label: Text(status == 'ALL' ? 'All Status' : status, style: const TextStyle(fontSize: 11)),
              selected: isSelected,
              onSelected: (_) => setState(() => _selectedStatusFilter = status),
            );
          }).toList(),
        ),
        const Spacer(),

        // Search Input
        SizedBox(
          width: 250,
          height: 36,
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search bill #, supplier...',
              prefixIcon: const Icon(Icons.search, size: 16),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 14),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
            ),
            style: const TextStyle(fontSize: 12),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}

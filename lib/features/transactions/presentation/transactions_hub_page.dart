import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/voucher_types.dart';
import '../../../core/models/voucher.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/voucher_provider.dart';
import 'widgets/voucher_details_dialog.dart';

class TransactionsHubPage extends ConsumerStatefulWidget {
  final ValueChanged<String>? onNavigate;

  const TransactionsHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<TransactionsHubPage> createState() => _TransactionsHubPageState();
}

class _TransactionsHubPageState extends ConsumerState<TransactionsHubPage> {
  final _searchController = TextEditingController();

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

  @override
  Widget build(BuildContext context) {
    final selectedType = ref.watch(selectedVoucherTypeFilterProvider);
    final vouchersAsync = ref.watch(vouchersListProvider);

    return PageContainer(
      title: 'Transactions Central Register',
      subtitle: 'Double-entry transaction records, audit trails & sequential vouchers',
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Day Book',
          icon: Icons.today,
          variant: AppButtonVariant.secondary,
          onPressed: () => widget.onNavigate?.call('/accounting/day-book'),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<VoucherType>(
          tooltip: 'Create New Voucher',
          onSelected: (type) {
            final route = '/transactions/${type.code.toLowerCase()}';
            widget.onNavigate?.call(route);
          },
          itemBuilder: (context) {
            return VoucherType.values.map((type) {
              return PopupMenuItem(
                value: type,
                child: Row(
                  children: [
                    Text(type.displayName, style: const TextStyle(fontSize: 13)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        type.shortcutHint,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
                      ),
                    ),
                  ],
                ),
              );
            }).toList();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primaryHeader,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, color: Colors.white, size: 16),
                SizedBox(width: 6),
                Text('New Voucher', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                SizedBox(width: 4),
                Icon(Icons.arrow_drop_down, color: Colors.white, size: 18),
              ],
            ),
          ),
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

          // 2. Filter Bar (Voucher Types Tabs + Search)
          _buildFilterToolbar(selectedType),
          const SizedBox(height: 12),

          // 3. Transactions Table
          Expanded(
            child: vouchersAsync.when(
              data: (vouchers) {
                if (vouchers.isEmpty) {
                  return const Center(
                    child: Text('No transaction vouchers match the selected filter.'),
                  );
                }

                return AppTable(
                  columns: const [
                    DataColumn(label: Text('Voucher #', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Party / Contact', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Ref #', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
                    DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: vouchers.map((voucher) {
                    return DataRow(
                      cells: [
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _getTypeColor(voucher.voucherType).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              voucher.voucherType,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _getTypeColor(voucher.voucherType),
                              ),
                            ),
                          ),
                        ),
                        DataCell(Text(AppFormatters.formatDate(voucher.voucherDate))),
                        DataCell(
                          Text(
                            voucher.contactName ?? (voucher.narration != null ? voucher.narration! : '—'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DataCell(Text(voucher.referenceNo ?? '—')),
                        DataCell(
                          Text(
                            AppFormatters.formatCurrency(voucher.totalAmount),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        DataCell(
                          Text(
                            voucher.status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: voucher.status == 'POSTED' ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                        ),
                        DataCell(
                          IconButton(
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            tooltip: 'Inspect Ledger Postings',
                            onPressed: () => _showVoucherDetails(voucher),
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

  Color _getTypeColor(String type) {
    switch (type) {
      case 'SALE':
        return Colors.green.shade800;
      case 'PURCHASE':
        return Colors.blue.shade800;
      case 'RECEIPT':
        return Colors.teal.shade800;
      case 'PAYMENT':
        return Colors.purple.shade800;
      case 'EXPENSE':
        return Colors.orange.shade800;
      case 'CONTRA':
        return Colors.indigo.shade800;
      case 'JOURNAL':
        return Colors.blueGrey.shade800;
      case 'CREDIT_NOTE':
        return Colors.deepOrange.shade800;
      case 'DEBIT_NOTE':
        return Colors.brown.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  Widget _buildKpiRow(List<Voucher> vouchers) {
    double totalSales = 0;
    double totalPurchases = 0;
    double totalReceipts = 0;
    double totalPayments = 0;

    for (final v in vouchers) {
      if (v.status != 'POSTED') continue;
      if (v.voucherType == 'SALE') totalSales += v.totalAmount;
      if (v.voucherType == 'PURCHASE') totalPurchases += v.totalAmount;
      if (v.voucherType == 'RECEIPT') totalReceipts += v.totalAmount;
      if (v.voucherType == 'PAYMENT') totalPayments += v.totalAmount;
    }

    return Row(
      children: [
        Expanded(child: _kpiCard('Total Sales', totalSales, Colors.green)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Total Purchases', totalPurchases, Colors.blue)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Receipts Collected', totalReceipts, Colors.teal)),
        const SizedBox(width: 12),
        Expanded(child: _kpiCard('Payments Made', totalPayments, Colors.purple)),
      ],
    );
  }

  Widget _kpiCard(String label, double amount, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color.shade800),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar(VoucherType? selectedType) {
    return Row(
      children: [
        // All Filter Chip
        ChoiceChip(
          label: const Text('All Vouchers', style: TextStyle(fontSize: 12)),
          selected: selectedType == null,
          onSelected: (val) {
            if (val) ref.read(selectedVoucherTypeFilterProvider.notifier).state = null;
          },
        ),
        const SizedBox(width: 8),

        // Per-Type Chips
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: VoucherType.values.map((type) {
                final isSelected = type == selectedType;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('${type.code} (${type.shortcutHint})', style: const TextStyle(fontSize: 11)),
                    selected: isSelected,
                    onSelected: (val) {
                      ref.read(selectedVoucherTypeFilterProvider.notifier).state = val ? type : null;
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(width: 16),

        // Search Input
        SizedBox(
          width: 250,
          height: 36,
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search #, party, narration...',
              prefixIcon: const Icon(Icons.search, size: 16),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 14),
                      onPressed: () {
                        _searchController.clear();
                        ref.read(voucherSearchQueryProvider.notifier).state = '';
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
            onChanged: (val) {
              ref.read(voucherSearchQueryProvider.notifier).state = val;
              setState(() {});
            },
          ),
        ),
      ],
    );
  }
}

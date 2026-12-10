import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_movement.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/masters_provider.dart';
import '../../transactions/presentation/widgets/voucher_details_dialog.dart';
import '../../transactions/providers/voucher_provider.dart';
import '../providers/inventory_provider.dart';

class StockLedgerPage extends ConsumerStatefulWidget {
  final String? initialProductId;

  const StockLedgerPage({super.key, this.initialProductId});

  @override
  ConsumerState<StockLedgerPage> createState() => _StockLedgerPageState();
}

class _StockLedgerPageState extends ConsumerState<StockLedgerPage> {
  Product? _selectedProduct;

  @override
  void initState() {
    super.initState();
    // Delay setting product until products are loaded
  }

  void _onProductChanged(Product? prod) {
    setState(() {
      _selectedProduct = prod;
    });
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);
    final products = productsAsync.value ?? [];

    if (_selectedProduct == null && products.isNotEmpty) {
      if (widget.initialProductId != null) {
        _selectedProduct = products.firstWhere(
          (p) => p.id == widget.initialProductId,
          orElse: () => products.first,
        );
      } else {
        _selectedProduct = products.first;
      }
    }

    final movementsAsync = _selectedProduct != null
        ? ref.watch(stockLedgerProvider(_selectedProduct!.id))
        : const AsyncValue.data(<StockMovement>[]);

    return PageContainer(
      title: 'STOCK LEDGER',
      subtitle: 'Item Movement Register and Running Balance',
      breadcrumbs: const ['Home', 'Inventory', 'Stock Ledger'],
      isScrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'STOCK LEDGER (ITEM MOVEMENT REGISTER)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Chronological item flow with calculated running balances and voucher traceability',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Product Selector
                  Container(
                    width: 280,
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Product>(
                        value: _selectedProduct,
                        hint: const Text('Select Product'),
                        isExpanded: true,
                        items: products.map((p) {
                          return DropdownMenuItem<Product>(
                            value: p,
                            child: Text(
                              '${p.name} (${p.sku ?? "No SKU"})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: _onProductChanged,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (_selectedProduct != null) {
                        ref.invalidate(stockLedgerProvider(_selectedProduct!.id));
                      }
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Movements & Running Balance Content
          Expanded(
            child: movementsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: AppColors.error))),
              data: (movements) {
                if (movements.isEmpty) {
                  return Card(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.textMuted),
                          const SizedBox(height: 12),
                          Text(
                            'No stock movements recorded for ${_selectedProduct?.name ?? "this product"}.',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Compute Running Balances
                double runningStock = 0.0;
                double totalIn = 0.0;
                double totalOut = 0.0;

                final ledgerRows = movements.map((m) {
                  if (m.isStockIn) {
                    runningStock += m.quantity.abs();
                    if (m.movementType != 'OPENING') totalIn += m.quantity.abs();
                  } else {
                    runningStock -= m.quantity.abs();
                    totalOut += m.quantity.abs();
                  }

                  return (movement: m, balance: runningStock);
                }).toList();

                return Column(
                  children: [
                    // Summary Ribbon
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildSummaryCard('OPENING STOCK', AppFormatters.formatQuantity(movements.first.movementType == 'OPENING' ? movements.first.quantity : 0.0), Colors.blueGrey),
                          const SizedBox(width: 8),
                          _buildSummaryCard('TOTAL IN (+)', AppFormatters.formatQuantity(totalIn), Colors.green),
                          const SizedBox(width: 8),
                          _buildSummaryCard('TOTAL OUT (-)', AppFormatters.formatQuantity(totalOut), Colors.redAccent),
                          const SizedBox(width: 8),
                          _buildSummaryCard('CURRENT BALANCE', AppFormatters.formatQuantity(runningStock), AppColors.primary, isBold: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Ledger Table
                    Expanded(
                      child: Card(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: SizedBox(
                            width: double.infinity,
                            child: DataTable(
                              headingRowHeight: 40,
                              dataRowMinHeight: 42,
                              dataRowMaxHeight: 46,
                              headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                              columns: const [
                                DataColumn(label: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(label: Text('VOUCHER #', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(label: Text('TYPE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(label: Text('MOVEMENT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(numeric: true, label: Text('INWARD (+)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(numeric: true, label: Text('OUTWARD (-)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(numeric: true, label: Text('BALANCE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(numeric: true, label: Text('RATE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                DataColumn(label: Text('NARRATION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                              ],
                              rows: ledgerRows.map((row) {
                                final m = row.movement;
                                return DataRow(
                                  onSelectChanged: (_) async {
                                    if (m.voucherId.isNotEmpty && !m.voucherId.startsWith('vch-init')) {
                                      final vRepo = ref.read(voucherRepositoryProvider);
                                      try {
                                        final v = await vRepo.getVoucherById(m.voucherId);
                                        if (context.mounted) {
                                          VoucherDetailsDialog.show(context, v);
                                        }
                                      } catch (_) {}
                                    }
                                  },
                                  cells: [
                                    DataCell(Text(AppFormatters.formatDate(m.movementDate), style: const TextStyle(fontSize: 12))),
                                    DataCell(
                                      Text(
                                        m.voucherNo ?? m.reference ?? '-',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                                      ),
                                    ),
                                    DataCell(_buildVoucherTypeBadge(m.voucherType ?? m.movementType)),
                                    DataCell(Text(m.movementType, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                                    DataCell(
                                      Text(
                                        m.isStockIn ? '+${AppFormatters.formatQuantity(m.qtyIn)}' : '-',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: m.isStockIn ? Colors.green : AppColors.textMuted),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        !m.isStockIn ? '-${AppFormatters.formatQuantity(m.qtyOut)}' : '-',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: !m.isStockIn ? AppColors.error : AppColors.textMuted),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        AppFormatters.formatQuantity(row.balance),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    DataCell(Text(AppFormatters.formatCurrency(m.unitRate), style: const TextStyle(fontSize: 12))),
                                    DataCell(
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 180),
                                        child: Text(
                                          m.narration ?? '-',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                        ),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(String label, String value, Color color, {bool isBold = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 4, height: 28, color: color),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
              Text(value, style: TextStyle(fontSize: 14, fontWeight: isBold ? FontWeight.bold : FontWeight.w600, color: color)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVoucherTypeBadge(String type) {
    Color bg;
    Color fg;
    switch (type.toUpperCase()) {
      case 'SALE':
      case 'SALE_OUT':
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade800;
        break;
      case 'PURCHASE':
      case 'PURCHASE_IN':
        bg = Colors.teal.shade50;
        fg = Colors.teal.shade800;
        break;
      case 'STOCK_ADJUSTMENT':
      case 'ADJUSTMENT_IN':
      case 'ADJUSTMENT_OUT':
        bg = Colors.amber.shade50;
        fg = Colors.amber.shade900;
        break;
      case 'CREDIT_NOTE':
      case 'SALES_RETURN_IN':
        bg = Colors.purple.shade50;
        fg = Colors.purple.shade800;
        break;
      case 'DEBIT_NOTE':
      case 'PURCHASE_RETURN_OUT':
        bg = Colors.orange.shade50;
        fg = Colors.orange.shade800;
        break;
      default:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(type, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}

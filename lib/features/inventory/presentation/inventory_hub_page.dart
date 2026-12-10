import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/stock_summary.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/inventory_provider.dart';
import 'stock_adjustment_dialog.dart';
import 'stock_ledger_page.dart';
import 'stock_reports_page.dart';

class InventoryHubPage extends ConsumerStatefulWidget {
  final void Function(String route)? onNavigate;

  const InventoryHubPage({super.key, this.onNavigate});

  @override
  ConsumerState<InventoryHubPage> createState() => _InventoryHubPageState();
}

class _InventoryHubPageState extends ConsumerState<InventoryHubPage> {
  String _searchQuery = '';
  StockStatus? _selectedStatus;

  @override
  Widget build(BuildContext context) {
    final kpisAsync = ref.watch(inventoryKpisProvider);
    final policyAsync = ref.watch(negativeStockPolicyProvider);
    final summariesAsync = ref.watch(stockSummaryListProvider((
      categoryId: null,
      search: _searchQuery,
      status: _selectedStatus,
    )));

    return PageContainer(
      title: 'INVENTORY ENGINE',
      subtitle: 'Live stock registers, valuation, and movements',
      breadcrumbs: const ['Home', 'Inventory'],
      isScrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Toolbar
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'INVENTORY ENGINE & LIVE STOCK REGISTER',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Transaction-driven: Closing = Opening + Inward - Outward ± Adjustments',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Negative Stock Policy Pill
                      policyAsync.when(
                        data: (isAllowed) => ActionChip(
                          avatar: Icon(
                            isAllowed ? Icons.warning_amber_rounded : Icons.lock_outline,
                            size: 16,
                            color: isAllowed ? Colors.amber.shade900 : Colors.green.shade800,
                          ),
                          label: Text(
                            'Negative Stock: ${isAllowed ? "ALLOWED" : "BLOCKED"}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isAllowed ? Colors.amber.shade900 : Colors.green.shade800,
                            ),
                          ),
                          backgroundColor: isAllowed ? Colors.amber.shade50 : Colors.green.shade50,
                          onPressed: () {
                            ref.read(negativeStockPolicyProvider.notifier).togglePolicy(!isAllowed);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Negative Stock policy set to: ${!isAllowed ? "ALLOWED" : "BLOCKED (Default)"}'),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                        loading: () => const SizedBox.shrink(),
                        error: (e, s) => const SizedBox.shrink(),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const StockReportsPage(),
                          ));
                        },
                        icon: const Icon(Icons.analytics_outlined, size: 16),
                        label: const Text('Reports'),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => StockAdjustmentDialog.show(context),
                        icon: const Icon(Icons.tune, size: 16),
                        label: const Text('Stock Adjustment (Alt+F7)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Inventory KPI Cards Strip
          kpisAsync.when(
            data: (kpis) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildKpiCard('TOTAL PRODUCTS', '${kpis["total_products"] ?? 0}', Icons.category, Colors.blueGrey),
                    const SizedBox(width: 10),
                    _buildKpiCard('TOTAL STOCK QTY', AppFormatters.formatQuantity((kpis["total_stock_qty"] as num?)?.toDouble() ?? 0.0), Icons.warehouse, Colors.teal),
                    const SizedBox(width: 10),
                    _buildKpiCard('LOW STOCK', '${kpis["low_stock_count"] ?? 0}', Icons.warning_amber_rounded, Colors.amber.shade800, isAlert: (kpis["low_stock_count"] ?? 0) > 0),
                    const SizedBox(width: 10),
                    _buildKpiCard('OUT OF STOCK', '${kpis["out_of_stock_count"] ?? 0}', Icons.remove_shopping_cart, AppColors.error, isAlert: (kpis["out_of_stock_count"] ?? 0) > 0),
                    const SizedBox(width: 10),
                    _buildKpiCard('INVENTORY VALUE', AppFormatters.formatCurrency((kpis["total_stock_value"] as num?)?.toDouble() ?? 0.0), Icons.currency_rupee, Colors.indigo, isCurrency: true),
                  ],
                ),
              );
            },
            loading: () => const SizedBox(height: 72, child: Center(child: CircularProgressIndicator())),
            error: (e, s) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),

          // 3. Search and Filter Chips
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    height: 36,
                    child: TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: const InputDecoration(
                        hintText: 'Search product, SKU or category...',
                        prefixIcon: Icon(Icons.search, size: 16),
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('All Stock'),
                        selected: _selectedStatus == null,
                        onSelected: (_) => setState(() => _selectedStatus = null),
                      ),
                      ChoiceChip(
                        label: const Text('In Stock'),
                        selected: _selectedStatus == StockStatus.inStock,
                        onSelected: (_) => setState(() => _selectedStatus = StockStatus.inStock),
                      ),
                      ChoiceChip(
                        label: const Text('Low Stock (< Threshold)'),
                        selected: _selectedStatus == StockStatus.lowStock,
                        onSelected: (_) => setState(() => _selectedStatus = StockStatus.lowStock),
                      ),
                      ChoiceChip(
                        label: const Text('Out of Stock'),
                        selected: _selectedStatus == StockStatus.outOfStock,
                        onSelected: (_) => setState(() => _selectedStatus = StockStatus.outOfStock),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 4. Products Stock Table
          Expanded(
            child: summariesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error loading inventory: $err', style: const TextStyle(color: AppColors.error))),
              data: (summaries) {
                if (summaries.isEmpty) {
                  return const Card(
                    child: Center(
                      child: Text('No inventory items found matching filter criteria.'),
                    ),
                  );
                }

                return Card(
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 40,
                        dataRowMinHeight: 42,
                        dataRowMaxHeight: 46,
                        headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                        columns: const [
                          DataColumn(label: Text('PRODUCT NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('SKU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('CATEGORY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('CLOSING STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('MIN STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('AVG COST (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(numeric: true, label: Text('STOCK VALUE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                          DataColumn(label: Text('ACTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                        ],
                        rows: summaries.map((s) {
                          return DataRow(
                            cells: [
                              DataCell(Text(s.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                              DataCell(Text(s.sku ?? '-', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(s.categoryName ?? 'General', style: const TextStyle(fontSize: 12))),
                              DataCell(Text(s.unitName, style: const TextStyle(fontSize: 12))),
                              DataCell(
                                Text(
                                  AppFormatters.formatQuantity(s.closingStock),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: s.closingStock <= 0 ? AppColors.error : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              DataCell(Text(AppFormatters.formatQuantity(s.minimumStock), style: const TextStyle(fontSize: 12))),
                              DataCell(Text(AppFormatters.formatCurrency(s.averageCost), style: const TextStyle(fontSize: 12))),
                              DataCell(Text(AppFormatters.formatCurrency(s.totalStockValue), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                              DataCell(_buildStatusBadge(s.status)),
                              DataCell(
                                IconButton(
                                  tooltip: 'View Stock Ledger',
                                  icon: const Icon(Icons.history, size: 18, color: AppColors.primary),
                                  onPressed: () {
                                    Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) => StockLedgerPage(initialProductId: s.productId),
                                    ));
                                  },
                                ),
                              ),
                            ],
                          );
                        }).toList(),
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

  Widget _buildKpiCard(String label, String value, IconData icon, Color color, {bool isAlert = false, bool isCurrency = false}) {
    return Container(
      width: 175,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isAlert ? color.withValues(alpha: 0.5) : AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isCurrency ? 13 : 15,
                    fontWeight: FontWeight.bold,
                    color: isAlert ? color : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(StockStatus status) {
    Color bg;
    Color fg;
    switch (status) {
      case StockStatus.inStock:
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        break;
      case StockStatus.lowStock:
        bg = Colors.amber.shade50;
        fg = Colors.amber.shade900;
        break;
      case StockStatus.outOfStock:
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(status.label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}

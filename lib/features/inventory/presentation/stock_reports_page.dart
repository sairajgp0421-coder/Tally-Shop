import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/stock_summary.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/inventory_provider.dart';

class StockReportsPage extends ConsumerStatefulWidget {
  const StockReportsPage({super.key});

  @override
  ConsumerState<StockReportsPage> createState() => _StockReportsPageState();
}

class _StockReportsPageState extends ConsumerState<StockReportsPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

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
    final summariesAsync = ref.watch(allStockSummaryProvider);

    return PageContainer(
      title: 'INVENTORY & VALUATION REPORTS',
      subtitle: 'Stock Summary and Closing Valuation',
      breadcrumbs: const ['Home', 'Inventory', 'Reports'],
      isScrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'INVENTORY & VALUATION REPORTS',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Detailed registers: Stock summary, weighted average valuation, and low stock alerts',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const Spacer(),
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    indicatorColor: AppColors.primary,
                    labelColor: AppColors.primary,
                    unselectedLabelColor: AppColors.textMuted,
                    tabs: const [
                      Tab(text: 'Stock Summary'),
                      Tab(text: 'Valuation Register'),
                      Tab(text: 'Low Stock Alerts'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Tab Content
          Expanded(
            child: summariesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: AppColors.error))),
              data: (summaries) {
                return TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Stock Summary
                    _buildStockSummaryTable(summaries),
                    // Tab 2: Valuation Register
                    _buildValuationTable(summaries),
                    // Tab 3: Low Stock Alerts
                    _buildLowStockTable(summaries),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockSummaryTable(List<StockSummary> list) {
    if (list.isEmpty) {
      return const Center(child: Text('No products available.'));
    }

    return Card(
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            headingRowHeight: 40,
            dataRowMinHeight: 42,
            dataRowMaxHeight: 46,
            headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
            columns: const [
              DataColumn(label: Text('PRODUCT NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(label: Text('CATEGORY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(label: Text('UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('OPENING', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('INWARD (+)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('OUTWARD (-)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('CLOSING', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('MIN STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(label: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
            ],
            rows: list.map((s) {
              return DataRow(
                cells: [
                  DataCell(Text(s.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                  DataCell(Text(s.categoryName ?? 'General', style: const TextStyle(fontSize: 12))),
                  DataCell(Text(s.unitName, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(AppFormatters.formatQuantity(s.openingStock), style: const TextStyle(fontSize: 12))),
                  DataCell(Text('+${AppFormatters.formatQuantity(s.stockIn)}', style: const TextStyle(fontSize: 12, color: Colors.green))),
                  DataCell(Text('-${AppFormatters.formatQuantity(s.stockOut)}', style: const TextStyle(fontSize: 12, color: AppColors.error))),
                  DataCell(Text(AppFormatters.formatQuantity(s.closingStock), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                  DataCell(Text(AppFormatters.formatQuantity(s.minimumStock), style: const TextStyle(fontSize: 12))),
                  DataCell(_buildStatusBadge(s.status)),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildValuationTable(List<StockSummary> list) {
    double totalValuation = 0.0;
    for (final s in list) {
      totalValuation += s.totalStockValue;
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.monetization_on_outlined, color: Colors.amberAccent, size: 18),
                  SizedBox(width: 8),
                  Text('Total Inventory Valuation (Weighted Average Cost):', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                ],
              ),
              Text(AppFormatters.formatCurrency(totalValuation), style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Card(
            child: SingleChildScrollView(
              child: SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowHeight: 40,
                  dataRowMinHeight: 42,
                  dataRowMaxHeight: 46,
                  headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                  columns: const [
                    DataColumn(label: Text('PRODUCT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('SKU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(numeric: true, label: Text('ON HAND QUANTITY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(numeric: true, label: Text('WEIGHTED AVG COST (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(numeric: true, label: Text('TOTAL VALUATION (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  ],
                  rows: list.map((s) {
                    return DataRow(
                      cells: [
                        DataCell(Text(s.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                        DataCell(Text(s.sku ?? '-', style: const TextStyle(fontSize: 12))),
                        DataCell(Text(AppFormatters.formatQuantity(s.closingStock), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                        DataCell(Text(AppFormatters.formatCurrency(s.averageCost), style: const TextStyle(fontSize: 12))),
                        DataCell(Text(AppFormatters.formatCurrency(s.totalStockValue), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green))),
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
  }

  Widget _buildLowStockTable(List<StockSummary> list) {
    final alertItems = list.where((s) => s.status != StockStatus.inStock).toList();

    if (alertItems.isEmpty) {
      return const Card(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_outline, size: 48, color: Colors.green),
              SizedBox(height: 12),
              Text('Healthy Inventory: No products are low or out of stock!', style: TextStyle(color: AppColors.textPrimary, fontSize: 14)),
            ],
          ),
        ),
      );
    }

    return Card(
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            headingRowHeight: 40,
            dataRowMinHeight: 42,
            dataRowMaxHeight: 46,
            headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
            columns: const [
              DataColumn(label: Text('PRODUCT NAME', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(label: Text('CATEGORY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('CURRENT STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('THRESHOLD MIN STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(numeric: true, label: Text('SHORTFALL DEFICIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
              DataColumn(label: Text('ALERT STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
            ],
            rows: alertItems.map((s) {
              final shortfall = s.minimumStock > s.closingStock ? (s.minimumStock - s.closingStock) : 0.0;
              return DataRow(
                cells: [
                  DataCell(Text(s.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                  DataCell(Text(s.categoryName ?? 'General', style: const TextStyle(fontSize: 12))),
                  DataCell(
                    Text(
                      AppFormatters.formatQuantity(s.closingStock),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: s.closingStock <= 0 ? AppColors.error : Colors.amber.shade900,
                      ),
                    ),
                  ),
                  DataCell(Text(AppFormatters.formatQuantity(s.minimumStock), style: const TextStyle(fontSize: 12))),
                  DataCell(Text(AppFormatters.formatQuantity(shortfall), style: const TextStyle(fontSize: 12, color: AppColors.error))),
                  DataCell(_buildStatusBadge(s.status)),
                ],
              );
            }).toList(),
          ),
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(status.label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/dashboard_analytics.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/page_container.dart';
import '../../inventory/presentation/stock_adjustment_dialog.dart';
import '../../transactions/presentation/widgets/voucher_details_dialog.dart';
import '../providers/dashboard_provider.dart';

class DashboardPage extends ConsumerStatefulWidget {
  final void Function(String route)? onNavigate;

  const DashboardPage({super.key, this.onNavigate});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  @override
  Widget build(BuildContext context) {
    final selectedPeriod = ref.watch(selectedPeriodProvider);
    final summaryAsync = ref.watch(dashboardFinancialSummaryProvider);
    final trendAsync = ref.watch(salesVsPurchaseTrendProvider);
    final topProductsAsync = ref.watch(topSellingProductsProvider);
    final topReceivablesAsync = ref.watch(topReceivablesProvider);
    final topPayablesAsync = ref.watch(topPayablesProvider);
    final recentTxAsync = ref.watch(recentTransactionsProvider);

    return PageContainer(
      title: 'BUSINESS DASHBOARD',
      subtitle: 'Live telemetry from accounting and inventory engine',
      breadcrumbs: const ['Home', 'Dashboard'],
      isScrollable: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Dashboard Header Strip with FY & Period Selector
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
                        'BUSINESS PERFORMANCE DASHBOARD',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Live telemetry derived from Accounting Ledger and Inventory Engine',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Active Financial Year Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_month, size: 14, color: AppColors.primary),
                            SizedBox(width: 6),
                            Text(
                              'FY 2026–27',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Period Filter Dropdown
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<DashboardPeriod>(
                            value: selectedPeriod,
                            items: DashboardPeriod.values.map((p) {
                              return DropdownMenuItem(
                                value: p,
                                child: Text(p.label, style: const TextStyle(fontSize: 12)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                ref.read(selectedPeriodProvider.notifier).state = val;
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      IconButton(
                        tooltip: 'Refresh Dashboard',
                        icon: const Icon(Icons.refresh, size: 18),
                        onPressed: () {
                          ref.invalidate(dashboardFinancialSummaryProvider);
                          ref.invalidate(salesVsPurchaseTrendProvider);
                          ref.invalidate(topSellingProductsProvider);
                          ref.invalidate(recentTransactionsProvider);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Quick Actions Toolbar (Phase 5 shortcuts)
          _buildQuickActionsCard(),
          const SizedBox(height: 14),

          // 3. Primary Financial KPIs (Sales, Purchase, Receivables, Payables)
          summaryAsync.when(
            data: (summary) => _buildPrimaryKpiCards(summary),
            loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
            error: (err, _) => Container(
              padding: const EdgeInsets.all(12),
              color: Colors.red.shade50,
              child: Text('Unable to load financial summary: $err', style: const TextStyle(color: AppColors.error)),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Cash & Bank Liquidity Strip
          summaryAsync.when(
            data: (summary) => _buildLiquidityStrip(summary),
            loading: () => const SizedBox.shrink(),
            error: (e, s) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 14),

          // 5. Sales vs Purchase Trend & Today's Summary Section
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 750;
              if (isNarrow) {
                return Column(
                  children: [
                    _buildSalesVsPurchaseTrendCard(trendAsync),
                    const SizedBox(height: 14),
                    summaryAsync.when(
                      data: (summary) => _buildTodaySnapshotCard(summary),
                      loading: () => const Card(child: SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))),
                      error: (e, s) => const SizedBox.shrink(),
                    ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _buildSalesVsPurchaseTrendCard(trendAsync),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 2,
                    child: summaryAsync.when(
                      data: (summary) => _buildTodaySnapshotCard(summary),
                      loading: () => const Card(child: SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))),
                      error: (e, s) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // 6. Inventory Overview & Top Selling Products Row
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 750;
              if (isNarrow) {
                return Column(
                  children: [
                    _buildTopProductsCard(topProductsAsync),
                    const SizedBox(height: 14),
                    summaryAsync.when(
                      data: (summary) => _buildInventoryHealthCard(summary),
                      loading: () => const Card(child: SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))),
                      error: (e, s) => const SizedBox.shrink(),
                    ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _buildTopProductsCard(topProductsAsync),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 2,
                    child: summaryAsync.when(
                      data: (summary) => _buildInventoryHealthCard(summary),
                      loading: () => const Card(child: SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))),
                      error: (e, s) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // 7. Receivables & Payables Ledger Summaries
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 750;
              if (isNarrow) {
                return Column(
                  children: [
                    _buildPartyOutstandingCard('CUSTOMER RECEIVABLES (SUNDRY DEBTORS)', topReceivablesAsync, Colors.blue.shade800),
                    const SizedBox(height: 14),
                    _buildPartyOutstandingCard('SUPPLIER PAYABLES (SUNDRY CREDITORS)', topPayablesAsync, Colors.deepOrange.shade800),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildPartyOutstandingCard('CUSTOMER RECEIVABLES (SUNDRY DEBTORS)', topReceivablesAsync, Colors.blue.shade800),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildPartyOutstandingCard('SUPPLIER PAYABLES (SUNDRY CREDITORS)', topPayablesAsync, Colors.deepOrange.shade800),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // 8. Recent Transactions Table
          _buildRecentTransactionsCard(recentTxAsync),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.bolt, color: Colors.amber, size: 20),
            const SizedBox(width: 8),
            const Text(
              'Quick Actions:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildActionButton('+ Sales (F8)', AppColors.primary, () => widget.onNavigate?.call('/transactions/sales')),
                    const SizedBox(width: 8),
                    _buildActionButton('+ Purchase (F9)', Colors.teal, () => widget.onNavigate?.call('/transactions/purchase')),
                    const SizedBox(width: 8),
                    _buildActionButton('+ Receipt (F6)', Colors.green, () => widget.onNavigate?.call('/transactions/receipt')),
                    const SizedBox(width: 8),
                    _buildActionButton('+ Payment (F5)', Colors.redAccent, () => widget.onNavigate?.call('/transactions/payment')),
                    const SizedBox(width: 8),
                    _buildActionButton('+ Expense', Colors.purple, () => widget.onNavigate?.call('/transactions/expense')),
                    const SizedBox(width: 8),
                    _buildActionButton('+ Journal (F7)', Colors.blueGrey, () => widget.onNavigate?.call('/transactions/journal')),
                    const SizedBox(width: 8),
                    _buildActionButton('Stock Adjustment (Alt+F7)', Colors.amber.shade900, () => StockAdjustmentDialog.show(context)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
        ),
      ),
    );
  }

  Widget _buildPrimaryKpiCards(DashboardFinancialSummary s) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 750;
        if (isNarrow) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildMetricTile('SALES (TURNOVER)', s.sales, Icons.point_of_sale, Colors.blue.shade700)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildMetricTile('PURCHASES', s.purchases, Icons.shopping_bag_outlined, Colors.teal.shade700)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildMetricTile('CUSTOMER RECEIVABLES', s.receivables, Icons.call_received, Colors.green.shade700)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildMetricTile('SUPPLIER PAYABLES', s.payables, Icons.call_made, Colors.orange.shade800)),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: _buildMetricTile('SALES (TURNOVER)', s.sales, Icons.point_of_sale, Colors.blue.shade700)),
            const SizedBox(width: 10),
            Expanded(child: _buildMetricTile('PURCHASES', s.purchases, Icons.shopping_bag_outlined, Colors.teal.shade700)),
            const SizedBox(width: 10),
            Expanded(child: _buildMetricTile('CUSTOMER RECEIVABLES', s.receivables, Icons.call_received, Colors.green.shade700)),
            const SizedBox(width: 10),
            Expanded(child: _buildMetricTile('SUPPLIER PAYABLES', s.payables, Icons.call_made, Colors.orange.shade800)),
          ],
        );
      },
    );
  }

  Widget _buildMetricTile(String title, double amount, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(
                  AppFormatters.formatCurrency(amount),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiquidityStrip(DashboardFinancialSummary s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined, color: Colors.amberAccent, size: 18),
              SizedBox(width: 8),
              Text(
                'LIQUID ASSETS & CASH FLOW POSITION (LEDGER):',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ],
          ),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Cash in Hand: ${AppFormatters.formatCurrency(s.cashBalance)}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              Text('Bank Accounts: ${AppFormatters.formatCurrency(s.bankBalance)}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.green, borderRadius: BorderRadius.circular(4)),
                child: Text(
                  'Total Liquid: ${AppFormatters.formatCurrency(s.totalLiquid)}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSalesVsPurchaseTrendCard(AsyncValue<List<SalesVsPurchaseTrendPoint>> trendAsync) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'SALES VS PURCHASE ACTIVITY',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                _buildLegendItem('Sales', Colors.blue.shade700),
                const SizedBox(width: 12),
                _buildLegendItem('Purchase', Colors.teal.shade700),
              ],
            ),
            const SizedBox(height: 16),
            trendAsync.when(
              data: (points) {
                if (points.isEmpty) {
                  return const SizedBox(
                    height: 180,
                    child: Center(child: Text('No transaction trend data for this period.', style: TextStyle(color: AppColors.textMuted))),
                  );
                }

                final maxVal = points.fold<double>(1000.0, (m, p) => p.salesAmount > m ? p.salesAmount : (p.purchaseAmount > m ? p.purchaseAmount : m));

                return SizedBox(
                  height: 180,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: points.map((p) {
                        final salesHeight = (p.salesAmount / maxVal) * 120;
                        final purHeight = (p.purchaseAmount / maxVal) * 120;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  // Sales Bar
                                  Container(
                                    width: 12,
                                    height: salesHeight.clamp(4.0, 120.0),
                                    decoration: BoxDecoration(color: Colors.blue.shade700, borderRadius: BorderRadius.circular(2)),
                                  ),
                                  const SizedBox(width: 4),
                                  // Purchase Bar
                                  Container(
                                    width: 12,
                                    height: purHeight.clamp(4.0, 120.0),
                                    decoration: BoxDecoration(color: Colors.teal.shade700, borderRadius: BorderRadius.circular(2)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(p.label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
              loading: () => const SizedBox(height: 180, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => SizedBox(height: 180, child: Center(child: Text('Trend error: $err'))),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildTodaySnapshotCard(DashboardFinancialSummary s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "TODAY'S OPERATIONS SNAPSHOT",
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            _buildTodayRow('Sales Invoiced', s.sales, Colors.blue.shade700),
            const Divider(height: 16),
            _buildTodayRow('Purchases Received', s.purchases, Colors.teal.shade700),
            const Divider(height: 16),
            _buildTodayRow('Collections (Receipts)', s.receipts, Colors.green.shade700),
            const Divider(height: 16),
            _buildTodayRow('Disbursements (Payments)', s.payments, Colors.redAccent),
            const Divider(height: 16),
            _buildTodayRow('Operating Expenses', s.expenses, Colors.purple.shade700),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayRow(String label, double amount, Color color) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          AppFormatters.formatCurrency(amount),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }

  Widget _buildTopProductsCard(AsyncValue<List<TopSellingProduct>> topProductsAsync) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TOP SELLING PRODUCTS (BY SALES VALUE)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            topProductsAsync.when(
              data: (products) {
                if (products.isEmpty) {
                  return const SizedBox(height: 120, child: Center(child: Text('No sales recorded in this period.')));
                }

                return SingleChildScrollView(
                  child: Column(
                    children: products.map((p) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: AppColors.backgroundLight, borderRadius: BorderRadius.circular(4)),
                              child: const Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primary),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.productName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text('SKU: ${p.sku ?? "-"}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            Text('${AppFormatters.formatQuantity(p.quantitySold)} ${p.unitName}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                            const SizedBox(width: 16),
                            Text(AppFormatters.formatCurrency(p.salesValue), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.green)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => Center(child: Text('Error loading top products: $err')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryHealthCard(DashboardFinancialSummary s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'STOCK HEALTH & ALERTS',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () => widget.onNavigate?.call('/inventory'),
                  child: const Text('View All Stock →', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.backgroundLight, borderRadius: BorderRadius.circular(6)),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total Inventory Value:',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(AppFormatters.formatCurrency(s.stockValue), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.indigo)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => widget.onNavigate?.call('/inventory'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: s.lowStockCount > 0 ? Colors.amber.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Icon(
                      s.lowStockCount > 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                      color: s.lowStockCount > 0 ? Colors.amber.shade900 : Colors.green.shade800,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${s.lowStockCount} Products in Low Stock',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: s.lowStockCount > 0 ? Colors.amber.shade900 : Colors.green.shade800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => widget.onNavigate?.call('/inventory'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: s.outOfStockCount > 0 ? Colors.red.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Icon(
                      s.outOfStockCount > 0 ? Icons.remove_shopping_cart : Icons.check_circle_outline,
                      color: s.outOfStockCount > 0 ? AppColors.error : Colors.green.shade800,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${s.outOfStockCount} Products Out of Stock',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: s.outOfStockCount > 0 ? AppColors.error : Colors.green.shade800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartyOutstandingCard(String title, AsyncValue<List<PartyOutstanding>> asyncParties, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            asyncParties.when(
              data: (parties) {
                if (parties.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No outstanding balance records found.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  );
                }

                return Column(
                  children: parties.map((p) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.contactName,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppFormatters.formatCurrency(p.outstandingBalance),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const SizedBox(height: 60, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => Text('Error: $err', style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTransactionsCard(AsyncValue<List<dynamic>> recentTxAsync) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'RECENT POSTED TRANSACTIONS',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => widget.onNavigate?.call('/transactions'),
                  child: const Text('View Central Day Book →', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            recentTxAsync.when(
              data: (vouchers) {
                if (vouchers.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No transactions recorded yet.', style: TextStyle(color: AppColors.textMuted))),
                  );
                }

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 36,
                    dataRowMinHeight: 38,
                    dataRowMaxHeight: 42,
                    headingRowColor: WidgetStateProperty.all(AppColors.backgroundLight),
                    columns: const [
                      DataColumn(label: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      DataColumn(label: Text('VOUCHER #', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      DataColumn(label: Text('TYPE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      DataColumn(label: Text('PARTY / ACCOUNT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      DataColumn(numeric: true, label: Text('AMOUNT (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      DataColumn(label: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    ],
                    rows: vouchers.map((v) {
                      return DataRow(
                        onSelectChanged: (_) {
                          VoucherDetailsDialog.show(context, v);
                        },
                        cells: [
                          DataCell(Text(AppFormatters.formatDate(v.voucherDate), style: const TextStyle(fontSize: 12))),
                          DataCell(Text(v.voucherNo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.primary))),
                          DataCell(_buildVoucherBadge(v.voucherType)),
                          DataCell(Text(v.contactName ?? 'Cash / Direct', style: const TextStyle(fontSize: 12))),
                          DataCell(Text(AppFormatters.formatCurrency(v.totalAmount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(4)),
                              child: Text('POSTED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade800)),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
              error: (err, _) => Text('Error loading transactions: $err', style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoucherBadge(String type) {
    Color bg;
    Color fg;
    switch (type.toUpperCase()) {
      case 'SALE':
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade800;
        break;
      case 'PURCHASE':
        bg = Colors.teal.shade50;
        fg = Colors.teal.shade800;
        break;
      case 'RECEIPT':
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        break;
      case 'PAYMENT':
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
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

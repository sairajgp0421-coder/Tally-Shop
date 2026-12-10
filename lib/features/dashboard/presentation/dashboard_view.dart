import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/voucher_types.dart';
import '../../../core/utils/currency_formatter.dart';

class DashboardView extends StatelessWidget {
  final Function(VoucherType)? onQuickAction;

  const DashboardView({super.key, this.onQuickAction});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Quick Action Bar (Tally-Style shortcuts)
          _buildQuickActionBar(context),
          const SizedBox(height: 20),

          // Row 2: Today's Operations KPI Row
          const Text(
            "TODAY'S OVERVIEW",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _buildKpiGrid(),
          const SizedBox(height: 24),

          // Row 3: Financial Position & Balances (Derived from double entry ledger)
          const Text(
            "FINANCIAL HEALTH & POSITION",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _buildPositionGrid(),
          const SizedBox(height: 24),

          // Row 4: Recent Vouchers preview / Day book activity
          _buildRecentActivitySection(),
        ],
      ),
    );
  }

  Widget _buildQuickActionBar(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.bolt, color: AppColors.accent, size: 20),
            const SizedBox(width: 8),
            const Text(
              'Quick Actions:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _quickActionButton(
                    label: '+ Sale',
                    shortcut: 'F8',
                    color: AppColors.credit,
                    type: VoucherType.sale,
                  ),
                  _quickActionButton(
                    label: '+ Purchase',
                    shortcut: 'F9',
                    color: AppColors.debit,
                    type: VoucherType.purchase,
                  ),
                  _quickActionButton(
                    label: '+ Receipt',
                    shortcut: 'F6',
                    color: AppColors.credit,
                    type: VoucherType.receipt,
                  ),
                  _quickActionButton(
                    label: '+ Payment',
                    shortcut: 'F5',
                    color: AppColors.debit,
                    type: VoucherType.payment,
                  ),
                  _quickActionButton(
                    label: '+ Expense',
                    shortcut: 'F10',
                    color: AppColors.warning,
                    type: VoucherType.expense,
                  ),
                  _quickActionButton(
                    label: '+ Stock Adjust',
                    shortcut: 'Alt+F7',
                    color: AppColors.info,
                    type: VoucherType.stockAdjustment,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickActionButton({
    required String label,
    required String shortcut,
    required Color color,
    required VoucherType type,
  }) {
    return InkWell(
      onTap: () => onQuickAction?.call(type),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Text(
                shortcut,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900 ? 6 : (constraints.maxWidth > 600 ? 3 : 2);
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.7,
          children: [
            _kpiCard("Today's Sales", 0.0, AppColors.credit, Icons.trending_up),
            _kpiCard("Today's Purchase", 0.0, AppColors.debit, Icons.shopping_bag_outlined),
            _kpiCard("Today's Expenses", 0.0, AppColors.warning, Icons.receipt_long_outlined),
            _kpiCard("Collections", 0.0, AppColors.credit, Icons.arrow_downward),
            _kpiCard("Payments", 0.0, AppColors.debit, Icons.arrow_upward),
            _kpiCard("Net Profit (Est.)", 0.0, AppColors.info, Icons.account_balance_wallet_outlined),
          ],
        );
      },
    );
  }

  Widget _kpiCard(String title, double amount, Color accentColor, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(icon, size: 16, color: accentColor),
              ],
            ),
            Text(
              CurrencyFormatter.format(amount),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: amount > 0 ? accentColor : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1200 ? 5 : (constraints.maxWidth > 750 ? 3 : (constraints.maxWidth > 480 ? 2 : 1));
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.1,
          children: [
            _positionCard('Cash In Hand', 0.0, 'Liquid Assets', AppColors.credit),
            _positionCard('Bank Accounts', 0.0, 'Liquid Assets', AppColors.credit),
            _positionCard('Customer Receivables', 0.0, 'Sundry Debtors', AppColors.accent),
            _positionCard('Supplier Payables', 0.0, 'Sundry Creditors', AppColors.debit),
            _positionCard('Total Stock Value', 0.0, 'Closing Inventory', AppColors.info),
          ],
        );
      },
    );
  }

  Widget _positionCard(String title, double amount, String subtitle, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                ),
              ],
            ),
            Text(
              CurrencyFormatter.format(amount),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivitySection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'DAY BOOK — RECENT VOUCHERS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.arrow_forward, size: 14),
                  label: const Text('View Day Book', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 24),
            Center(
              child: Column(
                children: [
                  Icon(Icons.receipt_outlined, size: 40, color: Colors.grey.shade400),
                  const SizedBox(height: 8),
                  const Text(
                    'No transactions recorded today',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Use quick actions above or press F8 for Sales, F9 for Purchases.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

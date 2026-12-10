import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  @override
  Widget build(BuildContext context) {
    final reportCards = [
      {'title': 'Sales Register', 'desc': 'Detailed chronological sales register with tax breakdowns', 'icon': Icons.point_of_sale},
      {'title': 'Purchase Register', 'desc': 'Supplier-wise and voucher-wise purchase log', 'icon': Icons.shopping_cart_outlined},
      {'title': 'Expense Report', 'desc': 'Categorized operational expense distribution', 'icon': Icons.money_off},
      {'title': 'Customer Outstanding', 'desc': 'Sundry debtors aging analysis & balances', 'icon': Icons.people_outline},
      {'title': 'Supplier Payables', 'desc': 'Sundry creditors aging analysis & due dates', 'icon': Icons.local_shipping_outlined},
      {'title': 'Stock Valuation', 'desc': 'Inventory cost valuation & FIFO/weighted averages', 'icon': Icons.inventory},
    ];

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BUSINESS & ANALYTICAL REPORTS',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 380,
                mainAxisExtent: 140,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: reportCards.length,
              itemBuilder: (context, index) {
                final report = reportCards[index];
                return Card(
                  child: InkWell(
                    onTap: () {},
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primaryHeader.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(report['icon'] as IconData, color: AppColors.primaryHeader, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report['title'] as String,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  report['desc'] as String,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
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
}

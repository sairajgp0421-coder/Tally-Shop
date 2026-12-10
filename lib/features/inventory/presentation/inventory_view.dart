import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

class InventoryView extends StatelessWidget {
  const InventoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'INVENTORY & STOCK REGISTER',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Closing = Opening + Purchases + In - Sales - Out ± Adjustments',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Stock Adjustment (Alt+F7)'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('Export Stock Sheet'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 260,
                          height: 36,
                          child: TextField(
                            decoration: InputDecoration(
                              hintText: 'Search product, SKU or category...',
                              prefixIcon: const Icon(Icons.search, size: 16),
                              filled: true,
                              fillColor: AppColors.backgroundLight,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ChoiceChip(
                          label: const Text('All Stock'),
                          selected: true,
                          onSelected: (_) {},
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Low Stock (< Threshold)'),
                          selected: false,
                          onSelected: (_) {},
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Out of Stock'),
                          selected: false,
                          onSelected: (_) {},
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'No inventory items recorded yet. Add products in Masters to view live stock calculations.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

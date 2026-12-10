import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/voucher_types.dart';

class TransactionsView extends StatefulWidget {
  final VoucherType initialType;

  const TransactionsView({super.key, this.initialType = VoucherType.sale});

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  late VoucherType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sub-navigation tab bar for all 10 transaction types
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: VoucherType.values.map((type) {
                final isSelected = type == _selectedType;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${type.displayName} (${type.shortcutHint})'),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedType = type);
                    },
                    selectedColor: AppColors.primaryHeader,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Header with voucher code & action buttons
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedType.displayName.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Voucher Prefix: ${_selectedType.code}-XXXXXX • Centralized Double Entry',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.filter_list, size: 16),
                    label: const Text('Filter (F12)'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.add, size: 16),
                    label: Text('New ${_selectedType.code} Entry'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Transaction list or entry table
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Search & Date filter toolbar
                    Row(
                      children: [
                        SizedBox(
                          width: 260,
                          height: 36,
                          child: TextField(
                            decoration: InputDecoration(
                              hintText: 'Search voucher #, party or narration...',
                              prefixIcon: const Icon(Icons.search, size: 16),
                              filled: true,
                              fillColor: AppColors.backgroundLight,
                              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'Double Entry Integrity: Strict | Balances: Auto-derived',
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.receipt_long, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'No ${_selectedType.displayName} Records',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Create a new ${_selectedType.code} voucher to begin atomic double-entry posting.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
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

import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

class MastersView extends StatefulWidget {
  const MastersView({super.key});

  @override
  State<MastersView> createState() => _MastersViewState();
}

class _MastersViewState extends State<MastersView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<String> _tabs = [
    'Products',
    'Categories',
    'Units',
    'Customers',
    'Suppliers',
    'Accounts (Ledgers)',
    'Account Groups',
    'GST Tax Rates',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Masters Tab Navigation
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(4),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.primaryHeader,
                borderRadius: BorderRadius.circular(4),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textSecondary,
              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              tabs: _tabs.map((name) => Tab(text: name)).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Action bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'MASTER REGISTERS',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: AppColors.textPrimary,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add New Record'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Tab content area
          Expanded(
            child: Card(
              child: TabBarView(
                controller: _tabController,
                children: _tabs.map((tab) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 44, color: AppColors.textMuted),
                        const SizedBox(height: 8),
                        Text(
                          '$tab Directory',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Configure master items to streamline transactions and automated accounting.',
                          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

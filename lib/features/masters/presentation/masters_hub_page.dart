import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/page_container.dart';
import '../../../core/widgets/stat_card.dart';
import '../providers/master_providers.dart';

class MastersHubPage extends ConsumerWidget {
  final ValueChanged<String>? onNavigate;

  const MastersHubPage({super.key, this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsCount = ref.watch(productsNotifierProvider).valueOrNull?.length ?? 0;
    final categoriesCount = ref.watch(categoriesNotifierProvider).valueOrNull?.length ?? 0;
    final customersCount = ref.watch(customersNotifierProvider).valueOrNull?.length ?? 0;
    final suppliersCount = ref.watch(suppliersNotifierProvider).valueOrNull?.length ?? 0;
    final partiesCount = ref.watch(partiesNotifierProvider).valueOrNull?.length ?? (customersCount + suppliersCount);
    final accountsCount = ref.watch(accountsNotifierProvider).valueOrNull?.length ?? 0;
    final groupsCount = ref.watch(accountGroupsNotifierProvider).valueOrNull?.length ?? 0;

    return PageContainer(
      title: 'MASTERS DIRECTORY',
      subtitle: 'Central repository of products, contacts, and accounting chart of accounts',
      breadcrumbs: const ['Home', 'Masters'],
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // KPI Summary Row
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final crossAxisCount = isWide ? 4 : 2;

                return GridView.count(
                  crossAxisCount: crossAxisCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: isWide ? 2.1 : 1.8,
                  children: [
                    StatCard(
                      title: 'Active Products',
                      value: productsCount.toString(),
                      subtitle: '$categoriesCount categories configured',
                      icon: Icons.inventory_2_outlined,
                      accentColor: AppColors.accent,
                    ),
                    StatCard(
                      title: 'Customer Directory',
                      value: customersCount.toString(),
                      subtitle: 'Sundry Debtors with ledgers',
                      icon: Icons.people_outline,
                      accentColor: AppColors.credit,
                    ),
                    StatCard(
                      title: 'Supplier Directory',
                      value: suppliersCount.toString(),
                      subtitle: 'Sundry Creditors with ledgers',
                      icon: Icons.local_shipping_outlined,
                      accentColor: AppColors.warning,
                    ),
                    StatCard(
                      title: 'Chart of Accounts',
                      value: accountsCount.toString(),
                      subtitle: 'Across $groupsCount account groups',
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: AppColors.primaryHeader,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            // Modules Section 1: Products & Inventory Masters
            _buildSectionHeader('PRODUCT & INVENTORY MASTERS', 'Item catalog, categories, measurement units, and tax rates'),
            const SizedBox(height: 12),
            _buildGridRow([
              _buildNavCard(
                title: 'Products & Items',
                description: 'Manage sales & purchase rates, stock minimums, and tax assignments.',
                icon: Icons.category_outlined,
                route: '/masters/products',
                count: productsCount,
              ),
              _buildNavCard(
                title: 'Product Categories',
                description: 'Organize items into hierarchical product categories.',
                icon: Icons.folder_outlined,
                route: '/masters/categories',
                count: categoriesCount,
              ),
              _buildNavCard(
                title: 'Units of Measure',
                description: 'Configure standard GST UQC codes (KG, PCS, BOX) and decimal precisions.',
                icon: Icons.straighten_outlined,
                route: '/masters/units',
              ),
              _buildNavCard(
                title: 'GST Tax Rates',
                description: 'Configure standard GST slabs (0%, 5%, 12%, 18%, 28%) and cess.',
                icon: Icons.percent_outlined,
                route: '/masters/tax-rates',
              ),
            ]),
            const SizedBox(height: 24),

            // Modules Section 2: Contact Masters
            _buildSectionHeader('CONTACT MASTERS', 'Customer debtors and supplier creditors linked to double-entry ledgers'),
            const SizedBox(height: 12),
            _buildGridRow([
              _buildNavCard(
                title: 'Parties Directory',
                description: 'Unified management of Customers, Suppliers, and Dual Parties with PAN, GSTIN, and ledgers.',
                icon: Icons.badge_outlined,
                route: '/masters/parties',
                count: partiesCount,
              ),
              _buildNavCard(
                title: 'Customers (Debtors)',
                description: 'Customer contact details, GSTIN, credit limits, and linked accounts.',
                icon: Icons.people_outline,
                route: '/masters/customers',
                count: customersCount,
              ),
              _buildNavCard(
                title: 'Suppliers (Creditors)',
                description: 'Vendor master records, GSTIN, terms, and linked payable accounts.',
                icon: Icons.local_shipping_outlined,
                route: '/masters/suppliers',
                count: suppliersCount,
              ),
            ]),
            const SizedBox(height: 24),

            // Modules Section 3: Accounting Masters
            _buildSectionHeader('ACCOUNTING MASTERS', 'Chart of accounts and Tally-style accounting group hierarchy'),
            const SizedBox(height: 12),
            _buildGridRow([
              _buildNavCard(
                title: 'Account Groups',
                description: 'Assets, Liabilities, Equity, Income, Expenses, and custom sub-groups.',
                icon: Icons.account_tree_outlined,
                route: '/masters/account-groups',
                count: groupsCount,
              ),
              _buildNavCard(
                title: 'Chart of Accounts',
                description: 'General ledger accounts, cash, banks, opening balances (DR/CR).',
                icon: Icons.account_balance_wallet_outlined,
                route: '/masters/accounts',
                count: accountsCount,
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: AppColors.textPrimary)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildGridRow(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final count = isWide ? cards.length : 2;

        return GridView.count(
          crossAxisCount: count,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: isWide ? 1.35 : 1.45,
          children: cards,
        );
      },
    );
  }

  Widget _buildNavCard({
    required String title,
    required String description,
    required IconData icon,
    required String route,
    int? count,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onNavigate?.call(route),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryHeader.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(icon, size: 20, color: AppColors.primaryHeader),
                  ),
                  if (count != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Text('$count records', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Row(
                children: [
                  Text('Manage Master', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.accent)),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward, size: 12, color: AppColors.accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

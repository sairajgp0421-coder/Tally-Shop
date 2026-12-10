import 'package:flutter/material.dart';
import '../../features/auth/domain/user_profile.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

/// Navigation item model for sidebar
class SidebarItem {
  final String title;
  final String route;
  final IconData icon;
  final String? shortcut;
  final List<SidebarItem>? children;

  const SidebarItem({
    required this.title,
    required this.route,
    required this.icon,
    this.shortcut,
    this.children,
  });
}

/// Professional Accounting Sidebar Navigation
class AppSidebar extends StatefulWidget {
  final String currentRoute;
  final ValueChanged<String> onNavigate;
  final UserProfile? currentUser;
  final VoidCallback? onLogout;

  const AppSidebar({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    this.currentUser,
    this.onLogout,
  });

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  final Set<String> _expandedSections = <String>{};

  final List<SidebarItem> _menuItems = const [
    SidebarItem(
      title: 'Dashboard',
      route: '/dashboard',
      icon: Icons.dashboard_outlined,
      shortcut: 'F1',
    ),
    SidebarItem(
      title: 'Transactions',
      route: '/transactions',
      icon: Icons.receipt_long_outlined,
      shortcut: 'F8',
      children: [
        SidebarItem(title: 'Sales', route: '/transactions/sales', icon: Icons.point_of_sale, shortcut: 'F8'),
        SidebarItem(title: 'Purchase', route: '/transactions/purchase', icon: Icons.shopping_bag_outlined, shortcut: 'F9'),
        SidebarItem(title: 'Receipt', route: '/transactions/receipt', icon: Icons.arrow_downward, shortcut: 'F6'),
        SidebarItem(title: 'Payment', route: '/transactions/payment', icon: Icons.arrow_upward, shortcut: 'F5'),
        SidebarItem(title: 'Expense', route: '/transactions/expense', icon: Icons.money_off, shortcut: 'F10'),
        SidebarItem(title: 'Contra', route: '/transactions/contra', icon: Icons.swap_horiz, shortcut: 'F4'),
        SidebarItem(title: 'Journal', route: '/transactions/journal', icon: Icons.menu_book, shortcut: 'F7'),
        SidebarItem(title: 'Credit Note', route: '/transactions/credit-note', icon: Icons.undo, shortcut: 'Ctrl+F8'),
        SidebarItem(title: 'Debit Note', route: '/transactions/debit-note', icon: Icons.redo, shortcut: 'Ctrl+F9'),
      ],
    ),
    SidebarItem(
      title: 'Masters',
      route: '/masters',
      icon: Icons.inventory_2_outlined,
      children: [
        SidebarItem(title: 'Products', route: '/masters/products', icon: Icons.category_outlined),
        SidebarItem(title: 'Categories', route: '/masters/categories', icon: Icons.folder_outlined),
        SidebarItem(title: 'Units', route: '/masters/units', icon: Icons.straighten_outlined),
        SidebarItem(title: 'Parties', route: '/masters/parties', icon: Icons.badge_outlined),
        SidebarItem(title: 'Customers', route: '/masters/customers', icon: Icons.people_outline),
        SidebarItem(title: 'Suppliers', route: '/masters/suppliers', icon: Icons.local_shipping_outlined),
        SidebarItem(title: 'Accounts', route: '/masters/accounts', icon: Icons.account_balance_wallet_outlined),
        SidebarItem(title: 'Account Groups', route: '/masters/account-groups', icon: Icons.account_tree_outlined),
        SidebarItem(title: 'Tax Rates', route: '/masters/tax-rates', icon: Icons.percent_outlined),
      ],
    ),
    SidebarItem(
      title: 'Inventory',
      route: '/inventory',
      icon: Icons.warehouse_outlined,
      shortcut: 'Alt+F7',
    ),
    SidebarItem(
      title: 'Accounting',
      route: '/accounting',
      icon: Icons.account_balance_outlined,
      children: [
        SidebarItem(title: 'Purchase Register', route: '/accounting/purchase-register', icon: Icons.shopping_bag_outlined),
        SidebarItem(title: 'Sales Register', route: '/accounting/sales-register', icon: Icons.point_of_sale_outlined),
        SidebarItem(title: 'Day Book', route: '/accounting/day-book', icon: Icons.today_outlined),
        SidebarItem(title: 'Party Ledger', route: '/accounting/party-ledger', icon: Icons.people_outline),
        SidebarItem(title: 'General Ledger', route: '/accounting/ledger', icon: Icons.book_outlined),
        SidebarItem(title: 'Cash Book', route: '/accounting/cash-book', icon: Icons.payments_outlined),
        SidebarItem(title: 'Bank Book', route: '/accounting/bank-book', icon: Icons.account_balance),
        SidebarItem(title: 'Trial Balance', route: '/accounting/trial-balance', icon: Icons.balance_outlined),
        SidebarItem(title: 'Profit & Loss', route: '/accounting/profit-loss', icon: Icons.analytics_outlined),
        SidebarItem(title: 'Balance Sheet', route: '/accounting/balance-sheet', icon: Icons.table_chart_outlined),
        SidebarItem(title: 'Reconciliation & Audit', route: '/accounting/reconciliation', icon: Icons.verified_user_outlined),
      ],
    ),
    SidebarItem(
      title: 'GST Compliance',
      route: '/gst',
      icon: Icons.assessment_outlined,
    ),
    SidebarItem(
      title: 'Reports',
      route: '/reports',
      icon: Icons.bar_chart_outlined,
    ),
    SidebarItem(
      title: 'Settings',
      route: '/settings',
      icon: Icons.settings_outlined,
    ),
    SidebarItem(
      title: 'Data Migration',
      route: '/migration',
      icon: Icons.upload_file_outlined,
    ),
    SidebarItem(
      title: 'System Monitoring',
      route: '/maintenance',
      icon: Icons.monitor_heart_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppConstants.sidebarWidth,
      color: AppColors.sidebarBg,
      child: Column(
        children: [
          // Brand Logo Header in Sidebar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white10)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset(
                      AppConstants.logoAssetPath,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.account_balance_wallet,
                        color: AppColors.primaryHeader,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.brandName,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Shop Edition',
                      style: TextStyle(color: Colors.white38, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: _menuItems.map((item) => _buildMenuItem(item)).toList(),
            ),
          ),
          const Divider(color: Colors.white12),
          _buildUserFooter(),
        ],
      ),
    );
  }

  Widget _buildMenuItem(SidebarItem item) {
    final isSelected = widget.currentRoute == item.route;
    final hasChildren = item.children != null && item.children!.isNotEmpty;
    final isExpanded = _expandedSections.contains(item.route);
    final hasAccess = widget.currentUser?.canAccessRoute(item.route) ?? true;

    if (hasChildren) {
      final isChildSelected = item.children!.any((c) => c.route == widget.currentRoute);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Material(
              color: isChildSelected && !isSelected ? Colors.white.withValues(alpha: 0.05) : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
                leading: Icon(
                  item.icon,
                  size: 18,
                  color: !hasAccess
                      ? Colors.white24
                      : (isChildSelected ? AppColors.accent : Colors.white70),
                ),
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isChildSelected ? FontWeight.w600 : FontWeight.w500,
                    color: !hasAccess
                        ? Colors.white30
                        : (isChildSelected ? Colors.white : Colors.white70),
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!hasAccess)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.lock_outline, size: 12, color: Colors.white24),
                      )
                    else if (item.shortcut != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)),
                        child: Text(item.shortcut!, style: const TextStyle(color: Colors.white38, fontSize: 9)),
                      ),
                    Icon(
                      isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      size: 16,
                      color: Colors.white54,
                    ),
                  ],
                ),
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedSections.remove(item.route);
                    } else {
                      _expandedSections.add(item.route);
                    }
                  });
                  widget.onNavigate(item.route);
                },
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Column(
                children: item.children!.map((child) => _buildSubMenuItem(child)).toList(),
              ),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: isSelected ? AppColors.sidebarSelected : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
          visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
          leading: Icon(
            item.icon,
            size: 18,
            color: !hasAccess
                ? Colors.white24
                : (isSelected ? AppColors.accent : Colors.white70),
          ),
          title: Text(
            item.title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: !hasAccess
                  ? Colors.white30
                  : (isSelected ? Colors.white : Colors.white70),
            ),
          ),
          trailing: !hasAccess
              ? const Icon(Icons.lock_outline, size: 12, color: Colors.white24)
              : (item.shortcut != null
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)),
                      child: Text(item.shortcut!, style: const TextStyle(color: Colors.white38, fontSize: 9)),
                    )
                  : null),
          onTap: () => widget.onNavigate(item.route),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem(SidebarItem item) {
    final isSelected = widget.currentRoute == item.route;
    final hasAccess = widget.currentUser?.canAccessRoute(item.route) ?? true;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: isSelected ? AppColors.sidebarSelected : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
          visualDensity: const VisualDensity(horizontal: 0, vertical: -3),
          leading: Icon(
            item.icon,
            size: 15,
            color: !hasAccess
                ? Colors.white24
                : (isSelected ? AppColors.accent : Colors.white54),
          ),
          title: Text(
            item.title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: !hasAccess
                  ? Colors.white24
                  : (isSelected ? Colors.white : Colors.white60),
            ),
          ),
          trailing: !hasAccess
              ? const Icon(Icons.lock_outline, size: 10, color: Colors.white24)
              : (item.shortcut != null
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)),
                      child: Text(item.shortcut!, style: const TextStyle(color: Colors.white38, fontSize: 8)),
                    )
                  : null),
          onTap: () => widget.onNavigate(item.route),
        ),
      ),
    );
  }

  Widget _buildUserFooter() {
    final userName = widget.currentUser?.fullName ?? 'Admin Owner';
    final userEmail = widget.currentUser?.email ?? 'admin@shop.local';
    final initial = userName.isNotEmpty ? userName[0].toUpperCase() : 'A';

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.accent,
            child: Text(
              initial,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userName,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  userEmail,
                  style: const TextStyle(color: AppColors.textMutedDark, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white54, size: 16),
            onPressed: widget.onLogout,
            tooltip: 'Sign Out',
          ),
        ],
      ),
    );
  }
}

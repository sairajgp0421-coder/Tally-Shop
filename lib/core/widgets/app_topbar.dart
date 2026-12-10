import 'package:flutter/material.dart';
import '../../features/auth/domain/user_profile.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

/// Top system navigation bar
class AppTopbar extends StatelessWidget {
  final VoidCallback? onToggleSidebar;
  final VoidCallback? onSettingsPressed;
  final VoidCallback? onLogoutPressed;
  final UserProfile? currentUser;
  final String shopName;
  final String financialYear;

  const AppTopbar({
    super.key,
    this.onToggleSidebar,
    this.onSettingsPressed,
    this.onLogoutPressed,
    this.currentUser,
    this.shopName = AppConstants.defaultShopName,
    this.financialYear = 'FY 2026-27',
  });

  @override
  Widget build(BuildContext context) {
    final roleText = currentUser != null
        ? '${currentUser!.role.displayName} (${currentUser!.isOwnerOrAdmin ? 'Full Access' : 'Limited'})'
        : 'Guest';

    return Container(
      height: AppConstants.topbarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: AppColors.primaryHeader,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < AppConstants.tabletBreakpoint;

          return Row(
            children: [
              if (isCompact && onToggleSidebar != null) ...[
                IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: onToggleSidebar,
                  tooltip: 'Toggle Navigation',
                ),
                const SizedBox(width: 8),
              ],

              // Brand Logo & Shop Name
              Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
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
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    AppConstants.brandName,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      letterSpacing: 1.1,
                    ),
                  ),
                  Text(
                    isCompact ? 'Accounting' : 'Shop Accounting',
                    style: const TextStyle(color: AppColors.textMutedDark, fontSize: 9),
                  ),
                ],
              ),
              const SizedBox(width: 16),

              // Shop Name Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  shopName,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const Spacer(),

              // Right-hand status and profile area
              if (!isCompact) ...[
                // Financial Year Indicator
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today, size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        '$financialYear (Active)',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
              ],

              // User Profile & Role Area
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (currentUser?.isOwnerOrAdmin ?? false)
                      ? AppColors.credit.withValues(alpha: 0.2)
                      : AppColors.warning.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: (currentUser?.isOwnerOrAdmin ?? false)
                        ? AppColors.credit.withValues(alpha: 0.5)
                        : AppColors.warning.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.admin_panel_settings, size: 13, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      roleText,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Settings Icon Action
              if (currentUser?.isOwnerOrAdmin ?? false)
                IconButton(
                  icon: const Icon(Icons.settings, color: Colors.white70, size: 18),
                  onPressed: onSettingsPressed,
                  tooltip: 'Settings',
                ),

              // Logout Icon Action
              if (currentUser != null && onLogoutPressed != null)
                IconButton(
                  icon: const Icon(Icons.logout, color: Colors.white70, size: 18),
                  onPressed: onLogoutPressed,
                  tooltip: 'Sign Out',
                ),
            ],
          );
        },
      ),
    );
  }
}

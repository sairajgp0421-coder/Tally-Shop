import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/page_container.dart';

class AccessDeniedPage extends StatelessWidget {
  final String attemptedRoute;
  final String userRole;
  final VoidCallback onReturnToDashboard;

  const AccessDeniedPage({
    super.key,
    required this.attemptedRoute,
    required this.userRole,
    required this.onReturnToDashboard,
  });

  @override
  Widget build(BuildContext context) {
    return PageContainer(
      title: 'ACCESS RESTRICTED',
      subtitle: 'Security & Role-Based Authorization Enforcement',
      breadcrumbs: const ['Home', 'Security', 'Access Denied'],
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.debit.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.shield_outlined, size: 48, color: AppColors.debit),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Access Denied — Insufficient Permissions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your role ($userRole) does not have authorization to view or manage the requested route:',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundLight,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(
                      attemptedRoute,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.debit,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'This incident has been logged. If you require access to financial ledgers, GST filings, or shop settings, please request permission elevation from the Owner / Administrator.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: 'Return to Operational Dashboard',
                    icon: Icons.dashboard_outlined,
                    onPressed: onReturnToDashboard,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

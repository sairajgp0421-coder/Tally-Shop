import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/page_container.dart';
import '../../maintenance/models/maintenance_models.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../../reports/providers/reports_provider.dart';

class AccountingReconciliationPage extends ConsumerWidget {
  final void Function(String route)? onNavigate;

  const AccountingReconciliationPage({
    super.key,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(activeReportFilterProvider);
    final auditAsync = ref.watch(comprehensiveAccountingAuditProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy');

    return PageContainer(
      title: 'ACCOUNTING RECONCILIATION & INTEGRITY DASHBOARD',
      subtitle: 'Phase A12 — Unified Double-Entry Verification & Cross-Module Equilibrium Hub',
      breadcrumbs: const ['Home', 'Accounting', 'Reconciliation & Audit'],
      isScrollable: true,
      actions: [
        // Date Range Selector
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: DateTimeRange(start: filter.dateFrom, end: filter.dateTo),
            );
            if (picked != null) {
              ref.read(activeReportFilterProvider.notifier).state =
                  filter.copyWith(dateFrom: picked.start, dateTo: picked.end);
            }
          },
          icon: const Icon(Icons.calendar_today, size: 14),
          label: Text(
            '${dateFormat.format(filter.dateFrom)} → ${dateFormat.format(filter.dateTo)}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),

        // Refresh Audit Button
        AppButton(
          label: 'Run Integrity Audit',
          icon: Icons.refresh,
          variant: AppButtonVariant.primary,
          onPressed: () {
            ref.invalidate(comprehensiveAccountingAuditProvider);
          },
        ),
      ],
      child: auditAsync.when(
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.all(48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'Executing Full 12-Point Accounting Reconciliation Audit...',
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                ),
                SizedBox(height: 4),
                Text(
                  'Verifying double-entry vouchers, registers, bill settlements, inventory & financial statements',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
        error: (e, st) => Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 36),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Audit Execution Failed', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('$e', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                  ],
                ),
              ),
            ],
          ),
        ),
        data: (audit) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Overall Audit Status Strip
            _buildOverallStatusBanner(audit),
            const SizedBox(height: 16),

            // 2. High-Level KPI Equilibrium Cards
            _buildEquilibriumKpiGrid(audit),
            const SizedBox(height: 20),

            // 3. Discrepancies Alert Panel (if any)
            if (audit.discrepancies.isNotEmpty) ...[
              _buildDiscrepanciesPanel(audit),
              const SizedBox(height: 20),
            ],

            // 4. Detailed 12-Point Audit Checklist Table
            _buildChecklistCard(context, audit),
            const SizedBox(height: 24),

            // 5. Quick Navigation & Traceability Strip
            _buildNavigationStrip(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // WIDGET BUILDERS
  // ==========================================================================

  Widget _buildOverallStatusBanner(ComprehensiveAccountingAudit audit) {
    final isPass = audit.overallStatus == CheckStatus.pass;
    final isWarn = audit.overallStatus == CheckStatus.warn;

    final bgColor = isPass
        ? const Color(0xFFF0FDF4)
        : isWarn
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFFEF2F2);

    final borderColor = isPass
        ? const Color(0xFF86EFAC)
        : isWarn
            ? const Color(0xFFFDE68A)
            : const Color(0xFFFCA5A5);

    final textColor = isPass
        ? const Color(0xFF166534)
        : isWarn
            ? const Color(0xFF92400E)
            : const Color(0xFF991B1B);

    final icon = isPass
        ? Icons.verified
        : isWarn
            ? Icons.warning_amber
            : Icons.dangerous;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 36),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPass
                      ? 'OVERALL ACCOUNTING STATUS: 100% RECONCILED (PASS)'
                      : isWarn
                          ? 'OVERALL ACCOUNTING STATUS: AUDIT WARNINGS DETECTED'
                          : 'OVERALL ACCOUNTING STATUS: CRITICAL DISCREPANCIES DETECTED (FAIL)',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isPass
                      ? 'Every double-entry equation, register, bill-wise settlement, inventory movement, and financial report holds complete equilibrium. Zero fake balancing adjustments detected.'
                      : 'Accounting discrepancies detected in authoritative data. The system truthfully exposes all variances without mutative or artificial balancing.',
                  style: TextStyle(color: textColor.withValues(alpha: 0.9), fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isPass ? Colors.green.shade700 : (isWarn ? Colors.amber.shade800 : Colors.red.shade700),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              isPass ? 'A12 CERTIFIED' : '${audit.discrepancies.length} ISSUES',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEquilibriumKpiGrid(ComprehensiveAccountingAudit audit) {
    return Row(
      children: [
        // 1. Double-Entry
        Expanded(
          child: _buildKpiCard(
            title: 'DOUBLE-ENTRY EQUILIBRIUM',
            status: audit.isDoubleEntryBalanced ? 'BALANCED' : 'IMBALANCE',
            isSuccess: audit.isDoubleEntryBalanced,
            icon: Icons.account_balance_outlined,
            detail: 'Total Debit ≡ Total Credit across all posted vouchers',
          ),
        ),
        const SizedBox(width: 12),

        // 2. Trial Balance
        Expanded(
          child: _buildKpiCard(
            title: 'TRIAL BALANCE',
            status: audit.isTrialBalanceBalanced ? 'EQUILIBRIUM' : 'VARIANCE',
            isSuccess: audit.isTrialBalanceBalanced,
            icon: Icons.balance_outlined,
            detail: 'Closing Debit == Closing Credit (0.00 discrepancy)',
          ),
        ),
        const SizedBox(width: 12),

        // 3. Balance Sheet
        Expanded(
          child: _buildKpiCard(
            title: 'BALANCE SHEET EQUATION',
            status: audit.isPnlAndBalanceSheetReconciled ? 'ASSETS ≡ LIAB + EQ' : 'IMBALANCE',
            isSuccess: audit.isPnlAndBalanceSheetReconciled,
            icon: Icons.table_chart_outlined,
            detail: 'Assets = Liabilities + Equity with linked P&L Net Profit',
          ),
        ),
        const SizedBox(width: 12),

        // 4. Settlement
        Expanded(
          child: _buildKpiCard(
            title: 'BILL-WISE SETTLEMENTS',
            status: audit.isOutstandingReconciled ? 'VALIDATED' : 'OVER-ALLOCATED',
            isSuccess: audit.isOutstandingReconciled,
            icon: Icons.receipt_long_outlined,
            detail: 'Outstanding = Document Total - Valid Allocations',
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String status,
    required bool isSuccess,
    required IconData icon,
    required String detail,
  }) {
    final color = isSuccess ? const Color(0xFF166534) : const Color(0xFF991B1B);
    final bgColor = isSuccess ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              status,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDiscrepanciesPanel(ComprehensiveAccountingAudit audit) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              Text(
                'DETECTED ACCOUNTING DISCREPANCIES (${audit.discrepancies.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'The following issues must be investigated at the source document or master record. Never invent balancing ledger entries to artificially mask discrepancies.',
            style: TextStyle(fontSize: 11, color: Colors.black87),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: audit.discrepancies.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, i) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Text(
                      audit.discrepancies[i],
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistCard(BuildContext context, ComprehensiveAccountingAudit audit) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                const Icon(Icons.checklist_rtl_outlined, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                const Text(
                  '12-POINT UNIFIED ACCOUNTING RECONCILIATION AUDIT',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                ),
                const Spacer(),
                Text(
                  'Audited At: ${DateFormat('dd-MMM-yyyy HH:mm:ss').format(audit.auditedAt)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Table(
            columnWidths: const {
              0: FixedColumnWidth(70),
              1: FlexColumnWidth(2.2),
              2: FixedColumnWidth(100),
              3: FlexColumnWidth(4),
            },
            border: TableBorder(
              horizontalInside: BorderSide(color: Colors.grey.shade200),
            ),
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.grey.shade100),
                children: const [
                  Padding(padding: EdgeInsets.all(10), child: Text('CODE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  Padding(padding: EdgeInsets.all(10), child: Text('AUDIT DOMAIN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  Padding(padding: EdgeInsets.all(10), child: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  Padding(padding: EdgeInsets.all(10), child: Text('RECONCILIATION FINDINGS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                ],
              ),
              ...audit.checks.map((item) {
                final isPass = item.status == CheckStatus.pass;
                final isWarn = item.status == CheckStatus.warn;

                final statusColor = isPass
                    ? const Color(0xFF166534)
                    : isWarn
                        ? const Color(0xFF92400E)
                        : const Color(0xFF991B1B);

                final statusBg = isPass
                    ? const Color(0xFFF0FDF4)
                    : isWarn
                        ? const Color(0xFFFFFBEB)
                        : const Color(0xFFFEF2F2);

                return TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Text(item.code, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: AppColors.textMuted)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textPrimary)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.status.name.toUpperCase(),
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: statusColor),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      child: Text(item.message, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationStrip(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CROSS-MODULE AUDIT DRILL-DOWN & REGISTER ACCESS',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/trial-balance'),
                icon: const Icon(Icons.balance_outlined, size: 14),
                label: const Text('Trial Balance'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/day-book'),
                icon: const Icon(Icons.today_outlined, size: 14),
                label: const Text('Day Book'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/purchase-register'),
                icon: const Icon(Icons.shopping_bag_outlined, size: 14),
                label: const Text('Purchase Register'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/sales-register'),
                icon: const Icon(Icons.point_of_sale_outlined, size: 14),
                label: const Text('Sales Register'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/party-ledger'),
                icon: const Icon(Icons.people_outline, size: 14),
                label: const Text('Party Ledgers'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/profit-loss'),
                icon: const Icon(Icons.analytics_outlined, size: 14),
                label: const Text('Profit & Loss'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/accounting/balance-sheet'),
                icon: const Icon(Icons.table_chart_outlined, size: 14),
                label: const Text('Balance Sheet'),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigate?.call('/maintenance'),
                icon: const Icon(Icons.monitor_heart_outlined, size: 14),
                label: const Text('System Health Hub'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

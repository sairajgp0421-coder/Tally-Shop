import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_version.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/page_container.dart';
import '../models/maintenance_models.dart';
import '../providers/maintenance_providers.dart';

class MaintenanceDashboardPage extends ConsumerStatefulWidget {
  const MaintenanceDashboardPage({super.key});

  @override
  ConsumerState<MaintenanceDashboardPage> createState() => _MaintenanceDashboardPageState();
}

class _MaintenanceDashboardPageState extends ConsumerState<MaintenanceDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Tab> _tabs = const [
    Tab(icon: Icon(Icons.dashboard_customize_outlined, size: 16), text: 'System & Health'),
    Tab(icon: Icon(Icons.analytics_outlined, size: 16), text: 'Diagnostics Audit'),
    Tab(icon: Icon(Icons.warning_amber_outlined, size: 16), text: 'Business Anomalies'),
    Tab(icon: Icon(Icons.bug_report_outlined, size: 16), text: 'Error Log'),
    Tab(icon: Icon(Icons.menu_book_outlined, size: 16), text: 'Release Notes & SOP'),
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

  void _refreshAll() {
    ref.invalidate(accountingHealthProvider);
    ref.invalidate(inventoryHealthProvider);
    ref.invalidate(businessAnomaliesProvider);
    ref.invalidate(backupHealthProvider);
    ref.read(errorLogProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    return PageContainer(
      title: 'Continuous Maintenance & System Monitoring Hub',
      subtitle: 'Version control, business anomaly detection, accounting integrity & backup monitoring',
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Refresh Audit',
          icon: Icons.refresh,
          variant: AppButtonVariant.secondary,
          onPressed: _refreshAll,
        ),
      ],
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              tabs: _tabs,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildSystemOverviewTab(),
                _buildDiagnosticsAuditTab(),
                _buildBusinessAnomaliesTab(),
                _buildErrorLogTab(),
                _buildReleaseNotesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: SYSTEM & HEALTH OVERVIEW
  // ==========================================================================
  Widget _buildSystemOverviewTab() {
    final acctAsync = ref.watch(accountingHealthProvider);
    final invAsync = ref.watch(inventoryHealthProvider);
    final backupAsync = ref.watch(backupHealthProvider);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Version & Environment Banner
          Card(
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.verified_outlined, color: Colors.blue, size: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppVersionInfo.appName} — Production Release ${AppVersionInfo.releaseTag}',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue.shade900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Version ${AppVersionInfo.version} | Build #${AppVersionInfo.buildNumber} | Channel: ${AppVersionInfo.channel.toUpperCase()} | Release Date: ${AppVersionInfo.releaseDate}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text('PRODUCTION LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Top 3 Live Health Meters
          Row(
            children: [
              // 1. Accounting Health Card
              Expanded(
                child: acctAsync.when(
                  loading: () => _buildLoadingCard('Accounting Health'),
                  error: (e, _) => _buildErrorCard('Accounting Health', '$e'),
                  data: (acct) => _buildStatusCard(
                    title: 'Accounting Health',
                    status: acct.isHealthy ? 'BALANCED' : 'IMBALANCE',
                    color: acct.isHealthy ? Colors.green : Colors.red,
                    icon: Icons.account_balance,
                    detail: 'Dr: ₹${acct.totalDebit.toStringAsFixed(2)} | Cr: ₹${acct.totalCredit.toStringAsFixed(2)} (Diff: ₹${acct.discrepancy.toStringAsFixed(2)})',
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // 2. Inventory Health Card
              Expanded(
                child: invAsync.when(
                  loading: () => _buildLoadingCard('Inventory Health'),
                  error: (e, _) => _buildErrorCard('Inventory Health', '$e'),
                  data: (inv) => _buildStatusCard(
                    title: 'Inventory Health',
                    status: inv.isHealthy ? 'CONSISTENT' : 'NEGATIVE STOCK',
                    color: inv.isHealthy ? Colors.green : Colors.amber.shade800,
                    icon: Icons.inventory_2,
                    detail: '${inv.totalProductsAudited} Products | Neg Stock: ${inv.negativeStockCount} | Val: ₹${inv.totalInventoryValuation.toStringAsFixed(2)}',
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // 3. Backup Health Card
              Expanded(
                child: backupAsync.when(
                  loading: () => _buildLoadingCard('Backup Status'),
                  error: (e, _) => _buildErrorCard('Backup Status', '$e'),
                  data: (bck) => _buildStatusCard(
                    title: 'Backup Status',
                    status: bck.isHealthy ? 'UP TO DATE' : 'OVERDUE',
                    color: bck.isHealthy ? Colors.green : Colors.orange,
                    icon: Icons.backup,
                    detail: bck.lastBackupNumber != null
                        ? '${bck.lastBackupNumber} (${bck.ageHours}h ago, ${bck.totalBackupsArchived} snaps)'
                        : 'No backups found',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Backup Overdue Alert Banner if applicable
          backupAsync.maybeWhen(
            data: (bck) {
              if (bck.isOverdue) {
                return Card(
                  color: Colors.orange.shade50,
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber, color: Colors.orange, size: 28),
                    title: const Text('Backup Routine Alert: Backup is Overdue', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                    subtitle: Text('Last backup was taken ${bck.ageHours} hours ago. Production policy requires a daily backup snapshot every evening.'),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard({
    required String title,
    required String status,
    required Color color,
    required IconData icon,
    required String detail,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black54)),
                Icon(icon, color: color, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
              child: Text(status, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            const SizedBox(height: 8),
            Text(detail, style: const TextStyle(fontSize: 11, color: Colors.grey), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard(String title) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(child: Column(children: [Text(title), const SizedBox(height: 8), const CircularProgressIndicator()])),
      ),
    );
  }

  Widget _buildErrorCard(String title, String err) {
    return Card(
      color: Colors.red.shade50,
      child: Padding(padding: const EdgeInsets.all(16), child: Text('$title Error: $err', style: const TextStyle(color: Colors.red))),
    );
  }

  // ==========================================================================
  // TAB 2: DIAGNOSTICS AUDIT
  // ==========================================================================
  Widget _buildDiagnosticsAuditTab() {
    final acctAsync = ref.watch(accountingHealthProvider);
    final invAsync = ref.watch(inventoryHealthProvider);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Accounting Diagnostics
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Double-Entry Accounting Equilibrium Audit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  acctAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Error: $e'),
                    data: (acct) => Table(
                      border: TableBorder.all(color: Colors.grey.shade300),
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: Colors.grey.shade100),
                          children: const [
                            Padding(padding: EdgeInsets.all(8), child: Text('Audit Metric', style: TextStyle(fontWeight: FontWeight.bold))),
                            Padding(padding: EdgeInsets.all(8), child: Text('Calculated Value', style: TextStyle(fontWeight: FontWeight.bold))),
                            Padding(padding: EdgeInsets.all(8), child: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                          ],
                        ),
                        TableRow(children: [
                          const Padding(padding: EdgeInsets.all(8), child: Text('Total Closing Debits')),
                          Padding(padding: const EdgeInsets.all(8), child: Text('₹${acct.totalDebit.toStringAsFixed(2)}')),
                          const Padding(padding: EdgeInsets.all(8), child: Text('Audited', style: TextStyle(color: Colors.green))),
                        ]),
                        TableRow(children: [
                          const Padding(padding: EdgeInsets.all(8), child: Text('Total Closing Credits')),
                          Padding(padding: const EdgeInsets.all(8), child: Text('₹${acct.totalCredit.toStringAsFixed(2)}')),
                          const Padding(padding: EdgeInsets.all(8), child: Text('Audited', style: TextStyle(color: Colors.green))),
                        ]),
                        TableRow(children: [
                          const Padding(padding: EdgeInsets.all(8), child: Text('Double-Entry Discrepancy')),
                          Padding(padding: const EdgeInsets.all(8), child: Text('₹${acct.discrepancy.toStringAsFixed(2)}')),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              acct.isTrialBalanceBalanced ? 'EQUILIBRIUM (0.00)' : 'IMBALANCE DETECTED',
                              style: TextStyle(color: acct.isTrialBalanceBalanced ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Inventory Diagnostics
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Inventory Stock Consistency Audit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  invAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Error: $e'),
                    data: (inv) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          dense: true,
                          leading: Icon(inv.negativeStockCount == 0 ? Icons.check_circle : Icons.warning, color: inv.negativeStockCount == 0 ? Colors.green : Colors.orange),
                          title: Text('Negative Stock Items: ${inv.negativeStockCount}'),
                          subtitle: Text(inv.negativeStockCount == 0 ? 'Zero negative stock items detected.' : 'Items: ${inv.negativeStockProductNames.join(", ")}'),
                        ),
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.check_circle, color: Colors.green),
                          title: Text('Total Inventory Valuation: ₹${inv.totalInventoryValuation.toStringAsFixed(2)}'),
                          subtitle: Text('Audited across ${inv.totalProductsAudited} active product catalog items.'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 3: BUSINESS ANOMALIES MONITORING
  // ==========================================================================
  Widget _buildBusinessAnomaliesTab() {
    final anomAsync = ref.watch(businessAnomaliesProvider);

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Business Anomaly Warnings (Owner Investigation Panel)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              const Text(
                'Anomalies are flagged for manual inspection. The system never modifies historical accounting or inventory data automatically.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              anomAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error: $e'),
                data: (anomalies) {
                  if (anomalies.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      child: Column(
                        children: const [
                          Icon(Icons.check_circle_outline, color: Colors.green, size: 48),
                          SizedBox(height: 12),
                          Text('Zero Business Anomalies Detected', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green)),
                          SizedBox(height: 4),
                          Text('All accounting ledgers, voucher numbers, and inventory stock equations are healthy.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: anomalies.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) {
                      final a = anomalies[i];
                      return ListTile(
                        leading: Icon(
                          a.severity == AnomalySeverity.critical ? Icons.dangerous : Icons.warning_amber,
                          color: a.severity == AnomalySeverity.critical ? Colors.red : Colors.orange,
                        ),
                        title: Text(a.message, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Entity: ${a.entityReference} | Type: ${a.type.title}'),
                            Text('Suggested Action: ${a.suggestedAction}', style: const TextStyle(color: Colors.blueGrey)),
                          ],
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: a.severity == AnomalySeverity.critical ? Colors.red.shade100 : Colors.orange.shade100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            a.severity.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: a.severity == AnomalySeverity.critical ? Colors.red.shade800 : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 4: ERROR LOG REGISTER
  // ==========================================================================
  Widget _buildErrorLogTab() {
    final logsAsync = ref.watch(errorLogProvider);

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Application Error Log Register', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  TextButton.icon(
                    onPressed: () => ref.read(errorLogProvider.notifier).clearResolved(),
                    icon: const Icon(Icons.cleaning_services, size: 16),
                    label: const Text('Clear Resolved'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              logsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error loading logs: $e'),
                data: (logs) {
                  if (logs.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      child: Column(
                        children: const [
                          Icon(Icons.shield_outlined, color: Colors.green, size: 40),
                          SizedBox(height: 8),
                          Text('No runtime errors recorded.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                          Text('Application operating cleanly with zero unhandled exceptions.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) {
                      final log = logs[i];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          log.isResolved ? Icons.check_circle_outline : Icons.error_outline,
                          color: log.isResolved ? Colors.grey : Colors.red,
                        ),
                        title: Text('[${log.module}] ${log.errorType}: ${log.message}'),
                        subtitle: Text('${DateFormat('dd-MMM-yyyy HH:mm:ss').format(log.timestamp)} | Severity: ${log.severity.name.toUpperCase()}'),
                        trailing: IconButton(
                          icon: Icon(log.isResolved ? Icons.undo : Icons.done, color: log.isResolved ? Colors.grey : Colors.green),
                          tooltip: log.isResolved ? 'Mark Unresolved' : 'Mark Resolved',
                          onPressed: () => ref.read(errorLogProvider.notifier).resolve(log.id),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 5: RELEASE NOTES & SOP
  // ==========================================================================
  Widget _buildReleaseNotesTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // SOP Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Safe Bug-Fix & Maintenance Workflow (SOP)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 12),
                  Text(
                    '1. Bug Report & Reproduction: Identify issue in testing environment without touching production.\n'
                    '2. Root Cause Analysis: Isolate logic in data layer or presentation widget.\n'
                    '3. Database Migration Control: If schema is modified, create a numbered migration (e.g. 010_...sql).\n'
                    '4. Test Execution: Run automated regression suite (flutter test) to ensure zero regressions.\n'
                    '5. Safety Backup: Take an automated snapshot prior to applying any code/db updates.\n'
                    '6. Release & Tagging: Bump semantic version (MAJOR.MINOR.PATCH) and log in CHANGELOG.md.',
                    style: TextStyle(fontSize: 13, height: 1.6),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Release Notes Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Release History & Changelog', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  ...AppVersionInfo.releaseHistory.map((item) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Version ${item.version} (${item.releaseTag})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              Text(item.releaseDate, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                          const Divider(),
                          if (item.added.isNotEmpty) ...[
                            const Text('Added:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                            ...item.added.map((a) => Text('• $a', style: const TextStyle(fontSize: 12))),
                            const SizedBox(height: 8),
                          ],
                          if (item.improved.isNotEmpty) ...[
                            const Text('Improved:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                            ...item.improved.map((im) => Text('• $im', style: const TextStyle(fontSize: 12))),
                            const SizedBox(height: 8),
                          ],
                          if (item.fixed.isNotEmpty) ...[
                            const Text('Fixed:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                            ...item.fixed.map((f) => Text('• $f', style: const TextStyle(fontSize: 12))),
                            const SizedBox(height: 8),
                          ],
                          if (item.security.isNotEmpty) ...[
                            const Text('Security:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple)),
                            ...item.security.map((s) => Text('• $s', style: const TextStyle(fontSize: 12))),
                          ],
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

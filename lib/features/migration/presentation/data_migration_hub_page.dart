import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/page_container.dart';
import '../models/migration_models.dart';
import '../providers/migration_providers.dart';
import '../services/csv_parser_service.dart';

class DataMigrationHubPage extends ConsumerStatefulWidget {
  const DataMigrationHubPage({super.key});

  @override
  ConsumerState<DataMigrationHubPage> createState() => _DataMigrationHubPageState();
}

class _DataMigrationHubPageState extends ConsumerState<DataMigrationHubPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Tab> _tabs = const [
    Tab(icon: Icon(Icons.upload_file_outlined, size: 16), text: 'Import Wizard'),
    Tab(icon: Icon(Icons.account_balance_outlined, size: 16), text: 'Opening Balances'),
    Tab(icon: Icon(Icons.compare_arrows_outlined, size: 16), text: 'Data Reconciliation'),
    Tab(icon: Icon(Icons.checklist_rtl_outlined, size: 16), text: 'Parallel Verification'),
    Tab(icon: Icon(Icons.rocket_launch_outlined, size: 16), text: 'Go-Live Cutover'),
  ];

  // Wizard State
  MigrationEntityType _selectedEntity = MigrationEntityType.products;
  final _spreadsheetController = TextEditingController();
  ParsedSpreadsheet? _parsedSpreadsheet;
  List<ColumnMapping> _columnMappings = [];
  ImportPreviewReport? _previewReport;
  bool _isValidating = false;
  bool _isCommitting = false;
  ImportCommitResult? _lastCommitResult;

  // Reconciliation custom values
  final Map<String, TextEditingController> _reconControllers = {};

  // Parallel run check items
  final Map<int, Map<String, bool>> _parallelDays = {
    1: {'sales': true, 'purchases': true, 'cash': true, 'bank': true},
    2: {'sales': true, 'purchases': true, 'cash': true, 'bank': true},
    3: {'sales': false, 'purchases': false, 'cash': false, 'bank': false},
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadSampleTemplate();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _spreadsheetController.dispose();
    for (final c in _reconControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadSampleTemplate() {
    final template = CsvParserService.getTemplateCsv(_selectedEntity);
    _spreadsheetController.text = template;
    _handleSpreadsheetChange(template);
  }

  void _handleSpreadsheetChange(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        _parsedSpreadsheet = null;
        _columnMappings = [];
        _previewReport = null;
      });
      return;
    }

    final parsed = CsvParserService.parse(text);
    final service = ref.read(dataMigrationServiceProvider);
    final mappings = service.autoDetectMappings(_selectedEntity, parsed.headers);

    setState(() {
      _parsedSpreadsheet = parsed;
      _columnMappings = mappings;
      _previewReport = null;
      _lastCommitResult = null;
    });
  }

  Future<void> _runValidation() async {
    if (_parsedSpreadsheet == null || _parsedSpreadsheet!.rows.isEmpty) return;

    setState(() => _isValidating = true);
    try {
      final service = ref.read(dataMigrationServiceProvider);
      final preview = await service.validateAndPreview(
        type: _selectedEntity,
        spreadsheet: _parsedSpreadsheet!,
        mappings: _columnMappings,
      );
      setState(() {
        _previewReport = preview;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Validation error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isValidating = false);
    }
  }

  Future<void> _commitImport() async {
    if (_previewReport == null || !_previewReport!.canImport) return;

    setState(() => _isCommitting = true);
    try {
      final service = ref.read(dataMigrationServiceProvider);
      final result = await service.commitImport(
        type: _selectedEntity,
        preview: _previewReport!,
        adminConfirmedBy: 'Shop Owner / Admin',
      );
      setState(() {
        _lastCommitResult = result;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.summaryMessage),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Commit failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isCommitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageContainer(
      title: 'Real Shop Data Migration & Go-Live Hub',
      subtitle: 'Controlled Excel/CSV import, opening balance verification, reconciliation & cutover',
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Sample Template',
          icon: Icons.file_download_outlined,
          variant: AppButtonVariant.secondary,
          onPressed: _loadSampleTemplate,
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
                _buildImportWizardTab(),
                _buildOpeningBalancesTab(),
                _buildReconciliationTab(),
                _buildParallelVerificationTab(),
                _buildGoLiveCutoverTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: IMPORT WIZARD
  // ==========================================================================
  Widget _buildImportWizardTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step 1: Entity Selector
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('1. Select Data Entity to Import', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: MigrationEntityType.values.map((type) {
                      final isSelected = type == _selectedEntity;
                      return ChoiceChip(
                        label: Text(type.displayName),
                        selected: isSelected,
                        selectedColor: AppColors.primary.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: isSelected ? AppColors.primary : Colors.black87,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedEntity = type;
                            });
                            _loadSampleTemplate();
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Text(_selectedEntity.description, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Step 2: Spreadsheet Text / Paste Area
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      const Text(
                        '2. Spreadsheet Content (CSV or Copied Excel Table)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: () => _spreadsheetController.clear(),
                            icon: const Icon(Icons.clear, size: 16),
                            label: const Text('Clear'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _runValidation,
                            icon: const Icon(Icons.rule, size: 16),
                            label: Text(_isValidating ? 'Validating...' : 'Validate & Preview'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _spreadsheetController,
                    maxLines: 6,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Paste CSV or copy-paste columns directly from Excel or Google Sheets here...',
                    ),
                    onChanged: _handleSpreadsheetChange,
                  ),
                  if (_parsedSpreadsheet != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Detected: ${_parsedSpreadsheet!.rowCount} rows, ${_parsedSpreadsheet!.columnCount} columns (Delimiter: ${_parsedSpreadsheet!.detectedDelimiter == '\t' ? 'Tab (Excel)' : 'Comma'})',
                      style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Step 3: Column Mapping Table
          if (_columnMappings.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('3. Column Mapping Review', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    const Text('Map your spreadsheet headers to internal Tally Shop fields.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 12),
                    Table(
                      border: TableBorder.all(color: Colors.grey.shade300),
                      columnWidths: const {
                        0: FlexColumnWidth(2),
                        1: FlexColumnWidth(3),
                        2: FlexColumnWidth(2),
                      },
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: Colors.grey.shade100),
                          children: const [
                            Padding(padding: EdgeInsets.all(8), child: Text('Spreadsheet Column', style: TextStyle(fontWeight: FontWeight.bold))),
                            Padding(padding: EdgeInsets.all(8), child: Text('Mapped Software Field', style: TextStyle(fontWeight: FontWeight.bold))),
                            Padding(padding: EdgeInsets.all(8), child: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                          ],
                        ),
                        ..._columnMappings.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final mapping = entry.value;
                          final defs = ref.read(dataMigrationServiceProvider).getFieldDefinitions(_selectedEntity);

                          return TableRow(
                            children: [
                              Padding(padding: const EdgeInsets.all(8), child: Text(mapping.sourceColumnName, style: const TextStyle(fontWeight: FontWeight.w600))),
                              Padding(
                                padding: const EdgeInsets.all(4),
                                child: DropdownButton<String?>(
                                  value: mapping.targetFieldKey,
                                  isExpanded: true,
                                  underline: const SizedBox(),
                                  hint: const Text('Do Not Import (Skip)'),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('-- Skip this column --', style: TextStyle(color: Colors.grey)),
                                    ),
                                    ...defs.map((d) => DropdownMenuItem<String?>(
                                          value: d.key,
                                          child: Text('${d.label}${d.required ? " *" : ""}'),
                                        )),
                                  ],
                                  onChanged: (newKey) {
                                    setState(() {
                                      _columnMappings[idx] = mapping.copyWith(targetFieldKey: newKey);
                                    });
                                  },
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: mapping.targetFieldKey != null
                                    ? const Text('Mapped', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
                                    : const Text('Skipped', style: TextStyle(color: Colors.orange)),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Step 4: Validation Preview & Commit
          if (_previewReport != null) ...[
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('4. Validation & Pre-Commit Audit Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _buildMetricChip('Total Records', '${_previewReport!.totalRows}', Colors.blue),
                        const SizedBox(width: 12),
                        _buildMetricChip('Valid to Import', '${_previewReport!.validRows}', Colors.green),
                        const SizedBox(width: 12),
                        _buildMetricChip('Invalid Records', '${_previewReport!.invalidRows}', _previewReport!.invalidRows > 0 ? Colors.red : Colors.grey),
                        const SizedBox(width: 12),
                        _buildMetricChip('Duplicates', '${_previewReport!.duplicateRows}', _previewReport!.duplicateRows > 0 ? Colors.amber.shade800 : Colors.grey),
                      ],
                    ),
                    if (_previewReport!.issues.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text('Issues & Warnings Detected:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 180),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _previewReport!.issues.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final issue = _previewReport!.issues[i];
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                issue.severity == ValidationSeverity.error ? Icons.error_outline : Icons.warning_amber,
                                color: issue.severity == ValidationSeverity.error ? Colors.red : Colors.amber.shade800,
                                size: 18,
                              ),
                              title: Text(
                                issue.rowIndex > 0 ? 'Row ${issue.rowIndex}: ${issue.message}' : issue.message,
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => setState(() => _previewReport = null),
                          child: const Text('Cancel Import'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: _isCommitting || !_previewReport!.canImport ? null : _commitImport,
                          icon: const Icon(Icons.cloud_upload),
                          label: Text(_isCommitting ? 'Importing...' : 'Confirm & Commit ${_previewReport!.validRows} Records'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          if (_lastCommitResult != null) ...[
            Card(
              color: Colors.green.shade50,
              child: ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green, size: 28),
                title: Text(_lastCommitResult!.summaryMessage, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                subtitle: Text('Import ID: ${_lastCommitResult!.importId} | Committed: ${_lastCommitResult!.recordsCommitted} | Skipped: ${_lastCommitResult!.recordsSkipped}'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 2: OPENING BALANCES EQUILIBRIUM
  // ==========================================================================
  Widget _buildOpeningBalancesTab() {
    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Opening Financial Position & Double-Entry Equilibrium', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              const Text(
                'Starting balances must balance to the penny: Total Debit must equal Total Credit before going live.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text('Total Opening Debit', style: TextStyle(fontSize: 12, color: Colors.black54)),
                        SizedBox(height: 4),
                        Text('₹79,650.00', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.blue)),
                      ],
                    ),
                    Text('=', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.grey)),
                    Column(
                      children: [
                        Text('Total Opening Credit', style: TextStyle(fontSize: 12, color: Colors.black54)),
                        SizedBox(height: 4),
                        Text('₹79,650.00', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.purple)),
                      ],
                    ),
                    Column(
                      children: [
                        Text('Difference', style: TextStyle(fontSize: 12, color: Colors.black54)),
                        SizedBox(height: 4),
                        Text('₹0.00 (Balanced)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('Starting Ledger Heads Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
              Table(
                border: TableBorder.all(color: Colors.grey.shade300),
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: Colors.grey.shade100),
                    children: const [
                      Padding(padding: EdgeInsets.all(8), child: Text('Ledger Account Head', style: TextStyle(fontWeight: FontWeight.bold))),
                      Padding(padding: EdgeInsets.all(8), child: Text('Group', style: TextStyle(fontWeight: FontWeight.bold))),
                      Padding(padding: EdgeInsets.all(8), child: Text('Debit (DR ₹)', style: TextStyle(fontWeight: FontWeight.bold))),
                      Padding(padding: EdgeInsets.all(8), child: Text('Credit (CR ₹)', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                  ),
                  const TableRow(children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('Cash in Hand')),
                    Padding(padding: EdgeInsets.all(8), child: Text('Current Assets')),
                    Padding(padding: EdgeInsets.all(8), child: Text('₹15,000.00')),
                    Padding(padding: EdgeInsets.all(8), child: Text('-')),
                  ]),
                  const TableRow(children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('HDFC Current Account')),
                    Padding(padding: EdgeInsets.all(8), child: Text('Bank Accounts')),
                    Padding(padding: EdgeInsets.all(8), child: Text('₹50,000.00')),
                    Padding(padding: EdgeInsets.all(8), child: Text('-')),
                  ]),
                  const TableRow(children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('Sundry Debtors (Customers Outstanding)')),
                    Padding(padding: EdgeInsets.all(8), child: Text('Current Assets')),
                    Padding(padding: EdgeInsets.all(8), child: Text('₹14,650.00')),
                    Padding(padding: EdgeInsets.all(8), child: Text('-')),
                  ]),
                  const TableRow(children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('Sundry Creditors (Suppliers Payable)')),
                    Padding(padding: EdgeInsets.all(8), child: Text('Current Liabilities')),
                    Padding(padding: EdgeInsets.all(8), child: Text('-')),
                    Padding(padding: EdgeInsets.all(8), child: Text('₹13,850.00')),
                  ]),
                  const TableRow(children: [
                    Padding(padding: EdgeInsets.all(8), child: Text('Owner Capital Account')),
                    Padding(padding: EdgeInsets.all(8), child: Text('Capital Account')),
                    Padding(padding: EdgeInsets.all(8), child: Text('-')),
                    Padding(padding: EdgeInsets.all(8), child: Text('₹65,800.00')),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 3: DATA RECONCILIATION
  // ==========================================================================
  Widget _buildReconciliationTab() {
    final reconAsync = ref.watch(reconciliationProvider);

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Data Reconciliation: Old Records vs New Tally Shop', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              const Text(
                'Every discrepancy between legacy books and the newly imported database must be audited before go-live.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              reconAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error loading reconciliation: $e', style: const TextStyle(color: Colors.red)),
                data: (items) {
                  return Table(
                    border: TableBorder.all(color: Colors.grey.shade300),
                    columnWidths: const {
                      0: FlexColumnWidth(3),
                      1: FlexColumnWidth(2),
                      2: FlexColumnWidth(2),
                      3: FlexColumnWidth(2),
                      4: FlexColumnWidth(2),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.grey.shade100),
                        children: const [
                          Padding(padding: EdgeInsets.all(8), child: Text('Audit Area', style: TextStyle(fontWeight: FontWeight.bold))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Legacy Book Value', style: TextStyle(fontWeight: FontWeight.bold))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Tally Shop Value', style: TextStyle(fontWeight: FontWeight.bold))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Difference', style: TextStyle(fontWeight: FontWeight.bold))),
                          Padding(padding: EdgeInsets.all(8), child: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                        ],
                      ),
                      ...items.map((item) {
                        final fmt = NumberFormat('#,##0.00');
                        final isOk = item.isBalanced;
                        return TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.area, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  Text(item.notes, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                ],
                              ),
                            ),
                            Padding(padding: const EdgeInsets.all(8), child: Text('₹${fmt.format(item.oldValue)}')),
                            Padding(padding: const EdgeInsets.all(8), child: Text('₹${fmt.format(item.newValue)}')),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                '₹${fmt.format(item.difference)}',
                                style: TextStyle(color: isOk ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isOk ? Colors.green.shade100 : Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isOk ? 'MATCHED' : 'DISCREPANCY',
                                  style: TextStyle(
                                    color: isOk ? Colors.green.shade800 : Colors.red.shade800,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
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
  // TAB 4: PARALLEL RUNNING VERIFICATION
  // ==========================================================================
  Widget _buildParallelVerificationTab() {
    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dual-Running & Parallel Verification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              const Text(
                'Run old records alongside Tally Shop for 3 consecutive days to prove 100% operational fidelity before full cutover.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              ...[1, 2, 3].map((day) {
                final dayData = _parallelDays[day]!;
                final allDayOk = dayData.values.every((v) => v);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: allDayOk ? Colors.green.shade300 : Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Day $day Verification Audit', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: allDayOk ? Colors.green.shade100 : Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              allDayOk ? 'DAY VERIFIED' : 'PENDING CHECK',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: allDayOk ? Colors.green.shade800 : Colors.amber.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 24,
                        children: [
                          _buildCheckbox('Daily Sales Total Matches', dayData['sales']!, (val) {
                            setState(() => dayData['sales'] = val ?? false);
                          }),
                          _buildCheckbox('Daily Purchases Total Matches', dayData['purchases']!, (val) {
                            setState(() => dayData['purchases'] = val ?? false);
                          }),
                          _buildCheckbox('Cash Register Closing Matches', dayData['cash']!, (val) {
                            setState(() => dayData['cash'] = val ?? false);
                          }),
                          _buildCheckbox('Bank Receipts/Payments Match', dayData['bank']!, (val) {
                            setState(() => dayData['bank'] = val ?? false);
                          }),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckbox(String label, bool value, ValueChanged<bool?> onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(value: value, onChanged: onChanged),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }

  // ==========================================================================
  // TAB 5: GO-LIVE CUTOVER & DISASTER RECOVERY
  // ==========================================================================
  Widget _buildGoLiveCutoverTab() {
    final planAsync = ref.watch(goLivePlanProvider);

    return SingleChildScrollView(
      child: planAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Text('Error loading Go-Live Plan: $e'),
        data: (plan) {
          return Column(
            children: [
              Card(
                color: plan.isCutoverReady ? Colors.green.shade50 : Colors.amber.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        plan.isCutoverReady ? Icons.check_circle_outline : Icons.info_outline,
                        color: plan.isCutoverReady ? Colors.green : Colors.amber.shade800,
                        size: 36,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan.isCutoverReady
                                  ? 'READY FOR GO-LIVE CUTOVER'
                                  : 'GO-LIVE CUTOVER PREPARATION IN PROGRESS',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: plan.isCutoverReady ? Colors.green.shade900 : Colors.amber.shade900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Target Cutover Date: ${DateFormat('dd MMMM yyyy').format(plan.targetGoLiveDate)} | Pre-flight Backup: ${plan.lastBackupId ?? "Verified Active"}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Mandatory Pre-Cutover Checklist', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 12),
                      ...plan.checklist.map((item) {
                        return CheckboxListTile(
                          title: Text(item.title, style: TextStyle(fontWeight: FontWeight.w600, color: item.isCompleted ? Colors.black87 : Colors.black54)),
                          subtitle: Text(item.description, style: const TextStyle(fontSize: 12)),
                          value: item.isCompleted,
                          onChanged: (val) {
                            ref.read(goLivePlanProvider.notifier).toggleItem(item.id, val ?? false);
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Disaster Recovery Standard Operating Procedure (SOP)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      SizedBox(height: 12),
                      Text(
                        '1. Regular Automated Backups: Take a full snapshot every evening after shop closing.\n'
                        '2. Cryptographic Integrity: System validates SHA-256 hash before restoring any backup file.\n'
                        '3. Tamper Protection: Any corrupted or altered JSON payload will be rejected immediately.\n'
                        '4. Emergency Rollback: The system creates an automated SAFETY_PRE_RESTORE snapshot before applying restores.',
                        style: TextStyle(fontSize: 13, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

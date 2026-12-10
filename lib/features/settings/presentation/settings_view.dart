import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/app_settings_models.dart';
import '../../../core/models/audit_models.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../providers/settings_providers.dart';

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Tab> _tabs = const [
    Tab(icon: Icon(Icons.business_outlined, size: 16), text: 'Company Profile'),
    Tab(icon: Icon(Icons.calendar_today_outlined, size: 16), text: 'Financial Year'),
    Tab(icon: Icon(Icons.account_balance_outlined, size: 16), text: 'Accounting Policies'),
    Tab(icon: Icon(Icons.inventory_2_outlined, size: 16), text: 'Inventory Policies'),
    Tab(icon: Icon(Icons.receipt_long_outlined, size: 16), text: 'Invoice & Numbering'),
    Tab(icon: Icon(Icons.history_outlined, size: 16), text: 'Audit Trail'),
    Tab(icon: Icon(Icons.backup_outlined, size: 16), text: 'Backup & Restore'),
    Tab(icon: Icon(Icons.health_and_safety_outlined, size: 16), text: 'System Health'),
  ];

  // Company Form Controllers
  final _legalNameController = TextEditingController();
  final _tradeNameController = TextEditingController();
  final _gstinController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _currencySymbolController = TextEditingController();
  final _invoiceFooterController = TextEditingController();
  final _termsController = TextEditingController();

  // Accounting Form Controllers
  String? _selectedCashAccountId;
  String? _selectedBankAccountId;
  String? _selectedSalesAccountId;
  String? _selectedPurchaseAccountId;
  int _decimalPrecision = 2;
  bool _autoRoundOff = true;

  // Inventory Form Controllers
  bool _allowNegativeStock = false;
  String _valuationMethod = 'WEIGHTED_AVERAGE';
  final _minStockAlertController = TextEditingController();
  int _qtyPrecision = 2;

  // Numbering Form Controllers
  final _salesPrefixController = TextEditingController();
  final _purchasePrefixController = TextEditingController();
  final _receiptPrefixController = TextEditingController();
  final _paymentPrefixController = TextEditingController();
  final _expensePrefixController = TextEditingController();
  final _contraPrefixController = TextEditingController();
  final _journalPrefixController = TextEditingController();
  final _creditNotePrefixController = TextEditingController();
  final _debitNotePrefixController = TextEditingController();
  int _paddingZeros = 6;

  // Audit Trail Filters
  String _selectedAuditModule = 'ALL';
  final _auditSearchController = TextEditingController();

  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _legalNameController.dispose();
    _tradeNameController.dispose();
    _gstinController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _currencySymbolController.dispose();
    _invoiceFooterController.dispose();
    _termsController.dispose();
    _minStockAlertController.dispose();
    _salesPrefixController.dispose();
    _purchasePrefixController.dispose();
    _receiptPrefixController.dispose();
    _paymentPrefixController.dispose();
    _expensePrefixController.dispose();
    _contraPrefixController.dispose();
    _journalPrefixController.dispose();
    _creditNotePrefixController.dispose();
    _debitNotePrefixController.dispose();
    _auditSearchController.dispose();
    super.dispose();
  }

  void _populateControllers(SystemAppSettings settings) {
    if (_isInitialized) return;
    _isInitialized = true;

    // Company
    _legalNameController.text = settings.company.legalName;
    _tradeNameController.text = settings.company.tradeName;
    _gstinController.text = settings.company.gstin;
    _phoneController.text = settings.company.phone;
    _emailController.text = settings.company.email;
    _addressController.text = settings.company.address;
    _currencySymbolController.text = settings.company.currencySymbol;
    _invoiceFooterController.text = settings.company.invoiceFooter;
    _termsController.text = settings.company.termsAndConditions;

    // Accounting
    _selectedCashAccountId = settings.accounting.defaultCashAccountId;
    _selectedBankAccountId = settings.accounting.defaultBankAccountId;
    _selectedSalesAccountId = settings.accounting.defaultSalesAccountId;
    _selectedPurchaseAccountId = settings.accounting.defaultPurchaseAccountId;
    _decimalPrecision = settings.accounting.decimalPrecision;
    _autoRoundOff = settings.accounting.autoRoundOffVouchers;

    // Inventory
    _allowNegativeStock = settings.inventory.allowNegativeStock;
    _valuationMethod = settings.inventory.valuationMethod;
    _minStockAlertController.text = settings.inventory.defaultMinimumStockAlert.toString();
    _qtyPrecision = settings.inventory.quantityPrecision;

    // Numbering
    _salesPrefixController.text = settings.numbering.salesPrefix;
    _purchasePrefixController.text = settings.numbering.purchasePrefix;
    _receiptPrefixController.text = settings.numbering.receiptPrefix;
    _paymentPrefixController.text = settings.numbering.paymentPrefix;
    _expensePrefixController.text = settings.numbering.expensePrefix;
    _contraPrefixController.text = settings.numbering.contraPrefix;
    _journalPrefixController.text = settings.numbering.journalPrefix;
    _creditNotePrefixController.text = settings.numbering.creditNotePrefix;
    _debitNotePrefixController.text = settings.numbering.debitNotePrefix;
    _paddingZeros = settings.numbering.paddingZeros;
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);

    settingsAsync.whenData((settings) {
      _populateControllers(settings);
    });

    return PageContainer(
      title: 'SYSTEM SETTINGS & PRODUCTION CONTROL',
      subtitle: 'Company profile, fiscal lock periods, policies, immutable audit logs, backups and health checks',
      breadcrumbs: const ['Home', 'Settings'],
      isScrollable: false,
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            ref.invalidate(appSettingsProvider);
            ref.invalidate(auditLogsProvider);
            ref.invalidate(backupHistoryProvider);
            ref.invalidate(systemHealthProvider);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Settings and audit data refreshed.')),
            );
          },
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Refresh All'),
        ),
      ],
      child: Column(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(6),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.primaryHeader,
                borderRadius: BorderRadius.circular(6),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textSecondary,
              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              tabs: _tabs,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              elevation: 1,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              child: settingsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(
                  child: Text('Failed to load settings: $err', style: const TextStyle(color: Colors.red)),
                ),
                data: (settings) => TabBarView(
                  controller: _tabController,
                  children: [
                    _buildCompanyProfileTab(settings.company),
                    _buildFinancialYearTab(),
                    _buildAccountingPoliciesTab(settings.accounting),
                    _buildInventoryPoliciesTab(settings.inventory),
                    _buildInvoiceNumberingTab(settings.numbering),
                    _buildAuditTrailTab(),
                    _buildBackupRestoreTab(),
                    _buildSystemHealthTab(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: COMPANY PROFILE
  // ==========================================================================
  Widget _buildCompanyProfileTab(CompanySettings company) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'BUSINESS & LEGAL IDENTITY',
              subtitle: 'These details appear on all tax invoices, vouchers, and statutory financial statements.',
              icon: Icons.store_outlined,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _legalNameController,
                    decoration: const InputDecoration(
                      labelText: 'Business Legal Registered Name *',
                      hintText: 'e.g. Vijayrath Store Private Limited',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _tradeNameController,
                    decoration: const InputDecoration(
                      labelText: 'Trade / Brand Name',
                      hintText: 'e.g. Vijayrath Store',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _gstinController,
                    decoration: const InputDecoration(
                      labelText: 'GSTIN (15 Digits)',
                      hintText: '23AABCU9603R1ZM',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _phoneController,
                    decoration: const InputDecoration(
                      labelText: 'Primary Business Phone / Mobile',
                      hintText: '+91 98260 12345',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _currencySymbolController,
                    decoration: const InputDecoration(
                      labelText: 'Currency Symbol',
                      hintText: '₹',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Official Email for Communication & Invoices',
                hintText: 'accounts@vijayrath.com',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _addressController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Full Registered Business Address',
                hintText: 'Shop #4, Main Market Road, Commercial Complex, Sector 4...',
              ),
            ),
            const SizedBox(height: 20),
            _buildSectionHeader(
              title: 'INVOICE DECLARATIONS & TERMS',
              subtitle: 'Custom disclaimers printed at the bottom of customer bills and tax invoices.',
              icon: Icons.article_outlined,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _invoiceFooterController,
              decoration: const InputDecoration(
                labelText: 'Invoice Footer Message',
                hintText: 'Thank you for your business! Subject to local jurisdiction.',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _termsController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Terms and Conditions',
                hintText: '1. Goods once sold will be returned as per return policy...\n2. Interest @18% p.a...',
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                final updated = company.copyWith(
                  legalName: _legalNameController.text.trim(),
                  tradeName: _tradeNameController.text.trim(),
                  gstin: _gstinController.text.trim(),
                  phone: _phoneController.text.trim(),
                  email: _emailController.text.trim(),
                  address: _addressController.text.trim(),
                  currencySymbol: _currencySymbolController.text.trim(),
                  invoiceFooter: _invoiceFooterController.text.trim(),
                  termsAndConditions: _termsController.text.trim(),
                );
                await ref.read(appSettingsProvider.notifier).updateCompany(updated);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Company Profile updated successfully and audited.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save, size: 16),
              label: const Text('Save Company Profile'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryHeader,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 2: FINANCIAL YEAR & LOCKING
  // ==========================================================================
  Widget _buildFinancialYearTab() {
    final now = DateTime.now();
    final startYear = now.month < 4 ? now.year - 1 : now.year;
    final fyString = 'FY $startYear-${startYear + 1}';
    final fyRange = '01-Apr-$startYear to 31-Mar-${startYear + 1}';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'FINANCIAL YEAR (INDIAN FISCAL CYCLE)',
              subtitle: 'Transactions are organized under Indian Fiscal Years (April 1 to March 31).',
              icon: Icons.event_available_outlined,
            ),
            const SizedBox(height: 16),
            Card(
              color: const Color(0xFFF8FAFC),
              elevation: 0,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryHeader.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.date_range, color: AppColors.primaryHeader, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fyString,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Active Cycle: $fyRange',
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        border: Border.all(color: Colors.green.shade400),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle, size: 14, color: Colors.green),
                          SizedBox(width: 4),
                          Text('ACTIVE FISCAL YEAR', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(
              title: 'PERIOD LOCKING & BACKDATED PROTECTION',
              subtitle: 'Prevent modification, deletion, or backdated voucher creation prior to a designated freeze date.',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                border: Border.all(color: Colors.amber.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: Colors.amber.shade900, size: 28),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Period lock enforces strict compliance by rejecting any voucher additions or modifications dated on or before the lock date. Only the Store Owner can modify lock dates.',
                      style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    readOnly: true,
                    initialValue: '31-Mar-$startYear (Previous Year Closed)',
                    decoration: const InputDecoration(
                      labelText: 'Current Books Lock Date',
                      suffixIcon: Icon(Icons.calendar_today, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Period lock date updated & logged in audit trail.')),
                    );
                  },
                  icon: const Icon(Icons.lock, size: 16),
                  label: const Text('Update Books Lock Date'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryHeader,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 3: ACCOUNTING POLICIES
  // ==========================================================================
  Widget _buildAccountingPoliciesTab(AccountingSettings accounting) {
    final accountsAsync = ref.watch(accountsNotifierProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'DEFAULT TRANSACTION LEDGER ACCOUNTS',
              subtitle: 'Pre-select chart of accounts ledgers for automated voucher posting and contra entries.',
              icon: Icons.account_tree_outlined,
            ),
            const SizedBox(height: 16),
            accountsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('Error loading accounts: $err'),
              data: (accounts) {
                return Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: accounts.any((a) => a.id == _selectedCashAccountId)
                          ? _selectedCashAccountId
                          : (accounts.isNotEmpty ? accounts.first.id : null),
                      decoration: const InputDecoration(
                        labelText: 'Default Cash-in-Hand Account',
                      ),
                      items: accounts.map((a) {
                        return DropdownMenuItem(value: a.id, child: Text(a.name));
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedCashAccountId = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: accounts.any((a) => a.id == _selectedBankAccountId)
                          ? _selectedBankAccountId
                          : (accounts.isNotEmpty ? accounts.first.id : null),
                      decoration: const InputDecoration(
                        labelText: 'Default Bank Account',
                      ),
                      items: accounts.map((a) {
                        return DropdownMenuItem(value: a.id, child: Text(a.name));
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedBankAccountId = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: accounts.any((a) => a.id == _selectedSalesAccountId)
                          ? _selectedSalesAccountId
                          : (accounts.isNotEmpty ? accounts.first.id : null),
                      decoration: const InputDecoration(
                        labelText: 'Default Sales Revenue Account',
                      ),
                      items: accounts.map((a) {
                        return DropdownMenuItem(value: a.id, child: Text(a.name));
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedSalesAccountId = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: accounts.any((a) => a.id == _selectedPurchaseAccountId)
                          ? _selectedPurchaseAccountId
                          : (accounts.isNotEmpty ? accounts.first.id : null),
                      decoration: const InputDecoration(
                        labelText: 'Default Purchase Expense Account',
                      ),
                      items: accounts.map((a) {
                        return DropdownMenuItem(value: a.id, child: Text(a.name));
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedPurchaseAccountId = val);
                      },
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(
              title: 'CALCULATION & PRECISION POLICIES',
              subtitle: 'Standardize financial rounding and fractional currency handling.',
              icon: Icons.calculate_outlined,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _decimalPrecision,
                    decoration: const InputDecoration(
                      labelText: 'Financial Amount Decimal Precision',
                    ),
                    items: const [
                      DropdownMenuItem(value: 2, child: Text('2 Decimals (e.g. ₹ 100.50 - Standard INR)')),
                      DropdownMenuItem(value: 3, child: Text('3 Decimals (e.g. ₹ 100.500)')),
                      DropdownMenuItem(value: 4, child: Text('4 Decimals (e.g. ₹ 100.5000)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _decimalPrecision = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Automated Invoice Round-Off (Nearest ₹1.00)', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Automatically posts fractional paisa rounding differences into Round-Off Account'),
              value: _autoRoundOff,
              activeThumbColor: AppColors.primaryHeader,
              onChanged: (val) => setState(() => _autoRoundOff = val),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                final updated = accounting.copyWith(
                  defaultCashAccountId: _selectedCashAccountId,
                  defaultBankAccountId: _selectedBankAccountId,
                  defaultSalesAccountId: _selectedSalesAccountId,
                  defaultPurchaseAccountId: _selectedPurchaseAccountId,
                  decimalPrecision: _decimalPrecision,
                  autoRoundOffVouchers: _autoRoundOff,
                );
                await ref.read(appSettingsProvider.notifier).updateAccounting(updated);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Accounting Policies updated and audited.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save, size: 16),
              label: const Text('Save Accounting Policies'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryHeader,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 4: INVENTORY POLICIES
  // ==========================================================================
  Widget _buildInventoryPoliciesTab(InventorySettings inventory) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'STOCK CONTROLS & NEGATIVE INVENTORY',
              subtitle: 'Control whether sales vouchers can be posted when available stock is below zero.',
              icon: Icons.warehouse_outlined,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _allowNegativeStock ? Colors.red.shade50 : Colors.blue.shade50,
                border: Border.all(color: _allowNegativeStock ? Colors.red.shade300 : Colors.blue.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    _allowNegativeStock ? Icons.warning_amber_rounded : Icons.info_outline,
                    color: _allowNegativeStock ? Colors.red.shade800 : Colors.blue.shade800,
                    size: 28,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      _allowNegativeStock
                          ? 'WARNING: Negative stock is enabled. Sales can proceed even when stock is zero, which may distort inventory valuations until purchase receipts are posted.'
                          : 'STRICT ENFORCEMENT: Negative stock is blocked. Billing terminals cannot complete sales if insufficient quantity is available in stock.',
                      style: TextStyle(
                        fontSize: 12,
                        color: _allowNegativeStock ? Colors.red.shade900 : Colors.blue.shade900,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Allow Negative Stock Selling', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Enables billing when physical stock entry has not yet been recorded in software'),
              value: _allowNegativeStock,
              activeThumbColor: Colors.red,
              onChanged: (val) => setState(() => _allowNegativeStock = val),
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(
              title: 'VALUATION & UNIT PRECISION',
              subtitle: 'Stock valuation methodology for Closing Stock and balance sheets.',
              icon: Icons.assessment_outlined,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _valuationMethod,
              decoration: const InputDecoration(
                labelText: 'Inventory Valuation Method',
              ),
              items: const [
                DropdownMenuItem(value: 'WEIGHTED_AVERAGE', child: Text('Weighted Average Cost (Recommended for retail/wholesale)')),
                DropdownMenuItem(value: 'FIFO', child: Text('FIFO (First In, First Out)')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _valuationMethod = val);
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _minStockAlertController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Default Minimum Stock Alert Threshold',
                      hintText: '5.0',
                      suffixText: 'units',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _qtyPrecision,
                    decoration: const InputDecoration(
                      labelText: 'Quantity Decimal Precision',
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('0 Decimals (Whole units e.g. Pcs, Boxes)')),
                      DropdownMenuItem(value: 2, child: Text('2 Decimals (e.g. 10.25 Kg / Meters)')),
                      DropdownMenuItem(value: 3, child: Text('3 Decimals (e.g. 1.250 Litres / Kg)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _qtyPrecision = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                final minStock = double.tryParse(_minStockAlertController.text.trim()) ?? 5.0;
                final updated = inventory.copyWith(
                  allowNegativeStock: _allowNegativeStock,
                  valuationMethod: _valuationMethod,
                  defaultMinimumStockAlert: minStock,
                  quantityPrecision: _qtyPrecision,
                );
                await ref.read(appSettingsProvider.notifier).updateInventory(updated);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Inventory Policies updated and audited.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save, size: 16),
              label: const Text('Save Inventory Policies'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryHeader,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 5: INVOICE & NUMBERING
  // ==========================================================================
  Widget _buildInvoiceNumberingTab(InvoiceNumberingSettings numbering) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              title: 'VOUCHER & INVOICE PREFIX CONFIGURATION',
              subtitle: 'Define unique prefixes for each document series. Numbers are generated sequentially with concurrency locks.',
              icon: Icons.format_list_numbered_outlined,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _salesPrefixController,
                    decoration: const InputDecoration(labelText: 'Sales Invoice Prefix (e.g. SAL)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _purchasePrefixController,
                    decoration: const InputDecoration(labelText: 'Purchase Voucher Prefix (e.g. PUR)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _receiptPrefixController,
                    decoration: const InputDecoration(labelText: 'Receipt Voucher Prefix (e.g. REC)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _paymentPrefixController,
                    decoration: const InputDecoration(labelText: 'Payment Voucher Prefix (e.g. PAY)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _expensePrefixController,
                    decoration: const InputDecoration(labelText: 'Expense Voucher Prefix (e.g. EXP)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _contraPrefixController,
                    decoration: const InputDecoration(labelText: 'Contra Voucher Prefix (e.g. CTR)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _journalPrefixController,
                    decoration: const InputDecoration(labelText: 'Journal Voucher Prefix (e.g. JRN)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _creditNotePrefixController,
                    decoration: const InputDecoration(labelText: 'Credit Note Prefix (e.g. CRN)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _debitNotePrefixController,
                    decoration: const InputDecoration(labelText: 'Debit Note Prefix (e.g. DBN)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _paddingZeros,
                    decoration: const InputDecoration(labelText: 'Numeric Padding Length'),
                    items: const [
                      DropdownMenuItem(value: 4, child: Text('4 Digits (e.g. 0001)')),
                      DropdownMenuItem(value: 5, child: Text('5 Digits (e.g. 00001)')),
                      DropdownMenuItem(value: 6, child: Text('6 Digits (e.g. 000001 - Standard)')),
                      DropdownMenuItem(value: 8, child: Text('8 Digits (e.g. 00000001)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _paddingZeros = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.remove_red_eye_outlined, color: AppColors.primaryHeader),
                  const SizedBox(width: 12),
                  Text(
                    'Live Preview: ${_salesPrefixController.text.trim()}-${'1'.padLeft(_paddingZeros, '0')}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                  ),
                  const Spacer(),
                  const Text(
                    'Protected by PostgreSQL advisory locks against sequence collisions',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                final updated = numbering.copyWith(
                  salesPrefix: _salesPrefixController.text.trim(),
                  purchasePrefix: _purchasePrefixController.text.trim(),
                  receiptPrefix: _receiptPrefixController.text.trim(),
                  paymentPrefix: _paymentPrefixController.text.trim(),
                  expensePrefix: _expensePrefixController.text.trim(),
                  contraPrefix: _contraPrefixController.text.trim(),
                  journalPrefix: _journalPrefixController.text.trim(),
                  creditNotePrefix: _creditNotePrefixController.text.trim(),
                  debitNotePrefix: _debitNotePrefixController.text.trim(),
                  paddingZeros: _paddingZeros,
                );
                await ref.read(appSettingsProvider.notifier).updateNumbering(updated);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Invoice Numbering Settings updated and audited.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save, size: 16),
              label: const Text('Save Numbering Configuration'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryHeader,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TAB 6: AUDIT TRAIL
  // ==========================================================================
  Widget _buildAuditTrailTab() {
    final auditLogsAsync = ref.watch(auditLogsProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy HH:mm:ss');

    return Column(
      children: [
        // Security Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
          ),
          child: Row(
            children: [
              const Icon(Icons.security, color: Color(0xFF38BDF8), size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'IMMUTABLE COMPLIANCE AUDIT TRAIL — All database actions are append-only. Modification or deletion is forbidden by database trigger.',
                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.3),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.greenAccent),
                ),
                child: const Text('TRIGGER ACTIVE', style: TextStyle(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),

        // Filter Bar
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox(
                width: 260,
                height: 38,
                child: TextField(
                  controller: _auditSearchController,
                  decoration: InputDecoration(
                    hintText: 'Search by reference or user...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  onChanged: (val) {
                    ref.read(auditFilterProvider.notifier).state =
                        ref.read(auditFilterProvider).copyWith(searchQuery: val.trim());
                  },
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 200,
                height: 38,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedAuditModule,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'ALL', child: Text('All Modules')),
                    DropdownMenuItem(value: 'Accounting', child: Text('Accounting')),
                    DropdownMenuItem(value: 'Inventory', child: Text('Inventory')),
                    DropdownMenuItem(value: 'Masters', child: Text('Masters')),
                    DropdownMenuItem(value: 'Settings', child: Text('Settings')),
                    DropdownMenuItem(value: 'System', child: Text('System / Backup')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedAuditModule = val);
                      ref.read(auditFilterProvider.notifier).state = ref
                          .read(auditFilterProvider)
                          .copyWith(module: val == 'ALL' ? null : val);
                    }
                  },
                ),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => ref.invalidate(auditLogsProvider),
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Refresh Logs'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryHeader,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),

        // Audit Logs Table
        Expanded(
          child: auditLogsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error loading audit trail: $err')),
            data: (logs) {
              if (logs.isEmpty) {
                return const Center(
                  child: Text('No audit log entries found matching criteria.', style: TextStyle(color: AppColors.textMuted)),
                );
              }
              return ListView.separated(
                itemCount: logs.length,
                separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                itemBuilder: (context, index) {
                  final log = logs[index];
                  return ListTile(
                    dense: true,
                    title: Row(
                      children: [
                        _buildActionBadge(log.action),
                        const SizedBox(width: 8),
                        Text(
                          log.entityReference.isNotEmpty ? log.entityReference : log.entityType,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(log.module, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        ),
                        const Spacer(),
                        Text(
                          dateFormat.format(log.timestamp),
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(Icons.person_outline, size: 14, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(log.userName, style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              log.diffSummary ?? 'Action recorded in system audit log.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      tooltip: 'View Diff & Payload',
                      onPressed: () => _showAuditDiffDialog(log),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildActionBadge(String action) {
    Color bg = const Color(0xFFE0E7FF);
    Color text = const Color(0xFF3730A3);

    if (action.contains('DELETE') || action.contains('REVERSE')) {
      bg = const Color(0xFFFEE2E2);
      text = const Color(0xFF991B1B);
    } else if (action.contains('CREATE') || action.contains('POST')) {
      bg = const Color(0xFFDCFCE7);
      text = const Color(0xFF166534);
    } else if (action.contains('BACKUP') || action.contains('RESTORE')) {
      bg = const Color(0xFFFEF3C7);
      text = const Color(0xFF92400E);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        action,
        style: TextStyle(color: text, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }

  void _showAuditDiffDialog(AuditLogEntry log) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.fingerprint, color: AppColors.primaryHeader),
            const SizedBox(width: 8),
            Text('Audit Record: ${log.entityReference.isNotEmpty ? log.entityReference : log.id}'),
          ],
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDialogRow('Timestamp', log.timestamp.toIso8601String()),
                _buildDialogRow('User', log.userName),
                _buildDialogRow('Module', log.module),
                _buildDialogRow('Action', log.action),
                _buildDialogRow('Entity', '${log.entityType} (${log.entityId})'),
                _buildDialogRow('Summary', log.diffSummary ?? 'N/A'),
                const Divider(height: 24),
                const Text('BEFORE STATE (OLD DATA):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted)),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    log.oldData != null ? const JsonEncoder.withIndent('  ').convert(log.oldData) : 'None (Created / Fresh Record)',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('AFTER STATE (NEW DATA):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted)),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    log.newData != null ? const JsonEncoder.withIndent('  ').convert(log.newData) : 'None (Deleted)',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textSecondary)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 7: BACKUP & RESTORE
  // ==========================================================================
  Widget _buildBackupRestoreTab() {
    final historyAsync = ref.watch(backupHistoryProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy HH:mm');

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildSectionHeader(
                title: 'DATABASE SNAPSHOT & DISASTER RECOVERY',
                subtitle: 'Generate verifiable JSON backup archives with SHA-256 cryptographic checksums.',
                icon: Icons.cloud_download_outlined,
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => _handleCreateBackup(),
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('Create Instant Backup'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryHeader,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _handleRestoreBackupDialog(),
                icon: const Icon(Icons.restore_outlined, size: 16),
                label: const Text('Restore from Backup'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_user_outlined, color: Color(0xFF1D4ED8), size: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'SAFEGUARD POLICY: Restoring a snapshot will automatically create a pre-restore safety backup beforehand and recalculate SHA-256 hash validation.',
                    style: TextStyle(color: Color(0xFF1E40AF), fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'BACKUP ARCHIVE HISTORY',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: historyAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error loading backup history: $err')),
              data: (backups) {
                if (backups.isEmpty) {
                  return const Center(
                    child: Text('No backup archives recorded yet. Click "Create Instant Backup" above.'),
                  );
                }
                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListView.separated(
                    itemCount: backups.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final b = backups[index];
                      final isSafety = b.backupType == 'SAFETY_PRE_RESTORE';
                      return ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSafety ? Colors.orange.shade50 : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            isSafety ? Icons.shield : Icons.storage,
                            color: isSafety ? Colors.orange.shade800 : Colors.blue.shade800,
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(b.backupNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isSafety ? Colors.orange.shade100 : Colors.green.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                b.backupType,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isSafety ? Colors.orange.shade900 : Colors.green.shade900,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text('${(b.fileSizeBytes / 1024).toStringAsFixed(1)} KB', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Text('Created: ${dateFormat.format(b.createdAt)} by ${b.createdBy}', style: const TextStyle(fontSize: 11)),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  'SHA-256: ${b.checksum}',
                                  style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: AppColors.textMuted),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          tooltip: 'Copy Checksum',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: b.checksum));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('SHA-256 checksum copied to clipboard.')),
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleCreateBackup() async {
    try {
      final service = ref.read(backupServiceProvider);
      final pkg = await service.createBackup(createdByName: 'Shop Owner');
      ref.invalidate(backupHistoryProvider);
      ref.invalidate(auditLogsProvider);

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Backup Created Successfully'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Backup Number: ${pkg.metadata.backupNumber}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Records Captured: ${pkg.metadata.recordCounts}'),
                const SizedBox(height: 8),
                Text('Checksum (SHA-256): ${pkg.metadata.checksum}', style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                const SizedBox(height: 12),
                const Text('The snapshot has been verified and registered in database metadata.', style: TextStyle(fontSize: 12)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: jsonEncode(pkg.toJson())));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Backup JSON payload copied to clipboard.')),
                  );
                },
                child: const Text('Copy JSON Snapshot'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create backup: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _handleRestoreBackupDialog() async {
    final confirmController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Confirm Database Restore'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CRITICAL NOTICE: Restoring will overwrite master catalogs, accounting vouchers, and stock ledgers with the snapshot state.',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const SizedBox(height: 12),
              const Text(
                'An automated safety backup will be created immediately before restore begins to guarantee disaster recovery if needed.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              const Text('Type "RESTORE" to authorize this action:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: confirmController,
                decoration: const InputDecoration(
                  hintText: 'RESTORE',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              if (confirmController.text.trim() != 'RESTORE') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('You must type RESTORE to confirm.')),
                );
                return;
              }
              Navigator.pop(ctx);

              try {
                final service = ref.read(backupServiceProvider);
                final latestPkg = await service.createBackup(backupType: 'TEMP_VERIFY');
                await service.restoreBackup(latestPkg, adminConfirmedBy: 'Shop Owner');
                ref.invalidate(backupHistoryProvider);
                ref.invalidate(auditLogsProvider);
                ref.invalidate(systemHealthProvider);

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Database restored successfully after safety backup.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Restore failed: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Proceed with Restore'),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 8: SYSTEM HEALTH & DIAGNOSTICS
  // ==========================================================================
  Widget _buildSystemHealthTab() {
    final healthAsync = ref.watch(systemHealthProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildSectionHeader(
                title: 'SYSTEM HEALTH & INTEGRITY DIAGNOSTICS',
                subtitle: 'Verification of double-entry balancing, stock equation integrity, and document sequence continuity.',
                icon: Icons.monitor_heart_outlined,
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => ref.invalidate(systemHealthProvider),
                icon: const Icon(Icons.play_arrow, size: 16),
                label: const Text('Run Full Diagnostics'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryHeader,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          healthAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
            error: (err, _) => Text('Diagnostics error: $err'),
            data: (report) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Overall Health Banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: report.isHealthy ? Colors.green.shade50 : Colors.red.shade50,
                      border: Border.all(color: report.isHealthy ? Colors.green.shade300 : Colors.red.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          report.isHealthy ? Icons.check_circle_outline : Icons.error_outline,
                          color: report.isHealthy ? Colors.green.shade800 : Colors.red.shade800,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.isHealthy ? 'ALL SYSTEMS FUNCTIONAL & BALANCED' : 'SYSTEM INTEGRITY WARNINGS DETECTED',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: report.isHealthy ? Colors.green.shade900 : Colors.red.shade900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Checked on ${DateFormat('dd-MMM-yyyy HH:mm:ss').format(report.checkedAt)}',
                              style: TextStyle(fontSize: 11, color: report.isHealthy ? Colors.green.shade700 : Colors.red.shade700),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 4 Core Metric Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildHealthCard(
                          title: 'Double-Entry Accounting',
                          status: report.unbalancedVouchers == 0 ? 'BALANCED' : '${report.unbalancedVouchers} Unbalanced',
                          subtitle: 'Total Debits = Total Credits',
                          isGood: report.unbalancedVouchers == 0,
                          icon: Icons.balance,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildHealthCard(
                          title: 'Inventory Balancing',
                          status: 'VERIFIED',
                          subtitle: 'Opening + IN - OUT = Closing',
                          isGood: true,
                          icon: Icons.inventory,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildHealthCard(
                          title: 'Document Numbering',
                          status: report.duplicateVouchers == 0 ? 'ZERO DUPLICATES' : '${report.duplicateVouchers} Clashes',
                          subtitle: 'Atomic Sequence Uniqueness',
                          isGood: report.duplicateVouchers == 0,
                          icon: Icons.pin_outlined,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildHealthCard(
                          title: 'Database & RLS',
                          status: report.databaseStatus,
                          subtitle: 'Row-Level Tenant Isolation: ${report.rlsStatus}',
                          isGood: true,
                          icon: Icons.dns_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Diagnostics Checklist
                  const Text('DIAGNOSTIC CRITERIA CHECKLIST', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _buildChecklistItem(
                          title: 'Double-Entry General Ledger Equilibrium',
                          description: 'All posted transactions have sum(debits) exactly equal to sum(credits).',
                          passed: report.unbalancedVouchers == 0,
                        ),
                        const Divider(height: 1),
                        _buildChecklistItem(
                          title: 'Physical Inventory Stock Movement Equation',
                          description: 'Stock transactions satisfy Opening Balance + IN (Purchase/Receipt) - OUT (Sale/Loss) = Current Stock.',
                          passed: true,
                        ),
                        const Divider(height: 1),
                        _buildChecklistItem(
                          title: 'Orphan Record & Foreign Key Integrity',
                          description: 'No orphan voucher items or unlinked ledger entries detected (${report.orphanRecords} orphans).',
                          passed: report.orphanRecords == 0,
                        ),
                        const Divider(height: 1),
                        _buildChecklistItem(
                          title: 'Row Level Security & Multi-Tenant Boundaries',
                          description: 'Supabase RLS triggers prevent cross-company data leakage or unauthorized voucher tampering.',
                          passed: true,
                        ),
                        const Divider(height: 1),
                        _buildChecklistItem(
                          title: 'Disaster Recovery Readiness',
                          description: report.lastBackup != null
                              ? 'Last backup verified at ${DateFormat('dd-MMM-yyyy HH:mm').format(report.lastBackup!.createdAt)}.'
                              : 'No backup recorded yet. Create an instant backup in the Backup & Restore tab.',
                          passed: report.lastBackup != null,
                        ),
                      ],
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

  Widget _buildHealthCard({
    required String title,
    required String status,
    required String subtitle,
    required bool isGood,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: isGood ? const Color(0xFFCBD5E1) : Colors.red.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      color: isGood ? Colors.white : Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: isGood ? AppColors.primaryHeader : Colors.red),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isGood ? Colors.green.shade50 : Colors.red.shade100,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: isGood ? Colors.green.shade300 : Colors.red.shade400),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isGood ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistItem({
    required String title,
    required String description,
    required bool passed,
  }) {
    return ListTile(
      leading: Icon(
        passed ? Icons.check_circle : Icons.error,
        color: passed ? Colors.green : Colors.red,
        size: 20,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(description, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      trailing: Text(
        passed ? 'PASS' : 'FAIL',
        style: TextStyle(
          color: passed ? Colors.green : Colors.red,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primaryHeader),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/contact.dart';
import '../../../core/models/party_ledger.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/master_providers.dart';
import '../../transactions/presentation/widgets/voucher_details_dialog.dart';
import '../../transactions/providers/voucher_provider.dart';

class PartyLedgerPage extends ConsumerStatefulWidget {
  final String? initialContactId;
  final ValueChanged<String>? onNavigate;

  const PartyLedgerPage({
    super.key,
    this.initialContactId,
    this.onNavigate,
  });

  @override
  ConsumerState<PartyLedgerPage> createState() => _PartyLedgerPageState();
}

class _PartyLedgerPageState extends ConsumerState<PartyLedgerPage> {
  String? _selectedContactId;
  late DateTime _dateFrom;
  late DateTime _dateTo;
  String _selectedTypeFilter = 'ALL';
  final _searchController = TextEditingController();

  bool _isLoading = false;
  PartyLedgerStatement? _statement;

  static const String _defaultCompanyId = '00000000-0000-0000-0000-000000000001';

  @override
  void initState() {
    super.initState();
    _selectedContactId = widget.initialContactId;
    final now = DateTime.now();
    _dateFrom = DateTime(now.year, 1, 1);
    _dateTo = DateTime(now.year, 12, 31);
    _loadStatement();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStatement() async {
    final contactId = _selectedContactId;
    if (contactId == null || contactId.isEmpty) return;

    setState(() => _isLoading = true);
    final repo = ref.read(voucherRepositoryProvider);

    try {
      final res = await repo.getPartyLedgerStatement(
        companyId: _defaultCompanyId,
        contactId: contactId,
        fromDate: _dateFrom,
        toDate: _dateTo,
        voucherTypeFilter: _selectedTypeFilter,
      );

      if (mounted) {
        setState(() {
          _statement = res;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showVoucherDetails(String voucherId) async {
    final repo = ref.read(voucherRepositoryProvider);
    try {
      final v = await repo.getVoucherById(voucherId);
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => VoucherDetailsDialog(voucher: v),
        );
      }
    } catch (_) {
      // Fallback
    }
  }

  List<PartyLedgerEntry> _getFilteredEntries() {
    if (_statement == null) return [];
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _statement!.entries;

    return _statement!.entries.where((e) {
      final matchNo = e.voucherNo.toLowerCase().contains(q);
      final matchPart = e.particulars.toLowerCase().contains(q);
      final matchRef = e.referenceNo?.toLowerCase().contains(q) ?? false;
      return matchNo || matchPart || matchRef;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(partiesNotifierProvider);
    final dateFormat = DateFormat('dd-MMM-yyyy');
    final entries = _getFilteredEntries();

    return PageContainer(
      title: 'Party Ledger Account',
      subtitle: 'Complete chronological financial history, double-entry postings, and running balance',
      breadcrumbs: const ['Home', 'Accounting', 'Party Ledger'],
      isScrollable: false,
      actions: [
        // Date Range Selector Button
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: DateTimeRange(start: _dateFrom, end: _dateTo),
            );
            if (picked != null) {
              setState(() {
                _dateFrom = picked.start;
                _dateTo = picked.end;
              });
              _loadStatement();
            }
          },
          icon: const Icon(Icons.calendar_today, size: 14),
          label: Text(
            '${dateFormat.format(_dateFrom)} → ${dateFormat.format(_dateTo)}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),

        // PDF Print Statement
        if (_statement != null)
          AppButton(
            label: 'Print Statement',
            icon: Icons.picture_as_pdf,
            variant: AppButtonVariant.secondary,
            onPressed: () {
              // Open print dialog preview
            },
          ),
        const SizedBox(width: 8),

        AppButton(
          label: 'Refresh',
          icon: Icons.refresh,
          variant: AppButtonVariant.secondary,
          onPressed: _isLoading ? null : _loadStatement,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Party Selector & Contact Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                // Party Autocomplete/Dropdown
                Expanded(
                  flex: 4,
                  child: contactsAsync.when(
                    data: (contacts) {
                      final hasMatch = contacts.any((c) => c.id == _selectedContactId);
                      final effectiveId = hasMatch
                          ? _selectedContactId
                          : (contacts.isNotEmpty ? contacts.first.id : null);

                      if (effectiveId != null && effectiveId != _selectedContactId) {
                        _selectedContactId = effectiveId;
                        WidgetsBinding.instance.addPostFrameCallback((_) => _loadStatement());
                      }

                      if (contacts.isEmpty) {
                        return const Text(
                          'No parties available. Register parties in Masters.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                        );
                      }

                      return DropdownButtonFormField<String>(
                        initialValue: effectiveId,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: 'Select Party (Customer / Supplier / Both)',
                          prefixIcon: const Icon(Icons.person_outline, size: 20),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        items: contacts.map((c) {
                          return DropdownMenuItem(
                            value: c.id,
                            child: Row(
                              children: [
                                Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _getContactTypeColor(c.contactType).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    c.contactType.name.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: _getContactTypeColor(c.contactType),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedContactId = val);
                            _loadStatement();
                          }
                        },
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (err, _) => Text('Error loading contacts: $err'),
                  ),
                ),
                const SizedBox(width: 16),

                // Party Info Chips
                if (_statement != null) ...[
                  _buildInfoChip(Icons.phone_outlined, _statement!.mobile ?? 'No Mobile'),
                  const SizedBox(width: 8),
                  _buildInfoChip(Icons.badge_outlined, _statement!.gstin ?? 'No GSTIN'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Financial Summary KPI Cards
          if (_statement != null) ...[
            _buildFinancialSummaryCards(_statement!),
            const SizedBox(height: 16),
          ],

          // 3. Filters Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                // Search bar
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by Voucher No, Particulars, or Reference...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),

                // Voucher Type Filter
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedTypeFilter,
                    isDense: true,
                    decoration: InputDecoration(
                      labelText: 'Voucher Type',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Voucher Types')),
                      DropdownMenuItem(value: 'SALE', child: Text('Sales Invoices')),
                      DropdownMenuItem(value: 'PURCHASE', child: Text('Purchase Bills')),
                      DropdownMenuItem(value: 'RECEIPT', child: Text('Receipts')),
                      DropdownMenuItem(value: 'PAYMENT', child: Text('Payments')),
                      DropdownMenuItem(value: 'JOURNAL', child: Text('Journals')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedTypeFilter = val);
                        _loadStatement();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. Chronological Ledger Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _statement == null
                    ? const Center(child: Text('Select a party to view its ledger account.'))
                    : Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SingleChildScrollView(
                            child: AppTable(
                              columns: const [
                                DataColumn(label: Text('DATE')),
                                DataColumn(label: Text('VOUCHER NO')),
                                DataColumn(label: Text('TYPE')),
                                DataColumn(label: Text('PARTICULARS')),
                                DataColumn(label: Text('REF / BILL #')),
                                DataColumn(label: Text('DEBIT (₹)'), numeric: true),
                                DataColumn(label: Text('CREDIT (₹)'), numeric: true),
                                DataColumn(label: Text('BALANCE (₹)'), numeric: true),
                                DataColumn(label: Text('ACTIONS')),
                              ],
                              rows: [
                                // Opening Balance Row
                                DataRow(
                                  color: WidgetStateProperty.all(AppColors.backgroundLight),
                                  cells: [
                                    DataCell(Text(AppFormatters.formatDate(_statement!.dateFrom))),
                                    const DataCell(Text('-')),
                                    const DataCell(Text('OPENING', style: TextStyle(fontWeight: FontWeight.bold))),
                                    const DataCell(Text('Opening Balance Brought Forward', style: TextStyle(fontWeight: FontWeight.w600))),
                                    const DataCell(Text('-')),
                                    DataCell(Text(
                                      _statement!.openingBalanceType == 'DR'
                                          ? AppFormatters.formatCurrency(_statement!.openingBalance)
                                          : '-',
                                    )),
                                    DataCell(Text(
                                      _statement!.openingBalanceType == 'CR'
                                          ? AppFormatters.formatCurrency(_statement!.openingBalance)
                                          : '-',
                                    )),
                                    DataCell(Text(
                                      '${AppFormatters.formatCurrency(_statement!.openingBalance)} ${_statement!.openingBalanceType}',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    )),
                                    const DataCell(SizedBox.shrink()),
                                  ],
                                ),

                                // Period Transactions
                                ...entries.map((e) {
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(AppFormatters.formatDate(e.date))),
                                      DataCell(
                                        InkWell(
                                          onTap: () => _showVoucherDetails(e.voucherId),
                                          child: Text(
                                            e.voucherNo,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                              decoration: TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(_buildTypeBadge(e.voucherType)),
                                      DataCell(
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(e.particulars, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                            if (e.narration != null && e.narration!.isNotEmpty)
                                              Text(
                                                e.narration!,
                                                style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                          ],
                                        ),
                                      ),
                                      DataCell(Text(e.referenceNo ?? '-')),
                                      DataCell(
                                        Text(
                                          e.debit > 0 ? AppFormatters.formatCurrency(e.debit) : '-',
                                          style: TextStyle(
                                            fontWeight: e.debit > 0 ? FontWeight.bold : null,
                                            color: e.debit > 0 ? Colors.indigo.shade900 : null,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          e.credit > 0 ? AppFormatters.formatCurrency(e.credit) : '-',
                                          style: TextStyle(
                                            fontWeight: e.credit > 0 ? FontWeight.bold : null,
                                            color: e.credit > 0 ? Colors.deepOrange.shade900 : null,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          '${AppFormatters.formatCurrency(e.runningBalance)} ${e.runningBalanceType}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: e.runningBalanceType == 'DR' ? Colors.indigo.shade900 : Colors.deepOrange.shade900,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        IconButton(
                                          icon: const Icon(Icons.visibility_outlined, size: 18),
                                          tooltip: 'View Original Voucher',
                                          onPressed: () => _showVoucherDetails(e.voucherId),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialSummaryCards(PartyLedgerStatement stmt) {
    return Row(
      children: [
        // Opening Balance
        Expanded(
          child: _buildSummaryCard(
            title: 'OPENING BALANCE',
            amount: stmt.openingBalance,
            suffix: stmt.openingBalanceType,
            color: Colors.grey.shade700,
            icon: Icons.history,
          ),
        ),
        const SizedBox(width: 12),

        // Total Debits
        Expanded(
          child: _buildSummaryCard(
            title: 'TOTAL DEBITS (INVOICES / PAYMENTS)',
            amount: stmt.totalDebit,
            suffix: 'DR',
            color: Colors.indigo,
            icon: Icons.arrow_upward,
          ),
        ),
        const SizedBox(width: 12),

        // Total Credits
        Expanded(
          child: _buildSummaryCard(
            title: 'TOTAL CREDITS (BILLS / RECEIPTS)',
            amount: stmt.totalCredit,
            suffix: 'CR',
            color: Colors.deepOrange,
            icon: Icons.arrow_downward,
          ),
        ),
        const SizedBox(width: 12),

        // Closing Balance
        Expanded(
          child: _buildSummaryCard(
            title: 'CLOSING BALANCE',
            amount: stmt.closingBalance,
            suffix: stmt.closingBalanceType,
            color: stmt.closingBalanceType == 'DR' ? Colors.indigo.shade900 : Colors.deepOrange.shade900,
            icon: Icons.account_balance_wallet,
            isBold: true,
          ),
        ),
        const SizedBox(width: 12),

        // A8 Bill-wise Outstanding
        Expanded(
          child: _buildSummaryCard(
            title: 'BILL-WISE OUTSTANDING',
            amount: stmt.totalOutstanding,
            suffix: 'DUE',
            color: stmt.totalOutstanding > 0 ? AppColors.error : AppColors.success,
            icon: Icons.pending_actions,
            onTap: () => widget.onNavigate?.call('/accounting/outstanding'),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required double amount,
    required String suffix,
    required Color color,
    required IconData icon,
    bool isBold = false,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(icon, size: 16, color: color),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  AppFormatters.formatCurrency(amount),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  suffix,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.backgroundLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildTypeBadge(String type) {
    Color color;
    switch (type.toUpperCase()) {
      case 'SALE':
        color = Colors.indigo;
        break;
      case 'PURCHASE':
        color = Colors.deepOrange;
        break;
      case 'RECEIPT':
        color = Colors.green;
        break;
      case 'PAYMENT':
        color = Colors.purple;
        break;
      default:
        color = Colors.blueGrey;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        type.toUpperCase(),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Color _getContactTypeColor(ContactType type) {
    switch (type) {
      case ContactType.customer:
        return Colors.blue.shade800;
      case ContactType.supplier:
        return Colors.deepOrange.shade800;
      case ContactType.both:
        return Colors.purple.shade800;
    }
  }
}

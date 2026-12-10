import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/account.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class AccountsPage extends ConsumerStatefulWidget {
  const AccountsPage({super.key});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  String _searchQuery = '';
  String? _selectedGroupFilter;

  void _showAccountDialog([Account? account]) {
    final isEditing = account != null;
    final nameController = TextEditingController(text: account?.name ?? '');
    final codeController = TextEditingController(text: account?.code ?? '');
    final openingBalController = TextEditingController(text: account != null ? account.openingBalance.toString() : '0');
    String? selectedGroupId = account?.accountGroupId;
    String selectedType = account?.accountType ?? 'GENERAL';
    String selectedBalType = account?.openingBalanceType ?? 'DR';
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final groups = ref.watch(accountGroupsNotifierProvider).valueOrNull ?? [];
            if (selectedGroupId == null && groups.isNotEmpty) {
              selectedGroupId = groups.first.id;
            }

            return StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: Text(isEditing ? 'Edit Ledger Account' : 'Add New Ledger Account',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  content: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(8),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: AppColors.debitLight,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.debit)),
                              ),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: AppTextField(
                                    label: 'Account Name *',
                                    hint: 'e.g. HDFC Bank, Rent Expense',
                                    controller: nameController,
                                    validator: Validators.required,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'Code / Shortcut',
                                    hint: 'e.g. HDFC, RENT',
                                    controller: codeController,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AppDropdown<String>(
                              label: 'Under Account Group *',
                              value: selectedGroupId,
                              items: groups.map((g) => DropdownMenuItem(value: g.id, child: Text('${g.name} (${g.nature.name.toUpperCase()})'))).toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedGroupId = val);
                              },
                            ),
                            const SizedBox(height: 12),
                            AppDropdown<String>(
                              label: 'Account Type',
                              value: selectedType,
                              items: const [
                                DropdownMenuItem(value: 'GENERAL', child: Text('General Ledger Account')),
                                DropdownMenuItem(value: 'BANK', child: Text('Bank Account')),
                                DropdownMenuItem(value: 'CASH', child: Text('Cash Account')),
                                DropdownMenuItem(value: 'CUSTOMER', child: Text('Customer (Sundry Debtor)')),
                                DropdownMenuItem(value: 'SUPPLIER', child: Text('Supplier (Sundry Creditor)')),
                                DropdownMenuItem(value: 'TAX', child: Text('Duties & Taxes')),
                              ],
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedType = val);
                              },
                            ),
                            const SizedBox(height: 14),
                            const Divider(),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: AppTextField(
                                    label: 'Opening Balance (₹)',
                                    hint: '0.00',
                                    controller: openingBalController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    validator: Validators.positiveAmount,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppDropdown<String>(
                                    label: 'Dr / Cr',
                                    value: selectedBalType,
                                    items: const [
                                      DropdownMenuItem(value: 'DR', child: Text('Debit (Dr)')),
                                      DropdownMenuItem(value: 'CR', child: Text('Credit (Cr)')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) setDialogState(() => selectedBalType = val);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    SecondaryButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    PrimaryButton(
                      label: isEditing ? 'Update Account' : 'Save Account',
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        if (selectedGroupId == null) {
                          setDialogState(() => errorMessage = 'Account group is required.');
                          return;
                        }
                        setDialogState(() => errorMessage = null);

                        try {
                          final accountToSave = Account(
                            id: account?.id ?? '',
                            companyId: account?.companyId ?? '00000000-0000-0000-0000-000000000001',
                            accountGroupId: selectedGroupId!,
                            name: nameController.text.trim(),
                            code: codeController.text.trim().isEmpty ? null : codeController.text.trim(),
                            accountType: selectedType,
                            openingBalance: double.tryParse(openingBalController.text.trim()) ?? 0.0,
                            openingBalanceType: selectedBalType,
                            isActive: account?.isActive ?? true,
                            createdAt: account?.createdAt ?? DateTime.now(),
                            updatedAt: DateTime.now(),
                          );
                          await ref.read(accountsNotifierProvider.notifier).save(accountToSave);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } catch (e) {
                          setDialogState(() => errorMessage = e.toString().replaceAll('Exception:', '').trim());
                        }
                      },
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsNotifierProvider);
    final groups = ref.watch(accountGroupsNotifierProvider).valueOrNull ?? [];

    return PageContainer(
      title: 'CHART OF ACCOUNTS',
      subtitle: 'Double-entry general ledger accounts, opening balances, and financial classifications',
      breadcrumbs: const ['Home', 'Masters', 'Accounts'],
      actions: [
        AppSearchField(
          hint: 'Search accounts or codes...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 170,
          child: DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: _selectedGroupFilter,
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              isDense: true,
            ),
            hint: const Text('All Groups', style: TextStyle(fontSize: 12)),
            items: [
              const DropdownMenuItem(value: null, child: Text('All Groups')),
              ...groups.map((g) => DropdownMenuItem(value: g.id, child: Text(g.name))),
            ],
            onChanged: (val) => setState(() => _selectedGroupFilter = val),
          ),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Account',
          icon: Icons.add,
          onPressed: () => _showAccountDialog(),
        ),
      ],
      child: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading accounts: $err')),
        data: (accounts) {
          final filtered = accounts.where((a) {
            if (_selectedGroupFilter != null && a.accountGroupId != _selectedGroupFilter) {
              return false;
            }
            if (_searchQuery.isNotEmpty) {
              final matchesName = a.name.toLowerCase().contains(_searchQuery);
              final matchesCode = a.code?.toLowerCase().contains(_searchQuery) ?? false;
              if (!matchesName && !matchesCode) return false;
            }
            return true;
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Account Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Code', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Account Group', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Opening Balance', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((a) {
                final groupMatch = groups.where((g) => g.id == a.accountGroupId);
                final groupName = groupMatch.isNotEmpty ? groupMatch.first.name : '—';

                return DataRow(
                  cells: [
                    DataCell(Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(a.code ?? '—', style: const TextStyle(fontFamily: 'monospace', color: AppColors.textSecondary))),
                    DataCell(Text(groupName)),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(a.accountType ?? 'GENERAL', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(CurrencyUtils.formatCurrency(a.openingBalance), style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: a.openingBalanceType == 'DR' ? AppColors.debitLight : AppColors.creditLight,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              a.openingBalanceType,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: a.openingBalanceType == 'DR' ? AppColors.debit : AppColors.credit,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: a.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          a.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: a.isActive ? AppColors.credit : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            tooltip: 'Edit Account',
                            onPressed: () => _showAccountDialog(a),
                          ),
                          IconButton(
                            icon: Icon(
                              a.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: a.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: a.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(accountsNotifierProvider.notifier).toggleStatus(a.id),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          );
        },
      ),
    );
  }
}

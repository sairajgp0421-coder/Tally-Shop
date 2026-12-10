import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/account_group.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class AccountGroupsPage extends ConsumerStatefulWidget {
  const AccountGroupsPage({super.key});

  @override
  ConsumerState<AccountGroupsPage> createState() => _AccountGroupsPageState();
}

class _AccountGroupsPageState extends ConsumerState<AccountGroupsPage> {
  String _searchQuery = '';

  void _showGroupDialog([AccountGroup? group]) {
    final isEditing = group != null;
    final nameController = TextEditingController(text: group?.name ?? '');
    final seqController = TextEditingController(text: group != null ? group.sequenceOrder.toString() : '10');
    String? selectedParentId = group?.parentId;
    AccountNature selectedNature = group?.nature ?? AccountNature.asset;
    bool affectsGrossProfit = group?.affectsGrossProfit ?? false;
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final allGroups = ref.watch(accountGroupsNotifierProvider).valueOrNull ?? [];
            final eligibleParents = allGroups.where((g) => g.id != group?.id).toList();

            return StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: Text(isEditing ? 'Edit Account Group' : 'Add Account Group',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  content: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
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
                            AppTextField(
                              label: 'Group Name *',
                              hint: 'e.g. Current Assets, Operating Expenses',
                              controller: nameController,
                              validator: Validators.required,
                            ),
                            const SizedBox(height: 12),
                            AppDropdown<String?>(
                              label: 'Under Parent Group (Optional)',
                              value: selectedParentId,
                              items: [
                                const DropdownMenuItem(value: null, child: Text('Primary Group (No Parent)')),
                                ...eligibleParents.map((g) => DropdownMenuItem(value: g.id, child: Text(g.name))),
                              ],
                              onChanged: (val) {
                                setDialogState(() {
                                  selectedParentId = val;
                                  if (val != null) {
                                    final parent = allGroups.firstWhere((g) => g.id == val);
                                    selectedNature = parent.nature;
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            AppDropdown<AccountNature>(
                              label: 'Accounting Nature *',
                              value: selectedNature,
                              items: const [
                                DropdownMenuItem(value: AccountNature.asset, child: Text('Asset (Debit Normal)')),
                                DropdownMenuItem(value: AccountNature.liability, child: Text('Liability (Credit Normal)')),
                                DropdownMenuItem(value: AccountNature.equity, child: Text('Equity / Capital')),
                                DropdownMenuItem(value: AccountNature.income, child: Text('Income (Credit Normal)')),
                                DropdownMenuItem(value: AccountNature.expense, child: Text('Expense (Debit Normal)')),
                              ],
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedNature = val);
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Checkbox(
                                  value: affectsGrossProfit,
                                  activeColor: AppColors.primaryHeader,
                                  onChanged: (val) => setDialogState(() => affectsGrossProfit = val ?? false),
                                ),
                                const SizedBox(width: 4),
                                const Text('Affects Gross Profit (Trading Account)', style: TextStyle(fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            AppTextField(
                              label: 'Sequence / Sorting Order',
                              hint: 'e.g. 10',
                              controller: seqController,
                              keyboardType: TextInputType.number,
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
                      label: isEditing ? 'Update Group' : 'Save Group',
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        setDialogState(() => errorMessage = null);

                        try {
                          final groupToSave = AccountGroup(
                            id: group?.id ?? '',
                            companyId: group?.companyId ?? '00000000-0000-0000-0000-000000000001',
                            parentId: selectedParentId,
                            name: nameController.text.trim(),
                            nature: selectedNature,
                            affectsGrossProfit: affectsGrossProfit,
                            sequenceOrder: int.tryParse(seqController.text.trim()) ?? 0,
                            isActive: group?.isActive ?? true,
                            createdAt: group?.createdAt ?? DateTime.now(),
                            updatedAt: DateTime.now(),
                          );
                          await ref.read(accountGroupsNotifierProvider.notifier).save(groupToSave);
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
    final groupsAsync = ref.watch(accountGroupsNotifierProvider);

    return PageContainer(
      title: 'ACCOUNT GROUPS',
      subtitle: 'Hierarchical chart of account classifications (Assets, Liabilities, Equity, Income, Expenses)',
      breadcrumbs: const ['Home', 'Masters', 'Account Groups'],
      actions: [
        AppSearchField(
          hint: 'Search groups...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Account Group',
          icon: Icons.add,
          onPressed: () => _showGroupDialog(),
        ),
      ],
      child: groupsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading account groups: $err')),
        data: (groups) {
          final filtered = groups.where((g) {
            if (_searchQuery.isEmpty) return true;
            return g.name.toLowerCase().contains(_searchQuery) ||
                g.nature.name.toLowerCase().contains(_searchQuery);
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Group Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Parent Group', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Nature', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Affects Gross Profit', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Seq', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((g) {
                final parentMatch = groups.where((p) => p.id == g.parentId);
                final parentName = parentMatch.isNotEmpty ? parentMatch.first.name : 'Primary (None)';

                return DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (g.parentId != null) ...[
                            const SizedBox(width: 14),
                            const Icon(Icons.subdirectory_arrow_right, size: 14, color: AppColors.textMuted),
                            const SizedBox(width: 6),
                          ],
                          Text(g.name, style: TextStyle(fontWeight: g.parentId == null ? FontWeight.bold : FontWeight.w500)),
                        ],
                      ),
                    ),
                    DataCell(Text(parentName, style: const TextStyle(color: AppColors.textSecondary))),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getNatureColor(g.nature).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: _getNatureColor(g.nature).withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          g.nature.name.toUpperCase(),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _getNatureColor(g.nature)),
                        ),
                      ),
                    ),
                    DataCell(Text(g.affectsGrossProfit ? 'Yes (Trading)' : 'No (P&L / BS)')),
                    DataCell(Text(g.sequenceOrder.toString())),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: g.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          g.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: g.isActive ? AppColors.credit : AppColors.textMuted,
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
                            tooltip: 'Edit Group',
                            onPressed: () => _showGroupDialog(g),
                          ),
                          IconButton(
                            icon: Icon(
                              g.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: g.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: g.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(accountGroupsNotifierProvider.notifier).toggleStatus(g.id),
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

  Color _getNatureColor(AccountNature nature) {
    switch (nature) {
      case AccountNature.asset:
        return Colors.blue.shade700;
      case AccountNature.liability:
        return Colors.purple.shade700;
      case AccountNature.equity:
        return Colors.teal.shade700;
      case AccountNature.income:
        return AppColors.credit;
      case AccountNature.expense:
        return AppColors.debit;
    }
  }
}

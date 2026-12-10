import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/contact.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  String _searchQuery = '';

  void _showCustomerDialog([Contact? customer]) {
    final isEditing = customer != null;
    final nameController = TextEditingController(text: customer?.name ?? '');
    final mobileController = TextEditingController(text: customer?.mobile ?? '');
    final emailController = TextEditingController(text: customer?.email ?? '');
    final addressController = TextEditingController(text: customer?.address ?? '');
    final gstinController = TextEditingController(text: customer?.gstin ?? '');
    final creditLimitController = TextEditingController(text: customer != null ? customer.creditLimit.toString() : '0');
    final openingBalanceController = TextEditingController(text: customer != null ? customer.openingBalance.toString() : '0');
    String openingType = customer?.openingBalanceType ?? 'DR';
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? 'Edit Customer' : 'Add New Customer',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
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
                          label: 'Customer / Business Name *',
                          hint: 'e.g. Ramesh Traders, Aniket Sharma',
                          controller: nameController,
                          validator: Validators.required,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'Mobile Number',
                                hint: '10-digit mobile',
                                controller: mobileController,
                                keyboardType: TextInputType.phone,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'Email Address',
                                hint: 'customer@domain.com',
                                controller: emailController,
                                keyboardType: TextInputType.emailAddress,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'GSTIN (Optional)',
                                hint: '15-digit GST number',
                                controller: gstinController,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'Credit Limit (₹)',
                                hint: '0.00',
                                controller: creditLimitController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: Validators.positiveAmount,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          label: 'Billing / Delivery Address',
                          hint: 'Street, City, Pin code',
                          controller: addressController,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              flex: 2,
                              child: AppTextField(
                                label: 'Opening Balance (₹)',
                                hint: '0.00',
                                controller: openingBalanceController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: Validators.positiveAmount,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppDropdown<String>(
                                label: 'Balance Type',
                                value: openingType,
                                items: const [
                                  DropdownMenuItem(value: 'DR', child: Text('Debit (Receivable)')),
                                  DropdownMenuItem(value: 'CR', child: Text('Credit (Advance)')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setDialogState(() => openingType = val);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.link, size: 16, color: AppColors.accent),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Automatic Account Linkage: Saving this customer automatically provisions or links a corresponding ledger account under Sundry Debtors.',
                                  style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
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
                  label: isEditing ? 'Update Customer' : 'Save Customer',
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    setDialogState(() => errorMessage = null);

                    try {
                      final customerToSave = Contact(
                        id: customer?.id ?? '',
                        companyId: customer?.companyId ?? '00000000-0000-0000-0000-000000000001',
                        name: nameController.text.trim(),
                        contactType: ContactType.customer,
                        mobile: mobileController.text.trim().isEmpty ? null : mobileController.text.trim(),
                        email: emailController.text.trim().isEmpty ? null : emailController.text.trim(),
                        address: addressController.text.trim().isEmpty ? null : addressController.text.trim(),
                        gstin: gstinController.text.trim().isEmpty ? null : gstinController.text.trim(),
                        creditLimit: double.tryParse(creditLimitController.text.trim()) ?? 0.0,
                        openingBalance: double.tryParse(openingBalanceController.text.trim()) ?? 0.0,
                        openingBalanceType: openingType,
                        ledgerAccountId: customer?.ledgerAccountId,
                        isActive: customer?.isActive ?? true,
                        createdAt: customer?.createdAt ?? DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await ref.read(customersNotifierProvider.notifier).save(customerToSave);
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
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersNotifierProvider);
    final accounts = ref.watch(accountsNotifierProvider).valueOrNull ?? [];

    return PageContainer(
      title: 'CUSTOMERS DIRECTORY',
      subtitle: 'Sundry Debtors directory, credit terms, and automated double-entry ledger linkage',
      breadcrumbs: const ['Home', 'Masters', 'Customers'],
      actions: [
        AppSearchField(
          hint: 'Search customers...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Customer',
          icon: Icons.add,
          onPressed: () => _showCustomerDialog(),
        ),
      ],
      child: customersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading customers: $err')),
        data: (customers) {
          final filtered = customers.where((c) {
            if (_searchQuery.isEmpty) return true;
            return c.name.toLowerCase().contains(_searchQuery) ||
                (c.mobile?.contains(_searchQuery) ?? false) ||
                (c.gstin?.toLowerCase().contains(_searchQuery) ?? false);
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Customer Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Mobile', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('GSTIN', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Credit Limit', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Opening Balance', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Linked Account', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((c) {
                final linkedAccountMatch = accounts.where((a) => a.id == c.ledgerAccountId);
                final linkedAccountName = linkedAccountMatch.isNotEmpty ? linkedAccountMatch.first.name : 'Linked';

                return DataRow(
                  cells: [
                    DataCell(Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(c.mobile ?? '—')),
                    DataCell(Text(c.gstin ?? 'Unregistered', style: TextStyle(fontSize: 12, color: c.gstin != null ? AppColors.textPrimary : AppColors.textMuted))),
                    DataCell(Text(CurrencyUtils.formatCurrency(c.creditLimit))),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(CurrencyUtils.formatCurrency(c.openingBalance), style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: c.openingBalanceType == 'DR' ? AppColors.debitLight : AppColors.creditLight,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              c.openingBalanceType,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: c.openingBalanceType == 'DR' ? AppColors.debit : AppColors.credit,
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
                          color: AppColors.primaryHeader.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.primaryHeader.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.account_balance_wallet, size: 12, color: AppColors.primaryHeader),
                            const SizedBox(width: 4),
                            Text(linkedAccountName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          c.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: c.isActive ? AppColors.credit : AppColors.textMuted,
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
                            tooltip: 'Edit Customer',
                            onPressed: () => _showCustomerDialog(c),
                          ),
                          IconButton(
                            icon: Icon(
                              c.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: c.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: c.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(customersNotifierProvider.notifier).toggleStatus(c.id),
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

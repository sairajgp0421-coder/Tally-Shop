import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/contact.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../../settings/providers/business_context_provider.dart';
import '../providers/master_providers.dart';

class PartiesPage extends ConsumerStatefulWidget {
  const PartiesPage({super.key});

  @override
  ConsumerState<PartiesPage> createState() => _PartiesPageState();
}

class _PartiesPageState extends ConsumerState<PartiesPage> {
  String _searchQuery = '';
  ContactType? _selectedRoleFilter; // null = all
  bool _includeInactive = true;

  void _showPartyDetailsDialog(Contact party) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              party.isBoth
                  ? Icons.all_inclusive
                  : party.isCustomer
                      ? Icons.person_outline
                      : Icons.local_shipping_outlined,
              color: AppColors.primaryHeader,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                party.name,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: party.isActive ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: party.isActive ? Colors.green.shade300 : Colors.red.shade300),
              ),
              child: Text(
                party.isActive ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: party.isActive ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _detailTile('Party Role', party.displayType, Icons.badge_outlined),
                _detailTile('Phone / Mobile', party.mobile ?? '—', Icons.phone_outlined),
                _detailTile('Email Address', party.email ?? '—', Icons.email_outlined),
                _detailTile('Complete Address', party.formattedAddress, Icons.location_on_outlined),
                _detailTile('GSTIN', party.gstin ?? '—', Icons.receipt_long_outlined),
                _detailTile('PAN', party.pan ?? party.derivedPan ?? '—', Icons.credit_card_outlined),
                _detailTile('Credit Limit', CurrencyUtils.formatCurrency(party.creditLimit), Icons.speed_outlined),
                _detailTile(
                  'Opening Balance',
                  '${CurrencyUtils.formatCurrency(party.openingBalance)} ${party.openingBalanceType}',
                  Icons.account_balance_outlined,
                ),
                const Divider(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.link, color: AppColors.primaryHeader, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Linked Ledger (One Party = One Ledger)',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                            ),
                            Text(
                              party.ledgerAccountId != null ? 'Account ID: ${party.ledgerAccountId}' : 'Auto-linking on save',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Eligible Transactions (Accounting Behavior)',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: party.eligibleTransactionBadges.map((badge) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                          ),
                        )).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showPartyDialog(party);
            },
            child: const Text('Edit Party'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryHeader, foregroundColor: Colors.white),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailTile(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          SizedBox(
            width: 140,
            child: Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
            ),
          ),
        ],
      ),
    );
  }

  void _showPartyDialog([Contact? party]) {
    final isEditing = party != null;
    final activeCompany = ref.read(activeCompanyProvider).valueOrNull;
    final effectiveCompanyId = activeCompany?.id ?? '00000000-0000-0000-0000-000000000001';

    ContactType dialogType = party?.contactType ?? ContactType.customer;
    final nameController = TextEditingController(text: party?.name ?? '');
    final mobileController = TextEditingController(text: party?.mobile ?? '');
    final emailController = TextEditingController(text: party?.email ?? '');
    final addressController = TextEditingController(text: party?.address ?? '');
    final cityController = TextEditingController(text: party?.city ?? '');
    final stateController = TextEditingController(text: party?.state ?? '');
    final pincodeController = TextEditingController(text: party?.pincode ?? '');
    final gstinController = TextEditingController(text: party?.gstin ?? '');
    final panController = TextEditingController(text: party?.pan ?? '');
    final creditLimitController = TextEditingController(text: party != null ? party.creditLimit.toString() : '0');
    final openingBalanceController = TextEditingController(text: party != null ? party.openingBalance.toString() : '0');
    String openingType = party?.openingBalanceType ?? 'DR';
    final formKey = GlobalKey<FormState>();

    String? duplicateWarning;
    String? errorMessage;
    bool isCheckingDuplicate = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void runDuplicateCheck() async {
              final name = nameController.text.trim();
              final mobile = mobileController.text.trim();
              final gstin = gstinController.text.trim();
              if (name.length < 3 && mobile.length < 5 && gstin.length < 5) {
                setDialogState(() => duplicateWarning = null);
                return;
              }

              setDialogState(() => isCheckingDuplicate = true);
              try {
                final dupes = await ref.read(partiesNotifierProvider.notifier).checkDuplicates(
                      companyId: effectiveCompanyId,
                      name: name,
                      mobile: mobile.isNotEmpty ? mobile : null,
                      gstin: gstin.isNotEmpty ? gstin : null,
                      excludeId: party?.id,
                    );
                if (dupes.isNotEmpty) {
                  final first = dupes.first;
                  setDialogState(() {
                    duplicateWarning = 'Potential Duplicate Found: "${first.name}" '
                        '(${first.displayType}, Phone: ${first.mobile ?? "N/A"}). '
                        'Please verify to prevent duplicate accounting ledgers.';
                    isCheckingDuplicate = false;
                  });
                } else {
                  setDialogState(() {
                    duplicateWarning = null;
                    isCheckingDuplicate = false;
                  });
                }
              } catch (_) {
                setDialogState(() => isCheckingDuplicate = false);
              }
            }

            return AlertDialog(
              title: Row(
                children: [
                  Icon(isEditing ? Icons.edit_note : Icons.person_add_alt_1, color: AppColors.primaryHeader),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Party Master' : 'Add New Party Master',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (isCheckingDuplicate)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: AppColors.debitLight,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, size: 16, color: AppColors.debit),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(errorMessage!, style: const TextStyle(color: AppColors.debit, fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (duplicateWarning != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, size: 18, color: Colors.amber.shade800),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    duplicateWarning!,
                                    style: TextStyle(color: Colors.amber.shade900, fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Party Classification Selector
                        const Text(
                          'Party Role / Classification',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 6),
                        SegmentedButton<ContactType>(
                          segments: const [
                            ButtonSegment(
                              value: ContactType.customer,
                              label: Text('Customer'),
                              icon: Icon(Icons.person_outline, size: 16),
                            ),
                            ButtonSegment(
                              value: ContactType.supplier,
                              label: Text('Supplier'),
                              icon: Icon(Icons.local_shipping_outlined, size: 16),
                            ),
                            ButtonSegment(
                              value: ContactType.both,
                              label: Text('Both (Dual)'),
                              icon: Icon(Icons.all_inclusive, size: 16),
                            ),
                          ],
                          selected: {dialogType},
                          onSelectionChanged: (newSelection) {
                            setDialogState(() {
                              dialogType = newSelection.first;
                              if (dialogType == ContactType.customer) {
                                openingType = 'DR';
                              } else if (dialogType == ContactType.supplier) {
                                openingType = 'CR';
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 16),

                        // Basic Information
                        AppTextField(
                          controller: nameController,
                          label: 'Party Name *',
                          hint: 'e.g. Acme Enterprises',
                          validator: (val) => Validators.required(val, 'Party Name is required'),
                          onChanged: (_) => runDuplicateCheck(),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: mobileController,
                                label: 'Mobile / Phone',
                                hint: '10-digit mobile number',
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(15),
                                ],
                                onChanged: (_) => runDuplicateCheck(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                controller: emailController,
                                label: 'Email Address',
                                hint: 'party@example.com',
                                keyboardType: TextInputType.emailAddress,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Address Fields
                        AppTextField(
                          controller: addressController,
                          label: 'Street / Building Address',
                          hint: 'e.g. Shop 42, Commercial Complex',
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: cityController,
                                label: 'City',
                                hint: 'e.g. Mumbai',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                controller: stateController,
                                label: 'State',
                                hint: 'e.g. Maharashtra',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                controller: pincodeController,
                                label: 'Pincode',
                                hint: 'e.g. 400001',
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Tax Details
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: gstinController,
                                label: 'GSTIN',
                                hint: '15-character GSTIN',
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(15),
                                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                                ],
                                onChanged: (val) {
                                  if (val.length == 15 && panController.text.trim().isEmpty) {
                                    panController.text = val.substring(2, 12).toUpperCase();
                                  }
                                  runDuplicateCheck();
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                controller: panController,
                                label: 'PAN',
                                hint: '10-character PAN',
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(10),
                                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Accounting Terms
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: creditLimitController,
                                label: 'Credit Limit (₹)',
                                hint: '0',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: (val) => val == null || val.trim().isEmpty ? null : Validators.positiveAmount(val),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                controller: openingBalanceController,
                                label: 'Opening Balance (₹)',
                                hint: '0',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: (val) => val == null || val.trim().isEmpty ? null : Validators.positiveAmount(val),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 90,
                              child: DropdownButtonFormField<String>(
                                initialValue: openingType,
                                decoration: const InputDecoration(
                                  labelText: 'Dr / Cr',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'DR', child: Text('DR')),
                                  DropdownMenuItem(value: 'CR', child: Text('CR')),
                                ],
                                onChanged: (val) => setDialogState(() => openingType = val ?? 'DR'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Explanatory badge
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline, size: 16, color: Color(0xFF64748B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  dialogType == ContactType.supplier
                                      ? 'One Party = One Ledger: Provisions a single authoritative ledger under Sundry Creditors (Current Liabilities).'
                                      : 'One Party = One Ledger: Provisions a single authoritative ledger under Sundry Debtors (Current Assets).',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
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
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    setDialogState(() => errorMessage = null);

                    final partyToSave = Contact(
                      id: party?.id ?? '',
                      companyId: party?.companyId ?? effectiveCompanyId,
                      name: nameController.text.trim(),
                      contactType: dialogType,
                      mobile: mobileController.text.trim().isEmpty ? null : mobileController.text.trim(),
                      email: emailController.text.trim().isEmpty ? null : emailController.text.trim(),
                      address: addressController.text.trim().isEmpty ? null : addressController.text.trim(),
                      city: cityController.text.trim().isEmpty ? null : cityController.text.trim(),
                      state: stateController.text.trim().isEmpty ? null : stateController.text.trim(),
                      pincode: pincodeController.text.trim().isEmpty ? null : pincodeController.text.trim(),
                      gstin: gstinController.text.trim().isEmpty ? null : gstinController.text.trim().toUpperCase(),
                      pan: panController.text.trim().isEmpty ? null : panController.text.trim().toUpperCase(),
                      creditLimit: double.tryParse(creditLimitController.text.trim()) ?? 0.0,
                      openingBalance: double.tryParse(openingBalanceController.text.trim()) ?? 0.0,
                      openingBalanceType: openingType,
                      ledgerAccountId: party?.ledgerAccountId,
                      isActive: party?.isActive ?? true,
                      createdAt: party?.createdAt ?? DateTime.now(),
                      updatedAt: DateTime.now(),
                    );

                    try {
                      await ref.read(partiesNotifierProvider.notifier).save(partyToSave);
                      if (context.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isEditing
                                ? 'Party "${partyToSave.name}" updated successfully'
                                : 'Party "${partyToSave.name}" created with linked ledger'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    } catch (e) {
                      final cleanMsg = e.toString().replaceAll('Exception: ', '').replaceAll('ValidationException: ', '');
                      setDialogState(() => errorMessage = cleanMsg);
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryHeader, foregroundColor: Colors.white),
                  child: Text(isEditing ? 'Save Changes' : 'Create Party'),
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
    final partiesAsync = ref.watch(partiesNotifierProvider);

    return PageContainer(
      title: 'Party Master',
      subtitle: 'One Business → One Party → One Ledger Master Directory',
      isScrollable: false,
      actions: [
        AppButton(
          label: 'Add Party',
          icon: Icons.add,
          onPressed: () => _showPartyDialog(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppSearchField(
                  width: double.infinity,
                  hint: 'Search parties by Name, Phone, GSTIN, or City...',
                  onChanged: (val) {
                    setState(() => _searchQuery = val);
                    ref.read(partiesNotifierProvider.notifier).filter(
                          type: _selectedRoleFilter,
                          includeInactive: _includeInactive,
                          searchQuery: val,
                        );
                  },
                ),
              ),
              const SizedBox(width: 12),
              FilterChip(
                label: const Text('Show Inactive'),
                selected: _includeInactive,
                onSelected: (val) {
                  setState(() => _includeInactive = val);
                  ref.read(partiesNotifierProvider.notifier).filter(
                        type: _selectedRoleFilter,
                        includeInactive: val,
                        searchQuery: _searchQuery,
                      );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Role Filter Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterTab('All Parties', null, Icons.people_outline),
                const SizedBox(width: 8),
                _buildFilterTab('Customers (Debtors)', ContactType.customer, Icons.person_outline),
                const SizedBox(width: 8),
                _buildFilterTab('Suppliers (Creditors)', ContactType.supplier, Icons.local_shipping_outlined),
                const SizedBox(width: 8),
                _buildFilterTab('Both (Dual-Role)', ContactType.both, Icons.all_inclusive),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Parties Table View
          Expanded(
            child: partiesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error loading parties: $err')),
              data: (parties) {
                final filtered = parties.where((p) {
                  if (!_includeInactive && !p.isActive) return false;
                  if (_selectedRoleFilter != null) {
                    if (_selectedRoleFilter == ContactType.customer && !p.isCustomer) return false;
                    if (_selectedRoleFilter == ContactType.supplier && !p.isSupplier) return false;
                    if (_selectedRoleFilter == ContactType.both && !p.isBoth) return false;
                  }
                  if (_searchQuery.trim().isNotEmpty) {
                    final q = _searchQuery.toLowerCase();
                    final matchName = p.name.toLowerCase().contains(q);
                    final matchPhone = p.mobile?.toLowerCase().contains(q) ?? false;
                    final matchGstin = p.gstin?.toLowerCase().contains(q) ?? false;
                    final matchCity = p.city?.toLowerCase().contains(q) ?? false;
                    return matchName || matchPhone || matchGstin || matchCity;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No parties found matching criteria.', style: TextStyle(color: Colors.grey)),
                    ),
                  );
                }

                return AppTable(
                  columns: const [
                    DataColumn(label: Text('PARTY NAME & ROLE', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('PHONE / EMAIL', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('CITY / STATE', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('GSTIN / PAN', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('OPENING BAL', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('STATUS', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('ACTIONS', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: filtered.map((p) {
                    return DataRow(
                      cells: [
                        DataCell(
                          InkWell(
                            onTap: () => _showPartyDetailsDialog(p),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  p.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: p.isBoth
                                            ? Colors.purple.shade50
                                            : p.isCustomer
                                                ? Colors.blue.shade50
                                                : Colors.teal.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: p.isBoth
                                              ? Colors.purple.shade200
                                              : p.isCustomer
                                                  ? Colors.blue.shade200
                                                  : Colors.teal.shade200,
                                        ),
                                      ),
                                      child: Text(
                                        p.displayType,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: p.isBoth
                                              ? Colors.purple.shade800
                                              : p.isCustomer
                                                  ? Colors.blue.shade800
                                                  : Colors.teal.shade800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Tooltip(
                                      message: 'Allowed: ${p.eligibleTransactionBadges.join(", ")}',
                                      child: Icon(Icons.info_outline, size: 12, color: Colors.grey.shade500),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(p.mobile ?? '—', style: const TextStyle(fontSize: 12)),
                              if (p.email != null)
                                Text(p.email!, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            [p.city, p.state].where((s) => s != null && s.isNotEmpty).join(', ').isEmpty
                                ? '—'
                                : [p.city, p.state].where((s) => s != null && s.isNotEmpty).join(', '),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(p.gstin ?? '—', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              if (p.pan != null || p.derivedPan != null)
                                Text('PAN: ${p.pan ?? p.derivedPan}',
                                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            '${CurrencyUtils.formatCurrency(p.openingBalance)} ${p.openingBalanceType}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.openingBalanceType == 'DR' ? AppColors.debit : AppColors.credit,
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: p.isActive ? AppColors.creditLight : AppColors.debitLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p.isActive ? 'ACTIVE' : 'INACTIVE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: p.isActive ? AppColors.credit : AppColors.debit,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.visibility_outlined, size: 16),
                                tooltip: 'View Party Details',
                                onPressed: () => _showPartyDetailsDialog(p),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                tooltip: 'Edit Party',
                                onPressed: () => _showPartyDialog(p),
                              ),
                              IconButton(
                                icon: Icon(
                                  p.isActive ? Icons.block_outlined : Icons.check_circle_outline,
                                  size: 16,
                                  color: p.isActive ? Colors.red.shade400 : Colors.green.shade600,
                                ),
                                tooltip: p.isActive ? 'Deactivate Party' : 'Activate Party',
                                onPressed: () async {
                                  await ref.read(partiesNotifierProvider.notifier).toggleStatus(p.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String label, ContactType? type, IconData icon) {
    final isSelected = _selectedRoleFilter == type;
    return ChoiceChip(
      avatar: Icon(icon, size: 16, color: isSelected ? Colors.white : AppColors.primaryHeader),
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.primaryHeader,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF1E293B),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (val) {
        if (val) {
          setState(() => _selectedRoleFilter = type);
          ref.read(partiesNotifierProvider.notifier).filter(
                type: type,
                includeInactive: _includeInactive,
                searchQuery: _searchQuery,
              );
        }
      },
    );
  }
}

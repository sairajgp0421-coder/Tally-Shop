import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/tax_rate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class TaxRatesPage extends ConsumerStatefulWidget {
  const TaxRatesPage({super.key});

  @override
  ConsumerState<TaxRatesPage> createState() => _TaxRatesPageState();
}

class _TaxRatesPageState extends ConsumerState<TaxRatesPage> {
  String _searchQuery = '';

  void _showTaxRateDialog([TaxRate? taxRate]) {
    final isEditing = taxRate != null;
    final nameController = TextEditingController(text: taxRate?.name ?? '');
    final rateController = TextEditingController(text: taxRate != null ? taxRate.rate.toStringAsFixed(2) : '18.00');
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final parsedRate = double.tryParse(rateController.text.trim()) ?? 0.0;
            final calculatedCgst = parsedRate / 2;
            final calculatedSgst = parsedRate / 2;
            final calculatedIgst = parsedRate;

            return AlertDialog(
              title: Text(isEditing ? 'Edit Tax Rate' : 'Add Tax Rate',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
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
                        label: 'Tax Slab Name',
                        hint: 'e.g. GST 18%, GST 5% (Confectionery)',
                        controller: nameController,
                        validator: Validators.required,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Total GST Rate (%)',
                        hint: 'e.g. 5, 12, 18, 28',
                        controller: rateController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setDialogState(() {}),
                        validator: Validators.positiveAmount,
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Calculated GST Component Split:',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Intra-State CGST: ${calculatedCgst.toStringAsFixed(2)}%',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                Text('Intra-State SGST: ${calculatedSgst.toStringAsFixed(2)}%',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('Inter-State IGST: ${calculatedIgst.toStringAsFixed(2)}%',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.accent)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
                PrimaryButton(
                  label: isEditing ? 'Update Tax Rate' : 'Save Tax Rate',
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    setDialogState(() => errorMessage = null);

                    try {
                      final rate = double.parse(rateController.text.trim());
                      final taxToSave = TaxRate(
                        id: taxRate?.id ?? '',
                        companyId: taxRate?.companyId ?? '00000000-0000-0000-0000-000000000001',
                        name: nameController.text.trim(),
                        rate: rate,
                        cgstRate: rate / 2,
                        sgstRate: rate / 2,
                        igstRate: rate,
                        isActive: taxRate?.isActive ?? true,
                        createdAt: taxRate?.createdAt ?? DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await ref.read(taxRatesNotifierProvider.notifier).save(taxToSave);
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
    final taxRatesAsync = ref.watch(taxRatesNotifierProvider);

    return PageContainer(
      title: 'GST TAX RATES',
      subtitle: 'Configurable tax slabs for sales invoicing and input tax credit calculation',
      breadcrumbs: const ['Home', 'Masters', 'Tax Rates'],
      actions: [
        AppSearchField(
          hint: 'Search tax slabs...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Tax Rate',
          icon: Icons.add,
          onPressed: () => _showTaxRateDialog(),
        ),
      ],
      child: taxRatesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading tax rates: $err')),
        data: (taxRates) {
          final filtered = taxRates.where((t) {
            if (_searchQuery.isEmpty) return true;
            return t.name.toLowerCase().contains(_searchQuery) ||
                t.rate.toString().contains(_searchQuery);
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Tax Slab Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Total GST Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('CGST Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('SGST Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('IGST Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((t) {
                return DataRow(
                  cells: [
                    DataCell(Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Text('${t.rate.toStringAsFixed(2)}%', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    DataCell(Text('${t.cgstRate.toStringAsFixed(2)}%')),
                    DataCell(Text('${t.sgstRate.toStringAsFixed(2)}%')),
                    DataCell(Text('${t.igstRate.toStringAsFixed(2)}%')),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: t.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          t.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: t.isActive ? AppColors.credit : AppColors.textMuted,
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
                            tooltip: 'Edit Tax Rate',
                            onPressed: () => _showTaxRateDialog(t),
                          ),
                          IconButton(
                            icon: Icon(
                              t.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: t.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: t.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(taxRatesNotifierProvider.notifier).toggleStatus(t.id),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/product.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class UnitsPage extends ConsumerStatefulWidget {
  const UnitsPage({super.key});

  @override
  ConsumerState<UnitsPage> createState() => _UnitsPageState();
}

class _UnitsPageState extends ConsumerState<UnitsPage> {
  String _searchQuery = '';

  void _showUnitDialog([Unit? unit]) {
    final isEditing = unit != null;
    final nameController = TextEditingController(text: unit?.name ?? '');
    final codeController = TextEditingController(text: unit?.uqcCode ?? '');
    final precisionController = TextEditingController(text: unit != null ? unit.decimalPrecision.toString() : '0');
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? 'Edit Unit of Measurement' : 'Add Unit of Measurement',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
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
                        label: 'Unit Name',
                        hint: 'e.g. Kilogram, Pieces, Box, Litre',
                        controller: nameController,
                        validator: Validators.required,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Short Code (GST UQC)',
                        hint: 'e.g. KGS, PCS, BOX, PAC',
                        controller: codeController,
                        validator: Validators.required,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Decimal Precision (0 to 4)',
                        hint: '0 for pieces, 3 for kilograms/litres',
                        controller: precisionController,
                        keyboardType: TextInputType.number,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Precision required';
                          final p = int.tryParse(val.trim());
                          if (p == null || p < 0 || p > 4) return 'Enter a number between 0 and 4';
                          return null;
                        },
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
                  label: isEditing ? 'Update Unit' : 'Save Unit',
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    setDialogState(() => errorMessage = null);

                    try {
                      final unitToSave = Unit(
                        id: unit?.id ?? '',
                        companyId: unit?.companyId ?? '00000000-0000-0000-0000-000000000001',
                        name: nameController.text.trim(),
                        uqcCode: codeController.text.trim().toUpperCase(),
                        decimalPrecision: int.parse(precisionController.text.trim()),
                        isActive: unit?.isActive ?? true,
                        createdAt: unit?.createdAt ?? DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await ref.read(unitsNotifierProvider.notifier).save(unitToSave);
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
    final unitsAsync = ref.watch(unitsNotifierProvider);

    return PageContainer(
      title: 'UNITS OF MEASUREMENT',
      subtitle: 'GST-compliant Unique Quantity Codes (UQC) and fractional stock precisions',
      breadcrumbs: const ['Home', 'Masters', 'Units'],
      actions: [
        AppSearchField(
          hint: 'Search units...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Unit',
          icon: Icons.add,
          onPressed: () => _showUnitDialog(),
        ),
      ],
      child: unitsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading units: $err')),
        data: (units) {
          final filtered = units.where((u) {
            if (_searchQuery.isEmpty) return true;
            return u.name.toLowerCase().contains(_searchQuery) ||
                u.uqcCode.toLowerCase().contains(_searchQuery);
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Unit Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Short Code (UQC)', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Decimal Precision', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((u) {
                return DataRow(
                  cells: [
                    DataCell(Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Text(u.uqcCode, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold)),
                      ),
                    ),
                    DataCell(Text('${u.decimalPrecision} decimals (${u.decimalPrecision == 0 ? "integer e.g. 1" : "e.g. 1.${"0" * u.decimalPrecision}"})')),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: u.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          u.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: u.isActive ? AppColors.credit : AppColors.textMuted,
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
                            tooltip: 'Edit Unit',
                            onPressed: () => _showUnitDialog(u),
                          ),
                          IconButton(
                            icon: Icon(
                              u.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: u.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: u.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(unitsNotifierProvider.notifier).toggleStatus(u.id),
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

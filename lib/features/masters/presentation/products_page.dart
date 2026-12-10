import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/product.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_table.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../providers/master_providers.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  String _searchQuery = '';
  String? _selectedCategoryFilter;

  void _showProductDialog([Product? product]) {
    final isEditing = product != null;
    final nameController = TextEditingController(text: product?.name ?? '');
    final skuController = TextEditingController(text: product?.sku ?? '');
    final purchasePriceController = TextEditingController(text: product != null ? product.purchasePrice.toString() : '0');
    final sellingPriceController = TextEditingController(text: product != null ? product.sellingPrice.toString() : '0');
    final openingQtyController = TextEditingController(text: product != null ? product.openingQuantity.toString() : '0');
    final minStockController = TextEditingController(text: product != null ? product.minimumStock.toString() : '0');

    String? selectedCategoryId = product?.categoryId;
    String? selectedUnitId = product?.unitId;
    String? selectedTaxRateId = product?.taxRateId;
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final categories = ref.watch(categoriesNotifierProvider).valueOrNull ?? [];
            final units = ref.watch(unitsNotifierProvider).valueOrNull ?? [];
            final taxRates = ref.watch(taxRatesNotifierProvider).valueOrNull ?? [];

            // Default selection if not already chosen
            if (selectedUnitId == null && units.isNotEmpty) {
              selectedUnitId = units.first.id;
            }

            return StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: Text(isEditing ? 'Edit Product Item' : 'Add New Product Item',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  content: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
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
                                    label: 'Product Name *',
                                    hint: 'e.g. Ratlami Sev, Milk Bread',
                                    controller: nameController,
                                    validator: Validators.required,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'SKU / Item Code',
                                    hint: 'e.g. SEV-01',
                                    controller: skuController,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: AppDropdown<String?>(
                                    label: 'Category',
                                    value: selectedCategoryId,
                                    items: [
                                      const DropdownMenuItem(value: null, child: Text('No Category')),
                                      ...categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                                    ],
                                    onChanged: (val) => setDialogState(() => selectedCategoryId = val),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppDropdown<String>(
                                    label: 'Unit of Measure *',
                                    value: selectedUnitId,
                                    items: units.map((u) => DropdownMenuItem(value: u.id, child: Text('${u.name} (${u.uqcCode})'))).toList(),
                                    onChanged: (val) => setDialogState(() => selectedUnitId = val),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: AppDropdown<String?>(
                                    label: 'Tax Slab (GST)',
                                    value: selectedTaxRateId,
                                    items: [
                                      const DropdownMenuItem(value: null, child: Text('Exempt / Nil')),
                                      ...taxRates.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                                    ],
                                    onChanged: (val) => setDialogState(() => selectedTaxRateId = val),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'Min Stock Alert',
                                    hint: 'e.g. 10',
                                    controller: minStockController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    validator: Validators.positiveAmount,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(),
                            const SizedBox(height: 8),
                            const Text('Pricing & Opening Stock',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    label: 'Purchase Price (₹)',
                                    hint: '0.00',
                                    controller: purchasePriceController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    validator: Validators.positiveAmount,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'Selling Price (₹)',
                                    hint: '0.00',
                                    controller: sellingPriceController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    validator: Validators.positiveAmount,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    label: 'Opening Qty',
                                    hint: '0',
                                    controller: openingQtyController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    validator: Validators.positiveAmount,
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
                      label: isEditing ? 'Update Product' : 'Save Product',
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        if (selectedUnitId == null) {
                          setDialogState(() => errorMessage = 'Please select a unit of measurement.');
                          return;
                        }
                        setDialogState(() => errorMessage = null);

                        try {
                          final productToSave = Product(
                            id: product?.id ?? '',
                            companyId: product?.companyId ?? '00000000-0000-0000-0000-000000000001',
                            name: nameController.text.trim(),
                            sku: skuController.text.trim().isEmpty ? null : skuController.text.trim(),
                            categoryId: selectedCategoryId,
                            unitId: selectedUnitId!,
                            taxRateId: selectedTaxRateId,
                            purchasePrice: double.tryParse(purchasePriceController.text.trim()) ?? 0.0,
                            sellingPrice: double.tryParse(sellingPriceController.text.trim()) ?? 0.0,
                            openingQuantity: double.tryParse(openingQtyController.text.trim()) ?? 0.0,
                            minimumStock: double.tryParse(minStockController.text.trim()) ?? 0.0,
                            isActive: product?.isActive ?? true,
                            createdAt: product?.createdAt ?? DateTime.now(),
                            updatedAt: DateTime.now(),
                          );
                          await ref.read(productsNotifierProvider.notifier).save(productToSave);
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
    final productsAsync = ref.watch(productsNotifierProvider);
    final categories = ref.watch(categoriesNotifierProvider).valueOrNull ?? [];
    final units = ref.watch(unitsNotifierProvider).valueOrNull ?? [];
    final taxRates = ref.watch(taxRatesNotifierProvider).valueOrNull ?? [];

    return PageContainer(
      title: 'PRODUCTS & ITEMS',
      subtitle: 'Shop inventory catalog, sale & purchase rates, and tax slab configuration',
      breadcrumbs: const ['Home', 'Masters', 'Products'],
      actions: [
        AppSearchField(
          hint: 'Search by name or SKU...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 160,
          child: DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: _selectedCategoryFilter,
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              isDense: true,
            ),
            hint: const Text('All Categories', style: TextStyle(fontSize: 12)),
            items: [
              const DropdownMenuItem(value: null, child: Text('All Categories')),
              ...categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
            ],
            onChanged: (val) => setState(() => _selectedCategoryFilter = val),
          ),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Product',
          icon: Icons.add,
          onPressed: () => _showProductDialog(),
        ),
      ],
      child: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading products: $err')),
        data: (products) {
          final filtered = products.where((p) {
            if (_selectedCategoryFilter != null && p.categoryId != _selectedCategoryFilter) {
              return false;
            }
            if (_searchQuery.isNotEmpty) {
              final matchesName = p.name.toLowerCase().contains(_searchQuery);
              final matchesSku = p.sku?.toLowerCase().contains(_searchQuery) ?? false;
              if (!matchesName && !matchesSku) return false;
            }
            return true;
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Product Item', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('SKU Code', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Purchase Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Sale Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('GST Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((p) {
                final catMatch = categories.where((c) => c.id == p.categoryId);
                final categoryName = catMatch.isNotEmpty ? catMatch.first.name : '—';
                final unitMatch = units.where((u) => u.id == p.unitId);
                final unitName = unitMatch.isNotEmpty ? unitMatch.first.uqcCode : '—';
                final taxMatch = taxRates.where((t) => t.id == p.taxRateId);
                final taxRateName = taxMatch.isNotEmpty ? taxMatch.first.name : 'Nil';

                return DataRow(
                  cells: [
                    DataCell(Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(p.sku ?? '—', style: const TextStyle(fontFamily: 'monospace', color: AppColors.textSecondary))),
                    DataCell(Text(categoryName)),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.backgroundLight, borderRadius: BorderRadius.circular(3)),
                        child: Text(unitName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
                      ),
                    ),
                    DataCell(Text(CurrencyUtils.formatCurrency(p.purchasePrice))),
                    DataCell(Text(CurrencyUtils.formatCurrency(p.sellingPrice), style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(taxRateName)),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: p.isActive ? AppColors.creditLight : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          p.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.isActive ? AppColors.credit : AppColors.textMuted,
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
                            tooltip: 'Edit Product',
                            onPressed: () => _showProductDialog(p),
                          ),
                          IconButton(
                            icon: Icon(
                              p.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: p.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: p.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(productsNotifierProvider.notifier).toggleStatus(p.id),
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

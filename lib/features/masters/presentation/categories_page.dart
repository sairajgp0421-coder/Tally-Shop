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

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  String _searchQuery = '';

  void _showCategoryDialog([ProductCategory? category]) {
    final isEditing = category != null;
    final nameController = TextEditingController(text: category?.name ?? '');
    final descController = TextEditingController(text: category?.description ?? '');
    final formKey = GlobalKey<FormState>();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? 'Edit Category' : 'Add Category',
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
                        label: 'Category Name',
                        hint: 'e.g. Namkeen, Bakery, Sweets',
                        controller: nameController,
                        validator: Validators.required,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Description',
                        hint: 'Optional notes or description',
                        controller: descController,
                        maxLines: 2,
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
                  label: isEditing ? 'Update Category' : 'Save Category',
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    setDialogState(() => errorMessage = null);

                    try {
                      final catToSave = ProductCategory(
                        id: category?.id ?? '',
                        companyId: category?.companyId ?? '00000000-0000-0000-0000-000000000001',
                        name: nameController.text.trim(),
                        description: descController.text.trim().isEmpty ? null : descController.text.trim(),
                        isActive: category?.isActive ?? true,
                        createdAt: category?.createdAt ?? DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await ref.read(categoriesNotifierProvider.notifier).save(catToSave);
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
    final categoriesAsync = ref.watch(categoriesNotifierProvider);

    return PageContainer(
      title: 'PRODUCT CATEGORIES',
      subtitle: 'Manage hierarchical item groupings for inventory and sales reporting',
      breadcrumbs: const ['Home', 'Masters', 'Categories'],
      actions: [
        AppSearchField(
          hint: 'Search categories...',
          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        ),
        const SizedBox(width: 8),
        PrimaryButton(
          label: 'Add Category',
          icon: Icons.add,
          onPressed: () => _showCategoryDialog(),
        ),
      ],
      child: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading categories: $err')),
        data: (categories) {
          final filtered = categories.where((c) {
            if (_searchQuery.isEmpty) return true;
            return c.name.toLowerCase().contains(_searchQuery) ||
                (c.description?.toLowerCase().contains(_searchQuery) ?? false);
          }).toList();

          return Card(
            child: AppTable(
              columns: const [
                DataColumn(label: Text('Category Name', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Description', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: filtered.map((c) {
                return DataRow(
                  cells: [
                    DataCell(Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(c.description ?? '—', style: const TextStyle(color: AppColors.textSecondary))),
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
                            tooltip: 'Edit Category',
                            onPressed: () => _showCategoryDialog(c),
                          ),
                          IconButton(
                            icon: Icon(
                              c.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 16,
                              color: c.isActive ? AppColors.debit : AppColors.credit,
                            ),
                            tooltip: c.isActive ? 'Deactivate' : 'Activate',
                            onPressed: () => ref.read(categoriesNotifierProvider.notifier).toggleStatus(c.id),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_adjustment_request.dart';
import '../../../core/utils/app_formatters.dart';
import '../../masters/providers/masters_provider.dart';
import '../providers/inventory_provider.dart';

class StockAdjustmentDialog extends ConsumerStatefulWidget {
  final Product? preselectedProduct;

  const StockAdjustmentDialog({super.key, this.preselectedProduct});

  static Future<void> show(BuildContext context, {Product? product}) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StockAdjustmentDialog(preselectedProduct: product),
    );
  }

  @override
  ConsumerState<StockAdjustmentDialog> createState() => _StockAdjustmentDialogState();
}

class _StockAdjustmentDialogState extends ConsumerState<StockAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();
  Product? _selectedProduct;
  double _currentSystemStock = 0.0;
  bool _isLoadingStock = false;

  final _physicalQtyController = TextEditingController();
  final _narrationController = TextEditingController();
  DateTime _adjustmentDate = DateTime.now();

  String _selectedReason = 'Physical Count Variance';
  final List<String> _reasons = [
    'Physical Count Variance',
    'Damaged / Spoiled Goods',
    'Theft or Loss',
    'Promotional Sampling',
    'Initial Setup Calibration',
    'Supplier Shortage',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.preselectedProduct != null) {
      _selectedProduct = widget.preselectedProduct;
      _loadProductStock(widget.preselectedProduct!.id);
    }
  }

  Future<void> _loadProductStock(String productId) async {
    setState(() => _isLoadingStock = true);
    final repo = ref.read(inventoryRepositoryProvider);
    final stock = await repo.getProductCurrentStock(productId);
    if (mounted) {
      setState(() {
        _currentSystemStock = stock;
        _isLoadingStock = false;
      });
    }
  }

  double get _physicalQuantity => double.tryParse(_physicalQtyController.text) ?? _currentSystemStock;
  double get _difference => _physicalQuantity - _currentSystemStock;

  Future<void> _submitAdjustment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProduct == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a product.'), backgroundColor: AppColors.error),
      );
      return;
    }

    if (_difference == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Physical quantity matches system quantity. No adjustment needed.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final request = StockAdjustmentRequest(
      companyId: '00000000-0000-0000-0000-000000000001',
      financialYearId: '00000000-0000-0000-0000-000000000010',
      productId: _selectedProduct!.id,
      systemQuantity: _currentSystemStock,
      physicalQuantity: _physicalQuantity,
      reason: _selectedReason,
      narration: _narrationController.text.trim().isNotEmpty ? _narrationController.text.trim() : null,
      date: _adjustmentDate,
    );

    final voucher = await ref.read(stockAdjustmentNotifierProvider.notifier).postAdjustment(request);

    if (voucher != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock Adjustment ${voucher.voucherNo} posted successfully!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop();
    } else if (mounted) {
      final err = ref.read(stockAdjustmentNotifierProvider).error?.toString() ?? 'Failed to post adjustment';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);
    final products = productsAsync.value ?? [];

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.tune, color: AppColors.primary),
          const SizedBox(width: 8),
          const Text('Record Physical Stock Adjustment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Adjust recorded stock count to match real physical inventory. Automatically creates balancing stock movement and adjustment voucher.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),

                // Product Selector
                DropdownButtonFormField<Product>(
                  initialValue: _selectedProduct,
                  decoration: const InputDecoration(
                    labelText: 'SELECT PRODUCT *',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: products.map((p) {
                    return DropdownMenuItem<Product>(
                      value: p,
                      child: Text('${p.name} (${p.sku ?? "No SKU"})'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedProduct = val);
                      _loadProductStock(val.id);
                    }
                  },
                  validator: (val) => val == null ? 'Please select a product' : null,
                ),
                const SizedBox(height: 16),

                // Live Stock & Difference Calculation Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('System Stock:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                            const SizedBox(height: 2),
                            _isLoadingStock
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(
                                    AppFormatters.formatQuantity(_currentSystemStock),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward, size: 16, color: AppColors.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Calculated Difference:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  '${_difference > 0 ? "+" : ""}${AppFormatters.formatQuantity(_difference)}',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: _difference > 0
                                        ? Colors.green
                                        : (_difference < 0 ? AppColors.error : AppColors.textPrimary),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (_difference != 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _difference > 0 ? Colors.green.shade50 : Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _difference > 0 ? 'ADJ IN' : 'ADJ OUT',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: _difference > 0 ? Colors.green.shade800 : Colors.red.shade800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Physical Count Input
                TextFormField(
                  controller: _physicalQtyController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'ACTUAL PHYSICAL QUANTITY *',
                    hintText: 'Enter physically counted stock',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Physical quantity is required';
                    if (double.tryParse(val) == null) return 'Enter a valid number';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // Adjustment Reason
                DropdownButtonFormField<String>(
                  initialValue: _selectedReason,
                  decoration: const InputDecoration(
                    labelText: 'REASON FOR ADJUSTMENT *',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: _reasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (val) => setState(() => _selectedReason = val!),
                ),
                const SizedBox(height: 14),

                // Date Picker
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _adjustmentDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setState(() => _adjustmentDate = picked);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.borderLight),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: AppColors.textMuted),
                            const SizedBox(width: 8),
                            Text('Adjustment Date: ${AppFormatters.formatDate(_adjustmentDate)}'),
                          ],
                        ),
                        const Icon(Icons.arrow_drop_down, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Narration
                TextFormField(
                  controller: _narrationController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'NARRATION / NOTES',
                    hintText: 'e.g. Audit variance verified by store manager',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.all(10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _submitAdjustment,
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Post Adjustment (Alt+S)'),
        ),
      ],
    );
  }
}

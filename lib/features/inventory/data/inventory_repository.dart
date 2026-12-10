import '../../../core/database/database_exception.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_adjustment_request.dart';
import '../../../core/models/stock_movement.dart';
import '../../../core/models/stock_summary.dart';
import '../../../core/models/voucher.dart';
import '../../masters/data/master_repository.dart';

abstract class IInventoryRepository {
  Future<List<StockSummary>> getStockSummary({
    String? categoryId,
    String? search,
    StockStatus? status,
    DateTime? asOfDate,
  });

  Future<List<StockMovement>> getStockLedger(
    String productId, {
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<double> getProductCurrentStock(String productId);

  Future<double> getProductWeightedAverageCost(String productId);

  Future<Voucher> postStockAdjustment(StockAdjustmentRequest request);

  Future<List<StockMovement>> getStockMovements({
    String? productId,
    String? movementType,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 100,
    int offset = 0,
  });

  Future<bool> getNegativeStockAllowed();

  Future<void> setNegativeStockAllowed(bool allowed);

  Future<Map<String, dynamic>> getInventoryDashboardKpis();

  // Used by Voucher Posting Engine to record movements atomically
  Future<void> recordMovement(StockMovement movement);
}

class SupabaseInventoryRepository implements IInventoryRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';
  static const String defaultFinancialYearId = '00000000-0000-0000-0000-000000000010';

  final IMasterRepository _masterRepository;
  final List<StockMovement> _movements = [];
  final List<Voucher> _adjustmentVouchers = [];
  bool _allowNegativeStock = false;
  bool _mockInitialized = false;

  SupabaseInventoryRepository({IMasterRepository? masterRepository})
      : _masterRepository = masterRepository ?? SupabaseMasterRepository() {
    _initMockData();
  }

  void _initMockData() {
    if (_mockInitialized) return;
    final now = DateTime.now();
    final beginningOfYear = DateTime(now.year, 4, 1);

    // Initial products with opening stock
    // Product 1: Special Ratlami Sev (Opening 50 KG @ ₹180)
    _movements.add(StockMovement(
      id: 'mov-init-1',
      companyId: defaultCompanyId,
      productId: 'prod-1',
      productName: 'Special Ratlami Sev',
      productSku: 'SEV-RAT-01',
      categoryName: 'Namkeen',
      unitName: 'Kilogram',
      voucherId: 'vch-init-opening-1',
      voucherNo: 'OPN-000001',
      voucherType: 'OPENING',
      movementType: 'OPENING',
      quantity: 50.0,
      unit: 'KG',
      unitRate: 180.0,
      totalValue: 9000.0,
      movementDate: beginningOfYear,
      reference: 'INITIAL-OPENING',
      narration: 'Opening Stock balance from setup',
      createdAt: beginningOfYear,
    ));

    // Product 2: Butter Toast 400g (Opening 100 PAC @ ₹35)
    _movements.add(StockMovement(
      id: 'mov-init-2',
      companyId: defaultCompanyId,
      productId: 'prod-2',
      productName: 'Butter Toast (400g)',
      productSku: 'TOAST-BUT-400',
      categoryName: 'Bakery',
      unitName: 'Packet',
      voucherId: 'vch-init-opening-2',
      voucherNo: 'OPN-000002',
      voucherType: 'OPENING',
      movementType: 'OPENING',
      quantity: 100.0,
      unit: 'PAC',
      unitRate: 35.0,
      totalValue: 3500.0,
      movementDate: beginningOfYear,
      reference: 'INITIAL-OPENING',
      narration: 'Opening Stock balance from setup',
      createdAt: beginningOfYear,
    ));

    // Sample Purchase In for Ratlami Sev (+30 KG @ ₹190)
    _movements.add(StockMovement(
      id: 'mov-init-3',
      companyId: defaultCompanyId,
      productId: 'prod-1',
      productName: 'Special Ratlami Sev',
      productSku: 'SEV-RAT-01',
      categoryName: 'Namkeen',
      unitName: 'Kilogram',
      voucherId: '00000000-0000-0000-0000-000000000502',
      voucherNo: 'PUR-000001',
      voucherType: 'PURCHASE',
      movementType: 'PURCHASE_IN',
      quantity: 30.0,
      unit: 'KG',
      unitRate: 190.0,
      totalValue: 5700.0,
      movementDate: now.subtract(const Duration(days: 3)),
      reference: 'BILL-4410',
      narration: 'Purchase from Haldiram Distributors',
      createdAt: now.subtract(const Duration(days: 3)),
    ));

    // Sample Sale Out for Ratlami Sev (-15 KG @ ₹260)
    _movements.add(StockMovement(
      id: 'mov-init-4',
      companyId: defaultCompanyId,
      productId: 'prod-1',
      productName: 'Special Ratlami Sev',
      productSku: 'SEV-RAT-01',
      categoryName: 'Namkeen',
      unitName: 'Kilogram',
      voucherId: '00000000-0000-0000-0000-000000000501',
      voucherNo: 'SAL-000001',
      voucherType: 'SALE',
      movementType: 'SALE_OUT',
      quantity: -15.0,
      unit: 'KG',
      unitRate: 183.75, // Uses weighted avg cost
      totalValue: 2756.25,
      movementDate: now.subtract(const Duration(days: 1)),
      reference: 'INV-1001',
      narration: 'Cash sale of ratlami sev',
      createdAt: now.subtract(const Duration(days: 1)),
    ));

    _mockInitialized = true;
  }

  @override
  Future<bool> getNegativeStockAllowed() async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client
              .from('companies')
              .select('allow_negative_stock')
              .eq('id', defaultCompanyId)
              .single();
          return res['allow_negative_stock'] as bool? ?? false;
        }
      } catch (_) {}
    }
    return _allowNegativeStock;
  }

  @override
  Future<void> setNegativeStockAllowed(bool allowed) async {
    _allowNegativeStock = allowed;
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          await client
              .from('companies')
              .update({'allow_negative_stock': allowed})
              .eq('id', defaultCompanyId);
        }
      } catch (_) {}
    }
  }

  @override
  Future<double> getProductCurrentStock(String productId) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_product_stock_balance', params: {
            'p_company_id': defaultCompanyId,
            'p_product_id': productId,
          });
          if (res != null) return (res as num).toDouble();
        }
      } catch (_) {}
    }

    // Local calculation from movements
    final productMovements = _movements.where((m) => m.productId == productId);
    double stock = 0.0;
    for (final m in productMovements) {
      if (m.isStockIn) {
        stock += m.quantity.abs();
      } else {
        stock -= m.quantity.abs();
      }
    }
    return stock;
  }

  @override
  Future<double> getProductWeightedAverageCost(String productId) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_product_weighted_average_cost', params: {
            'p_company_id': defaultCompanyId,
            'p_product_id': productId,
          });
          if (res != null) return (res as num).toDouble();
        }
      } catch (_) {}
    }

    // Local Weighted Average Cost calculation:
    // Sum of cost of all inward movements / Sum of qty of inward movements
    final inwardMovements = _movements.where((m) =>
        m.productId == productId &&
        (m.movementType == 'OPENING' ||
            m.movementType == 'PURCHASE_IN' ||
            m.movementType == 'PURCHASE' ||
            m.movementType == 'ADJUSTMENT_IN' ||
            m.movementType == 'SALES_RETURN_IN' ||
            m.movementType == 'SALES_RETURN'));

    double totalCost = 0.0;
    double totalQty = 0.0;

    for (final m in inwardMovements) {
      totalCost += m.totalValue;
      totalQty += m.quantity.abs();
    }

    if (totalQty > 0) {
      return double.parse((totalCost / totalQty).toStringAsFixed(4));
    }

    // Fallback to product's purchase price
    final products = await _masterRepository.getProducts();
    final p = products.firstWhere((item) => item.id == productId,
        orElse: () => Product(
              id: productId,
              companyId: defaultCompanyId,
              unitId: '',
              name: '',
              purchasePrice: 0.0,
              sellingPrice: 0.0,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ));
    return p.purchasePrice;
  }

  @override
  Future<List<StockSummary>> getStockSummary({
    String? categoryId,
    String? search,
    StockStatus? status,
    DateTime? asOfDate,
  }) async {
    final products = await _masterRepository.getProducts();
    final categories = await _masterRepository.getCategories();
    final units = await _masterRepository.getUnits();

    final List<StockSummary> summaries = [];

    for (final p in products) {
      final category = categories.cast<ProductCategory?>().firstWhere(
            (c) => c?.id == p.categoryId,
            orElse: () => null,
          );
      final unit = units.cast<Unit?>().firstWhere(
            (u) => u?.id == p.unitId,
            orElse: () => null,
          );

      final pMovements = _movements.where((m) {
        if (m.productId != p.id) return false;
        if (asOfDate != null && m.movementDate.isAfter(asOfDate)) return false;
        return true;
      }).toList();

      double opening = 0.0;
      double stockIn = 0.0;
      double stockOut = 0.0;

      for (final m in pMovements) {
        if (m.movementType == 'OPENING') {
          opening += m.quantity.abs();
        } else if (m.isStockIn) {
          stockIn += m.quantity.abs();
        } else {
          stockOut += m.quantity.abs();
        }
      }

      // If product has opening quantity in master but no movement was recorded yet, include it
      if (opening == 0.0 && p.openingQuantity > 0.0 && pMovements.isEmpty) {
        opening = p.openingQuantity;
      }

      final avgCost = await getProductWeightedAverageCost(p.id);

      final summary = StockSummary.fromProductAndMovements(
        productId: p.id,
        productName: p.name,
        sku: p.sku,
        categoryId: p.categoryId,
        categoryName: category?.name ?? 'Uncategorized',
        unitId: p.unitId,
        unitName: unit?.name ?? 'Units',
        openingStock: opening,
        stockIn: stockIn,
        stockOut: stockOut,
        minimumStock: p.minimumStock,
        averageCost: avgCost,
      );

      // Filter category
      if (categoryId != null && categoryId.isNotEmpty && p.categoryId != categoryId) {
        continue;
      }

      // Filter search
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim().toLowerCase();
        final matchName = p.name.toLowerCase().contains(query);
        final matchSku = p.sku?.toLowerCase().contains(query) ?? false;
        final matchCat = (category?.name ?? '').toLowerCase().contains(query);
        if (!matchName && !matchSku && !matchCat) continue;
      }

      // Filter status
      if (status != null && summary.status != status) {
        continue;
      }

      summaries.add(summary);
    }

    return summaries;
  }

  @override
  Future<List<StockMovement>> getStockLedger(
    String productId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          var query = client
              .from('inventory_movements')
              .select('*, products(name, sku, units(name), product_categories(name)), vouchers(voucher_no, voucher_type, reference_no, narration)')
              .eq('product_id', productId);

          if (startDate != null) {
            query = query.gte('movement_date', startDate.toIso8601String().split('T').first);
          }
          if (endDate != null) {
            query = query.lte('movement_date', endDate.toIso8601String().split('T').first);
          }

          final res = await query.order('movement_date', ascending: true).order('created_at', ascending: true);
          return (res as List<dynamic>).map((e) => StockMovement.fromJson(e)).toList();
        }
      } catch (_) {}
    }

    var list = _movements.where((m) => m.productId == productId).toList();

    if (startDate != null) {
      list = list.where((m) => !m.movementDate.isBefore(startDate)).toList();
    }
    if (endDate != null) {
      list = list.where((m) => !m.movementDate.isAfter(endDate)).toList();
    }

    list.sort((a, b) => a.movementDate.compareTo(b.movementDate));
    return list;
  }

  @override
  Future<List<StockMovement>> getStockMovements({
    String? productId,
    String? movementType,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 100,
    int offset = 0,
  }) async {
    var list = List<StockMovement>.from(_movements);

    if (productId != null && productId.isNotEmpty) {
      list = list.where((m) => m.productId == productId).toList();
    }
    if (movementType != null && movementType.isNotEmpty) {
      list = list.where((m) => m.movementType.toUpperCase() == movementType.toUpperCase()).toList();
    }
    if (startDate != null) {
      list = list.where((m) => !m.movementDate.isBefore(startDate)).toList();
    }
    if (endDate != null) {
      list = list.where((m) => !m.movementDate.isAfter(endDate)).toList();
    }

    list.sort((a, b) => b.movementDate.compareTo(a.movementDate));

    if (offset >= list.length) return [];
    final end = (offset + limit < list.length) ? offset + limit : list.length;
    return list.sublist(offset, end);
  }

  @override
  Future<Voucher> postStockAdjustment(StockAdjustmentRequest request) async {
    if (request.difference == 0) {
      throw DatabaseException('Physical quantity matches system quantity. No adjustment needed.');
    }

    final currentStock = await getProductCurrentStock(request.productId);
    final diff = request.physicalQuantity - currentStock;

    if (diff == 0) {
      throw DatabaseException('Physical stock matches current calculated stock.');
    }

    // Negative stock check if adjustment is reducing stock below 0
    if (request.physicalQuantity < 0 && !_allowNegativeStock) {
      throw DatabaseException('Insufficient stock available: Physical stock cannot be negative.');
    }

    final avgCost = await getProductWeightedAverageCost(request.productId);
    final adjValue = double.parse((diff.abs() * avgCost).toStringAsFixed(2));

    final now = DateTime.now();
    final voucherId = 'vch-adj-${now.microsecondsSinceEpoch}';
    final voucherNo = 'ADJ-${(_adjustmentVouchers.length + 1).toString().padLeft(6, '0')}';

    final products = await _masterRepository.getProducts();
    final p = products.firstWhere((item) => item.id == request.productId,
        orElse: () => Product(
              id: request.productId,
              companyId: request.companyId,
              unitId: '',
              name: 'Adjusted Product',
              createdAt: now,
              updatedAt: now,
            ));

    // Create Stock Movement
    final movement = StockMovement(
      id: 'mov-${now.microsecondsSinceEpoch}',
      companyId: request.companyId,
      productId: request.productId,
      productName: p.name,
      productSku: p.sku,
      voucherId: voucherId,
      voucherNo: voucherNo,
      voucherType: 'STOCK_ADJUSTMENT',
      movementType: diff > 0 ? 'ADJUSTMENT_IN' : 'ADJUSTMENT_OUT',
      quantity: diff, // Positive for in, negative for out
      unitRate: avgCost,
      totalValue: adjValue,
      movementDate: request.date,
      reference: voucherNo,
      narration: 'Stock Adjustment: ${request.reason} | ${request.narration ?? ""}',
      createdBy: request.userId,
      createdAt: now,
    );

    _movements.add(movement);

    // Create Stock Adjustment Voucher
    final voucher = Voucher(
      id: voucherId,
      companyId: request.companyId,
      financialYearId: request.financialYearId,
      voucherNo: voucherNo,
      voucherType: 'STOCK_ADJUSTMENT',
      voucherDate: request.date,
      narration: 'Stock Adjustment: ${request.reason} (${p.name}: ${diff > 0 ? "+" : ""}$diff)',
      totalAmount: adjValue,
      status: 'POSTED',
      createdAt: now,
      updatedAt: now,
      inventoryMovements: [
        InventoryMovement(
          id: movement.id,
          companyId: request.companyId,
          productId: request.productId,
          productName: p.name,
          voucherId: voucherId,
          movementType: movement.movementType,
          quantity: diff,
          unitRate: avgCost,
          totalValue: adjValue,
          movementDate: request.date,
          createdAt: now,
        ),
      ],
    );

    _adjustmentVouchers.add(voucher);
    return voucher;
  }

  @override
  Future<void> recordMovement(StockMovement movement) async {
    // Validate negative stock constraint
    if (!movement.isStockIn && !_allowNegativeStock) {
      final current = await getProductCurrentStock(movement.productId);
      if (current < movement.quantity.abs()) {
        throw DatabaseException(
          'Insufficient stock available. Product "${movement.productName ?? movement.productId}" has $current in stock, but ${movement.quantity.abs()} was requested.',
        );
      }
    }
    _movements.add(movement);
  }

  @override
  Future<Map<String, dynamic>> getInventoryDashboardKpis() async {
    final summaries = await getStockSummary();
    final totalProducts = summaries.length;
    double totalStockQty = 0.0;
    double totalStockValue = 0.0;
    int lowStockCount = 0;
    int outOfStockCount = 0;

    for (final s in summaries) {
      totalStockQty += s.closingStock;
      totalStockValue += s.totalStockValue;
      if (s.status == StockStatus.lowStock) lowStockCount++;
      if (s.status == StockStatus.outOfStock) outOfStockCount++;
    }

    return {
      'total_products': totalProducts,
      'total_stock_qty': totalStockQty,
      'total_stock_value': totalStockValue,
      'low_stock_count': lowStockCount,
      'out_of_stock_count': outOfStockCount,
    };
  }
}

enum StockStatus {
  inStock,
  lowStock,
  outOfStock;

  String get label {
    switch (this) {
      case StockStatus.inStock:
        return 'IN STOCK';
      case StockStatus.lowStock:
        return 'LOW STOCK';
      case StockStatus.outOfStock:
        return 'OUT OF STOCK';
    }
  }
}

class StockSummary {
  final String productId;
  final String productName;
  final String? sku;
  final String? categoryId;
  final String? categoryName;
  final String unitId;
  final String unitName;
  final double openingStock;
  final double stockIn;
  final double stockOut;
  final double closingStock;
  final double minimumStock;
  final double averageCost;
  final double totalStockValue;

  const StockSummary({
    required this.productId,
    required this.productName,
    this.sku,
    this.categoryId,
    this.categoryName,
    required this.unitId,
    required this.unitName,
    required this.openingStock,
    required this.stockIn,
    required this.stockOut,
    required this.closingStock,
    this.minimumStock = 0.0,
    this.averageCost = 0.0,
    required this.totalStockValue,
  });

  StockStatus get status {
    if (closingStock <= 0) {
      return StockStatus.outOfStock;
    } else if (minimumStock > 0 && closingStock < minimumStock) {
      return StockStatus.lowStock;
    }
    return StockStatus.inStock;
  }

  factory StockSummary.fromProductAndMovements({
    required String productId,
    required String productName,
    String? sku,
    String? categoryId,
    String? categoryName,
    required String unitId,
    required String unitName,
    double openingStock = 0.0,
    double openingCost = 0.0,
    double minimumStock = 0.0,
    double stockIn = 0.0,
    double stockOut = 0.0,
    double averageCost = 0.0,
  }) {
    final closing = openingStock + stockIn - stockOut;
    final totalVal = closing > 0 ? (closing * averageCost) : 0.0;

    return StockSummary(
      productId: productId,
      productName: productName,
      sku: sku,
      categoryId: categoryId,
      categoryName: categoryName,
      unitId: unitId,
      unitName: unitName,
      openingStock: openingStock,
      stockIn: stockIn,
      stockOut: stockOut,
      closingStock: closing,
      minimumStock: minimumStock,
      averageCost: averageCost,
      totalStockValue: totalVal,
    );
  }
}

class StockMovement {
  final String id;
  final String companyId;
  final String productId;
  final String? productName;
  final String? productSku;
  final String? categoryName;
  final String? unitName;
  final String voucherId;
  final String? voucherNo;
  final String? voucherType;
  final String? voucherLineId;
  final String movementType;
  final double quantity;
  final String? unit;
  final double unitRate;
  final double totalValue;
  final DateTime movementDate;
  final String? reference;
  final String? narration;
  final String? createdBy;
  final DateTime createdAt;

  const StockMovement({
    required this.id,
    required this.companyId,
    required this.productId,
    this.productName,
    this.productSku,
    this.categoryName,
    this.unitName,
    required this.voucherId,
    this.voucherNo,
    this.voucherType,
    this.voucherLineId,
    required this.movementType,
    required this.quantity,
    this.unit,
    this.unitRate = 0.0,
    this.totalValue = 0.0,
    required this.movementDate,
    this.reference,
    this.narration,
    this.createdBy,
    required this.createdAt,
  });

  bool get isStockIn {
    switch (movementType.toUpperCase()) {
      case 'OPENING':
      case 'PURCHASE_IN':
      case 'PURCHASE':
      case 'SALES_RETURN_IN':
      case 'SALES_RETURN':
      case 'SALE_RETURN':
      case 'ADJUSTMENT_IN':
        return true;
      case 'ADJUSTMENT':
        return quantity > 0;
      default:
        return false;
    }
  }

  double get qtyIn => isStockIn ? quantity.abs() : 0.0;
  double get qtyOut => !isStockIn ? quantity.abs() : 0.0;

  factory StockMovement.fromJson(Map<String, dynamic> json) {
    return StockMovement(
      id: json['id'] as String? ?? '',
      companyId: json['company_id'] as String? ?? '',
      productId: json['product_id'] as String,
      productName: json['products']?['name'] as String?,
      productSku: json['products']?['sku'] as String?,
      categoryName: json['products']?['product_categories']?['name'] as String?,
      unitName: json['products']?['units']?['name'] as String?,
      voucherId: json['voucher_id'] as String? ?? '',
      voucherNo: json['vouchers']?['voucher_no'] as String?,
      voucherType: json['vouchers']?['voucher_type'] as String?,
      voucherLineId: json['voucher_line_id'] as String?,
      movementType: json['movement_type'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unit: json['unit'] as String?,
      unitRate: (json['unit_rate'] as num?)?.toDouble() ?? 0.0,
      totalValue: (json['total_value'] as num?)?.toDouble() ?? 0.0,
      movementDate: DateTime.parse(json['movement_date'] as String),
      reference: json['reference'] as String? ?? json['vouchers']?['reference_no'] as String?,
      narration: json['narration'] as String? ?? json['vouchers']?['narration'] as String?,
      createdBy: json['created_by'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'product_id': productId,
      'voucher_id': voucherId,
      if (voucherLineId != null) 'voucher_line_id': voucherLineId,
      'movement_type': movementType,
      'quantity': quantity,
      if (unit != null) 'unit': unit,
      'unit_rate': unitRate,
      'total_value': totalValue,
      'movement_date': movementDate.toIso8601String().split('T').first,
      if (reference != null) 'reference': reference,
      if (narration != null) 'narration': narration,
      if (createdBy != null) 'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

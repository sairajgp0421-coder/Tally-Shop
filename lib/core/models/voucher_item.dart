class VoucherItem {
  final String id;
  final String voucherId;
  final String productId;
  final String? productName;
  final String? productSku;
  final double quantity;
  final double unitRate;
  final double discountAmount;
  final String? taxRateId;
  final double taxAmount;
  final double totalAmount;
  final DateTime createdAt;

  const VoucherItem({
    required this.id,
    required this.voucherId,
    required this.productId,
    this.productName,
    this.productSku,
    required this.quantity,
    this.unitRate = 0.0,
    this.discountAmount = 0.0,
    this.taxRateId,
    this.taxAmount = 0.0,
    required this.totalAmount,
    required this.createdAt,
  });

  double get netAmount => (quantity * unitRate) - discountAmount;

  factory VoucherItem.fromJson(Map<String, dynamic> json) {
    return VoucherItem(
      id: json['id'] as String? ?? '',
      voucherId: json['voucher_id'] as String? ?? '',
      productId: json['product_id'] as String,
      productName: json['products']?['name'] as String?,
      productSku: json['products']?['sku'] as String?,
      quantity: (json['quantity'] as num).toDouble(),
      unitRate: (json['unit_rate'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0.0,
      taxRateId: json['tax_rate_id'] as String?,
      taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num).toDouble(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'voucher_id': voucherId,
      'product_id': productId,
      'quantity': quantity,
      'unit_rate': unitRate,
      'discount_amount': discountAmount,
      'tax_rate_id': taxRateId,
      'tax_amount': taxAmount,
      'total_amount': totalAmount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  VoucherItem copyWith({
    String? id,
    String? voucherId,
    String? productId,
    String? productName,
    String? productSku,
    double? quantity,
    double? unitRate,
    double? discountAmount,
    String? taxRateId,
    double? taxAmount,
    double? totalAmount,
    DateTime? createdAt,
  }) {
    return VoucherItem(
      id: id ?? this.id,
      voucherId: voucherId ?? this.voucherId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      productSku: productSku ?? this.productSku,
      quantity: quantity ?? this.quantity,
      unitRate: unitRate ?? this.unitRate,
      discountAmount: discountAmount ?? this.discountAmount,
      taxRateId: taxRateId ?? this.taxRateId,
      taxAmount: taxAmount ?? this.taxAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

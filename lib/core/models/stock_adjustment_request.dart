class StockAdjustmentRequest {
  final String companyId;
  final String financialYearId;
  final String productId;
  final double systemQuantity;
  final double physicalQuantity;
  final String reason;
  final String? narration;
  final DateTime date;
  final String? userId;

  const StockAdjustmentRequest({
    required this.companyId,
    required this.financialYearId,
    required this.productId,
    required this.systemQuantity,
    required this.physicalQuantity,
    required this.reason,
    this.narration,
    required this.date,
    this.userId,
  });

  double get difference => physicalQuantity - systemQuantity;

  bool get isPositiveDifference => difference > 0;
  bool get isNegativeDifference => difference < 0;

  String get movementType => isPositiveDifference ? 'ADJUSTMENT_IN' : 'ADJUSTMENT_OUT';

  Map<String, dynamic> toRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_product_id': productId,
      'p_physical_qty': physicalQuantity,
      'p_reason': reason,
      'p_narration': narration,
      'p_date': date.toIso8601String().split('T').first,
      if (userId != null) 'p_user_id': userId,
    };
  }
}

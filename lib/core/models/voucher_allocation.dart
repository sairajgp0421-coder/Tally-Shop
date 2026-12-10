class VoucherAllocation {
  final String id;
  final String companyId;
  final String voucherId;
  final String againstVoucherId;
  final String? againstVoucherNo;
  final DateTime? againstVoucherDate;
  final double amount;
  final String allocationType;
  final DateTime createdAt;

  const VoucherAllocation({
    required this.id,
    required this.companyId,
    required this.voucherId,
    required this.againstVoucherId,
    this.againstVoucherNo,
    this.againstVoucherDate,
    required this.amount,
    this.allocationType = 'PAYMENT',
    required this.createdAt,
  });

  factory VoucherAllocation.fromJson(Map<String, dynamic> json) {
    return VoucherAllocation(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      voucherId: json['voucher_id'] as String,
      againstVoucherId: json['against_voucher_id'] as String,
      againstVoucherNo: json['against_voucher']?['voucher_no'] as String?,
      againstVoucherDate: json['against_voucher']?['voucher_date'] != null
          ? DateTime.tryParse(json['against_voucher']['voucher_date'] as String)
          : null,
      amount: (json['amount'] as num).toDouble(),
      allocationType: json['allocation_type'] as String? ?? 'PAYMENT',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'voucher_id': voucherId,
      'against_voucher_id': againstVoucherId,
      'amount': amount,
      'allocation_type': allocationType,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class VoucherAllocationInput {
  final String againstVoucherId;
  final double amount;

  const VoucherAllocationInput({
    required this.againstVoucherId,
    required this.amount,
  });

  Map<String, dynamic> toJson() {
    return {
      'against_voucher_id': againstVoucherId,
      'amount': amount,
    };
  }

  factory VoucherAllocationInput.fromJson(Map<String, dynamic> json) {
    return VoucherAllocationInput(
      againstVoucherId: json['against_voucher_id'] as String,
      amount: (json['amount'] as num).toDouble(),
    );
  }
}

class PendingBill {
  final String voucherId;
  final String voucherNo;
  final DateTime voucherDate;
  final String? referenceNo;
  final double totalAmount;
  final double allocatedAmount;
  final double pendingAmount;

  const PendingBill({
    required this.voucherId,
    required this.voucherNo,
    required this.voucherDate,
    this.referenceNo,
    required this.totalAmount,
    required this.allocatedAmount,
    required this.pendingAmount,
  });

  factory PendingBill.fromJson(Map<String, dynamic> json) {
    return PendingBill(
      voucherId: json['voucher_id'] as String,
      voucherNo: json['voucher_no'] as String,
      voucherDate: DateTime.parse(json['voucher_date'] as String),
      referenceNo: json['reference_no'] as String?,
      totalAmount: (json['total_amount'] as num).toDouble(),
      allocatedAmount: (json['allocated_amount'] as num).toDouble(),
      pendingAmount: (json['pending_amount'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'voucher_id': voucherId,
      'voucher_no': voucherNo,
      'voucher_date': voucherDate.toIso8601String().split('T').first,
      'reference_no': referenceNo,
      'total_amount': totalAmount,
      'allocated_amount': allocatedAmount,
      'pending_amount': pendingAmount,
    };
  }
}

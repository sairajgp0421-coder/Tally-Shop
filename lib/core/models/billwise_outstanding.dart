import 'package:flutter/foundation.dart';

/// Represents a single bill-wise outstanding item (Purchase Bill or Sales Invoice)
/// with real-time settlement tracking and overdue analysis.
@immutable
class BillWiseOutstandingItem {
  final String voucherId;
  final String voucherNo;
  final DateTime voucherDate;
  final DateTime? dueDate;
  final String contactId;
  final String contactName;
  final String? contactMobile;
  final String? referenceNo;
  final String voucherType; // 'PURCHASE' or 'SALE'
  final double originalAmount;
  final double settledAmount;
  final double outstandingAmount;
  final String status; // 'UNPAID', 'PARTIALLY_PAID', 'FULLY_PAID'
  final bool isOverdue;
  final int daysOverdue;

  const BillWiseOutstandingItem({
    required this.voucherId,
    required this.voucherNo,
    required this.voucherDate,
    this.dueDate,
    required this.contactId,
    required this.contactName,
    this.contactMobile,
    this.referenceNo,
    required this.voucherType,
    required this.originalAmount,
    required this.settledAmount,
    required this.outstandingAmount,
    required this.status,
    required this.isOverdue,
    required this.daysOverdue,
  });

  double get allocatedAmount => settledAmount;
  double get pendingAmount => outstandingAmount;

  factory BillWiseOutstandingItem.fromJson(Map<String, dynamic> json) {
    return BillWiseOutstandingItem(
      voucherId: json['voucher_id'] as String,
      voucherNo: json['voucher_no'] as String,
      voucherDate: DateTime.parse(json['voucher_date'] as String),
      dueDate: json['due_date'] != null ? DateTime.tryParse(json['due_date'] as String) : null,
      contactId: json['contact_id'] as String? ?? '',
      contactName: json['contact_name'] as String? ?? 'Unknown Party',
      contactMobile: json['contact_mobile'] as String?,
      referenceNo: json['reference_no'] as String?,
      voucherType: (json['voucher_type'] as String? ?? 'SALE').toUpperCase(),
      originalAmount: (json['original_amount'] as num?)?.toDouble() ?? 0.0,
      settledAmount: (json['settled_amount'] as num?)?.toDouble() ?? 0.0,
      outstandingAmount: (json['outstanding_amount'] as num?)?.toDouble() ?? 0.0,
      status: (json['status'] as String? ?? 'UNPAID').toUpperCase(),
      isOverdue: json['is_overdue'] as bool? ?? false,
      daysOverdue: (json['days_overdue'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'voucher_id': voucherId,
      'voucher_no': voucherNo,
      'voucher_date': voucherDate.toIso8601String().split('T').first,
      'due_date': dueDate?.toIso8601String().split('T').first,
      'contact_id': contactId,
      'contact_name': contactName,
      'contact_mobile': contactMobile,
      'reference_no': referenceNo,
      'voucher_type': voucherType,
      'original_amount': originalAmount,
      'settled_amount': settledAmount,
      'outstanding_amount': outstandingAmount,
      'status': status,
      'is_overdue': isOverdue,
      'days_overdue': daysOverdue,
    };
  }
}

/// Represents an individual settlement record allocated against a bill or invoice.
@immutable
class BillSettlementHistoryItem {
  final String allocationId;
  final String settlementVoucherId;
  final String settlementVoucherNo;
  final DateTime settlementDate;
  final String settlementType; // 'PAYMENT' or 'RECEIPT'
  final String? paymentMode;
  final String? referenceNo;
  final double allocatedAmount;
  final String? narration;

  const BillSettlementHistoryItem({
    required this.allocationId,
    required this.settlementVoucherId,
    required this.settlementVoucherNo,
    required this.settlementDate,
    required this.settlementType,
    this.paymentMode,
    this.referenceNo,
    required this.allocatedAmount,
    this.narration,
  });

  factory BillSettlementHistoryItem.fromJson(Map<String, dynamic> json) {
    return BillSettlementHistoryItem(
      allocationId: json['allocation_id'] as String,
      settlementVoucherId: json['settlement_voucher_id'] as String,
      settlementVoucherNo: json['settlement_voucher_no'] as String,
      settlementDate: DateTime.parse(json['settlement_date'] as String),
      settlementType: (json['settlement_type'] as String? ?? 'PAYMENT').toUpperCase(),
      paymentMode: json['payment_mode'] as String?,
      referenceNo: json['reference_no'] as String?,
      allocatedAmount: (json['allocated_amount'] as num?)?.toDouble() ?? 0.0,
      narration: json['narration'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'allocation_id': allocationId,
      'settlement_voucher_id': settlementVoucherId,
      'settlement_voucher_no': settlementVoucherNo,
      'settlement_date': settlementDate.toIso8601String().split('T').first,
      'settlement_type': settlementType,
      'payment_mode': paymentMode,
      'reference_no': referenceNo,
      'allocated_amount': allocatedAmount,
      'narration': narration,
    };
  }
}

/// Aggregated dashboard metrics for outstandings.
@immutable
class OutstandingSummary {
  final double totalCustomerReceivable;
  final double totalSupplierPayable;
  final double overdueCustomerReceivable;
  final double overdueSupplierPayable;
  final int unpaidInvoicesCount;
  final int unpaidBillsCount;
  final int overdueInvoicesCount;
  final int overdueBillsCount;

  const OutstandingSummary({
    this.totalCustomerReceivable = 0.0,
    this.totalSupplierPayable = 0.0,
    this.overdueCustomerReceivable = 0.0,
    this.overdueSupplierPayable = 0.0,
    this.unpaidInvoicesCount = 0,
    this.unpaidBillsCount = 0,
    this.overdueInvoicesCount = 0,
    this.overdueBillsCount = 0,
  });

  double get netPosition => totalCustomerReceivable - totalSupplierPayable;

  factory OutstandingSummary.empty() => const OutstandingSummary();

  factory OutstandingSummary.fromJson(Map<String, dynamic> json) {
    return OutstandingSummary(
      totalCustomerReceivable: (json['total_customer_receivable'] as num?)?.toDouble() ?? 0.0,
      totalSupplierPayable: (json['total_supplier_payable'] as num?)?.toDouble() ?? 0.0,
      overdueCustomerReceivable: (json['overdue_customer_receivable'] as num?)?.toDouble() ?? 0.0,
      overdueSupplierPayable: (json['overdue_supplier_payable'] as num?)?.toDouble() ?? 0.0,
      unpaidInvoicesCount: (json['unpaid_invoices_count'] as num?)?.toInt() ?? 0,
      unpaidBillsCount: (json['unpaid_bills_count'] as num?)?.toInt() ?? 0,
      overdueInvoicesCount: (json['overdue_invoices_count'] as num?)?.toInt() ?? 0,
      overdueBillsCount: (json['overdue_bills_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'total_customer_receivable': totalCustomerReceivable,
      'total_supplier_payable': totalSupplierPayable,
      'overdue_customer_receivable': overdueCustomerReceivable,
      'overdue_supplier_payable': overdueSupplierPayable,
      'unpaid_invoices_count': unpaidInvoicesCount,
      'unpaid_bills_count': unpaidBillsCount,
      'overdue_invoices_count': overdueInvoicesCount,
      'overdue_bills_count': overdueBillsCount,
    };
  }
}

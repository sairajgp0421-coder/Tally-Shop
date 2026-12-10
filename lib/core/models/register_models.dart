import 'package:flutter/foundation.dart';

/// Represents a single document entry in either the Purchase Register or Sales Register.
@immutable
class RegisterEntry {
  final String id;
  final String voucherNo;
  final DateTime voucherDate;
  final String? partyId;
  final String partyName;
  final String? referenceNo;
  final double taxableAmount;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final String status;
  final DateTime? dueDate;
  final double settledAmount;
  final double outstandingAmount;

  const RegisterEntry({
    required this.id,
    required this.voucherNo,
    required this.voucherDate,
    this.partyId,
    required this.partyName,
    this.referenceNo,
    required this.taxableAmount,
    this.discountAmount = 0.0,
    required this.taxAmount,
    required this.totalAmount,
    this.status = 'POSTED',
    this.dueDate,
    this.settledAmount = 0.0,
    this.outstandingAmount = 0.0,
  });

  bool get isFullySettled => totalAmount > 0 && outstandingAmount <= 0.001;

  bool get isOverdue {
    if (dueDate == null || isFullySettled) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }

  factory RegisterEntry.fromJson(Map<String, dynamic> json) {
    return RegisterEntry(
      id: json['id'] as String? ?? '',
      voucherNo: json['voucher_no'] as String? ?? '',
      voucherDate: json['voucher_date'] != null
          ? DateTime.parse(json['voucher_date'] as String)
          : DateTime.now(),
      partyId: json['supplier_id'] as String? ?? json['customer_id'] as String? ?? json['contact_id'] as String?,
      partyName: json['supplier_name'] as String? ?? json['customer_name'] as String? ?? json['contact_name'] as String? ?? 'Unknown Party',
      referenceNo: json['reference_no'] as String?,
      taxableAmount: (json['taxable_amount'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0.0,
      taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      status: (json['status'] as String? ?? 'POSTED').toUpperCase(),
      dueDate: json['due_date'] != null ? DateTime.parse(json['due_date'] as String) : null,
      settledAmount: (json['settled_amount'] as num?)?.toDouble() ?? 0.0,
      outstandingAmount: (json['outstanding_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Container with entries and authoritative aggregated totals for a Register (Purchase or Sales).
@immutable
class RegisterReportData {
  final String registerType; // 'PURCHASE' or 'SALE'
  final DateTime fromDate;
  final DateTime toDate;
  final List<RegisterEntry> entries;
  final int totalDocuments;
  final double totalTaxable;
  final double totalDiscount;
  final double totalTax;
  final double totalValue;
  final double totalOutstanding;

  const RegisterReportData({
    required this.registerType,
    required this.fromDate,
    required this.toDate,
    required this.entries,
    required this.totalDocuments,
    required this.totalTaxable,
    required this.totalDiscount,
    required this.totalTax,
    required this.totalValue,
    required this.totalOutstanding,
  });

  bool get reconciles {
    final computedTotal = double.parse(
      entries.where((e) => e.status == 'POSTED').fold<double>(0.0, (s, e) => s + e.totalAmount).toStringAsFixed(2),
    );
    final reportedTotal = double.parse(totalValue.toStringAsFixed(2));
    return (computedTotal - reportedTotal).abs() < 0.01;
  }
}

/// Represents a single chronological row in the Day Book.
@immutable
class DayBookEntry {
  final String id;
  final String voucherNo;
  final String voucherType;
  final DateTime voucherDate;
  final String? contactId;
  final String? contactName;
  final String? referenceNo;
  final String particulars;
  final double totalAmount;
  final double debitAmount;
  final double creditAmount;
  final String status;

  const DayBookEntry({
    required this.id,
    required this.voucherNo,
    required this.voucherType,
    required this.voucherDate,
    this.contactId,
    this.contactName,
    this.referenceNo,
    required this.particulars,
    required this.totalAmount,
    required this.debitAmount,
    required this.creditAmount,
    this.status = 'POSTED',
  });

  factory DayBookEntry.fromJson(Map<String, dynamic> json) {
    return DayBookEntry(
      id: json['id'] as String? ?? '',
      voucherNo: json['voucher_no'] as String? ?? '',
      voucherType: (json['voucher_type'] as String? ?? 'JOURNAL').toUpperCase(),
      voucherDate: json['voucher_date'] != null
          ? DateTime.parse(json['voucher_date'] as String)
          : DateTime.now(),
      contactId: json['contact_id'] as String?,
      contactName: json['contact_name'] as String?,
      referenceNo: json['reference_no'] as String?,
      particulars: json['particulars'] as String? ?? 'Double Entry Posting',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      debitAmount: (json['debit_amount'] as num?)?.toDouble() ?? (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      creditAmount: (json['credit_amount'] as num?)?.toDouble() ?? (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      status: (json['status'] as String? ?? 'POSTED').toUpperCase(),
    );
  }
}

/// Container with entries and double-entry totals for the Day Book.
@immutable
class DayBookReportData {
  final DateTime fromDate;
  final DateTime toDate;
  final List<DayBookEntry> entries;
  final int totalCount;
  final double totalDebit;
  final double totalCredit;

  const DayBookReportData({
    required this.fromDate,
    required this.toDate,
    required this.entries,
    required this.totalCount,
    required this.totalDebit,
    required this.totalCredit,
  });

  bool get reconciles => (totalDebit - totalCredit).abs() < 0.01;
}

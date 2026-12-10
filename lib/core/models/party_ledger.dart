import 'package:flutter/foundation.dart';

/// Represents a single chronological row in a Party's Ledger Account.
@immutable
class PartyLedgerEntry {
  final String entryId;
  final String voucherId;
  final String voucherNo;
  final String voucherType;
  final DateTime date;
  final String particulars;
  final String? referenceNo;
  final double debit;
  final double credit;
  final double runningBalance;
  final String runningBalanceType; // 'DR' or 'CR'
  final String status; // 'POSTED', 'CANCELLED'
  final String? narration;
  final double settledAmount;
  final double outstandingAmount;

  DateTime get voucherDate => date;

  const PartyLedgerEntry({
    required this.entryId,
    required this.voucherId,
    required this.voucherNo,
    required this.voucherType,
    required this.date,
    required this.particulars,
    this.referenceNo,
    required this.debit,
    required this.credit,
    required this.runningBalance,
    required this.runningBalanceType,
    this.status = 'POSTED',
    this.narration,
    this.settledAmount = 0.0,
    this.outstandingAmount = 0.0,
  });

  factory PartyLedgerEntry.fromJson(Map<String, dynamic> json) {
    return PartyLedgerEntry(
      entryId: json['entry_id'] as String? ?? json['id'] as String? ?? '',
      voucherId: json['voucher_id'] as String? ?? '',
      voucherNo: json['voucher_no'] as String? ?? '',
      voucherType: (json['voucher_type'] as String? ?? 'JOURNAL').toUpperCase(),
      date: DateTime.parse(json['entry_date'] as String),
      particulars: json['particulars'] as String? ?? 'Party Posting',
      referenceNo: json['reference_no'] as String?,
      debit: (json['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
      runningBalance: (json['running_balance'] as num?)?.toDouble() ?? 0.0,
      runningBalanceType: (json['running_balance_type'] as String? ?? 'DR').toUpperCase(),
      status: (json['status'] as String? ?? 'POSTED').toUpperCase(),
      narration: json['narration'] as String?,
      settledAmount: (json['settled_amount'] as num?)?.toDouble() ?? 0.0,
      outstandingAmount: (json['outstanding_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'entry_id': entryId,
      'voucher_id': voucherId,
      'voucher_no': voucherNo,
      'voucher_type': voucherType,
      'entry_date': date.toIso8601String().split('T').first,
      'particulars': particulars,
      'reference_no': referenceNo,
      'debit': debit,
      'credit': credit,
      'running_balance': runningBalance,
      'running_balance_type': runningBalanceType,
      'status': status,
      'narration': narration,
      'settled_amount': settledAmount,
      'outstanding_amount': outstandingAmount,
    };
  }
}

/// Represents the complete official statement of account for a Party over a specified date range.
@immutable
class PartyLedgerStatement {
  final String contactId;
  final String contactName;
  final String contactType; // 'CUSTOMER', 'SUPPLIER', 'BOTH'
  final String? mobile;
  final String? email;
  final String? gstin;
  final String? ledgerAccountId;
  final DateTime dateFrom;
  final DateTime dateTo;
  final double openingBalance;
  final String openingBalanceType; // 'DR' or 'CR'
  final List<PartyLedgerEntry> entries;
  final double totalDebit;
  final double totalCredit;
  final double closingBalance;
  final String closingBalanceType; // 'DR' or 'CR'
  final double totalOutstanding; // From Phase A8 bill-wise settlement

  const PartyLedgerStatement({
    required this.contactId,
    required this.contactName,
    required this.contactType,
    this.mobile,
    this.email,
    this.gstin,
    this.ledgerAccountId,
    required this.dateFrom,
    required this.dateTo,
    required this.openingBalance,
    required this.openingBalanceType,
    required this.entries,
    required this.totalDebit,
    required this.totalCredit,
    required this.closingBalance,
    required this.closingBalanceType,
    this.totalOutstanding = 0.0,
  });

  /// Signed opening balance (positive for DR, negative for CR).
  double get signedOpeningBalance =>
      openingBalanceType.toUpperCase() == 'DR' ? openingBalance : -openingBalance;

  /// Net debit/credit movement across the selected period.
  double get netPeriodMovement => totalDebit - totalCredit;

  /// Signed closing balance.
  double get signedClosingBalance =>
      closingBalanceType.toUpperCase() == 'DR' ? closingBalance : -closingBalance;

  /// Mathematical reconciliation check:
  /// Signed Opening + Net Period Movement == Signed Closing.
  bool get reconciles {
    final expected = signedOpeningBalance + netPeriodMovement;
    return (expected - signedClosingBalance).abs() < 0.01;
  }

  factory PartyLedgerStatement.fromJson(Map<String, dynamic> json) {
    return PartyLedgerStatement(
      contactId: json['contact_id'] as String? ?? '',
      contactName: json['contact_name'] as String? ?? 'Party Account',
      contactType: (json['contact_type'] as String? ?? 'CUSTOMER').toUpperCase(),
      mobile: json['mobile'] as String?,
      email: json['email'] as String?,
      gstin: json['gstin'] as String?,
      ledgerAccountId: json['ledger_account_id'] as String?,
      dateFrom: DateTime.parse(json['date_from'] as String),
      dateTo: DateTime.parse(json['date_to'] as String),
      openingBalance: (json['opening_balance'] as num?)?.toDouble() ?? 0.0,
      openingBalanceType: (json['opening_balance_type'] as String? ?? 'DR').toUpperCase(),
      entries: (json['entries'] as List<dynamic>?)
              ?.map((e) => PartyLedgerEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      totalDebit: (json['total_debit'] as num?)?.toDouble() ?? 0.0,
      totalCredit: (json['total_credit'] as num?)?.toDouble() ?? 0.0,
      closingBalance: (json['closing_balance'] as num?)?.toDouble() ?? 0.0,
      closingBalanceType: (json['closing_balance_type'] as String? ?? 'DR').toUpperCase(),
      totalOutstanding: (json['total_outstanding'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'contact_id': contactId,
      'contact_name': contactName,
      'contact_type': contactType,
      'mobile': mobile,
      'email': email,
      'gstin': gstin,
      'ledger_account_id': ledgerAccountId,
      'date_from': dateFrom.toIso8601String().split('T').first,
      'date_to': dateTo.toIso8601String().split('T').first,
      'opening_balance': openingBalance,
      'opening_balance_type': openingBalanceType,
      'entries': entries.map((e) => e.toJson()).toList(),
      'total_debit': totalDebit,
      'total_credit': totalCredit,
      'closing_balance': closingBalance,
      'closing_balance_type': closingBalanceType,
      'total_outstanding': totalOutstanding,
    };
  }
}

/// Overview card metrics for a Party in the Ledger directory.
@immutable
class PartyLedgerSummaryItem {
  final String contactId;
  final String contactName;
  final String contactType;
  final String? mobile;
  final String? email;
  final String? gstin;
  final double openingBalance;
  final String openingBalanceType;
  final double totalDebit;
  final double totalCredit;
  final double closingBalance;
  final String closingBalanceType;
  final double billwiseOutstanding;

  const PartyLedgerSummaryItem({
    required this.contactId,
    required this.contactName,
    required this.contactType,
    this.mobile,
    this.email,
    this.gstin,
    required this.openingBalance,
    required this.openingBalanceType,
    required this.totalDebit,
    required this.totalCredit,
    required this.closingBalance,
    required this.closingBalanceType,
    required this.billwiseOutstanding,
  });

  factory PartyLedgerSummaryItem.fromJson(Map<String, dynamic> json) {
    return PartyLedgerSummaryItem(
      contactId: json['contact_id'] as String,
      contactName: json['contact_name'] as String,
      contactType: (json['contact_type'] as String? ?? 'CUSTOMER').toUpperCase(),
      mobile: json['mobile'] as String?,
      email: json['email'] as String?,
      gstin: json['gstin'] as String?,
      openingBalance: (json['opening_balance'] as num?)?.toDouble() ?? 0.0,
      openingBalanceType: (json['opening_balance_type'] as String? ?? 'DR').toUpperCase(),
      totalDebit: (json['total_debit'] as num?)?.toDouble() ?? 0.0,
      totalCredit: (json['total_credit'] as num?)?.toDouble() ?? 0.0,
      closingBalance: (json['closing_balance'] as num?)?.toDouble() ?? 0.0,
      closingBalanceType: (json['closing_balance_type'] as String? ?? 'DR').toUpperCase(),
      billwiseOutstanding: (json['billwise_outstanding'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'contact_id': contactId,
      'contact_name': contactName,
      'contact_type': contactType,
      'mobile': mobile,
      'email': email,
      'gstin': gstin,
      'opening_balance': openingBalance,
      'opening_balance_type': openingBalanceType,
      'total_debit': totalDebit,
      'total_credit': totalCredit,
      'closing_balance': closingBalance,
      'closing_balance_type': closingBalanceType,
      'billwise_outstanding': billwiseOutstanding,
    };
  }
}

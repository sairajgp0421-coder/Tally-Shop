import 'voucher_item.dart';

class Voucher {
  final String id;
  final String companyId;
  final String financialYearId;
  final String voucherNo;
  final String voucherType;
  final DateTime voucherDate;
  final String? referenceNo;
  final String? contactId;
  final String? contactName;
  final String? contactType;
  final String? salesType;
  final String? purchaseType;
  final String? paymentMode;
  final String? paymentAccountId;
  final String? narration;
  final double totalAmount;
  final double? subtotal;
  final double? discountAmount;
  final double? taxAmount;
  final DateTime? dueDate;
  final List<dynamic>? allocations;
  final String? cancellationReason;
  final DateTime? cancelledAt;
  final DateTime? supplierInvoiceDate;
  final String status;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<LedgerEntry>? ledgerEntries;
  final List<InventoryMovement>? inventoryMovements;
  final List<VoucherItem>? voucherItems;

  const Voucher({
    required this.id,
    required this.companyId,
    required this.financialYearId,
    required this.voucherNo,
    required this.voucherType,
    required this.voucherDate,
    this.referenceNo,
    this.contactId,
    this.contactName,
    this.contactType,
    this.salesType,
    this.purchaseType,
    this.paymentMode,
    this.paymentAccountId,
    this.narration,
    required this.totalAmount,
    this.subtotal,
    this.discountAmount,
    this.taxAmount,
    this.dueDate,
    this.allocations,
    this.cancellationReason,
    this.cancelledAt,
    this.supplierInvoiceDate,
    this.status = 'POSTED',
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.ledgerEntries,
    this.inventoryMovements,
    this.voucherItems,
  });

  double get totalDebit =>
      ledgerEntries?.fold<double>(0.0, (sum, e) => sum + e.debit) ?? totalAmount;

  double get totalCredit =>
      ledgerEntries?.fold<double>(0.0, (sum, e) => sum + e.credit) ?? totalAmount;

  bool get isBalanced {
    if (ledgerEntries == null || ledgerEntries!.isEmpty) return true;
    return (totalDebit - totalCredit).abs() < 0.001;
  }

  factory Voucher.fromJson(Map<String, dynamic> json) {
    return Voucher(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      financialYearId: json['financial_year_id'] as String,
      voucherNo: json['voucher_no'] as String,
      voucherType: json['voucher_type'] as String,
      voucherDate: DateTime.parse(json['voucher_date'] as String),
      referenceNo: json['reference_no'] as String?,
      contactId: json['contact_id'] as String?,
      contactName: json['contacts']?['name'] as String?,
      contactType: json['contacts']?['contact_type'] as String?,
      salesType: json['sales_type'] as String?,
      purchaseType: json['purchase_type'] as String?,
      paymentMode: json['payment_mode'] as String?,
      paymentAccountId: json['payment_account_id'] as String?,
      narration: json['narration'] as String?,
      totalAmount: (json['total_amount'] as num).toDouble(),
      subtotal: (json['subtotal'] as num?)?.toDouble(),
      discountAmount: (json['discount_amount'] as num?)?.toDouble(),
      taxAmount: (json['tax_amount'] as num?)?.toDouble(),
      dueDate: json['due_date'] != null ? DateTime.parse(json['due_date'] as String) : null,
      allocations: json['allocations'] as List<dynamic>?,
      cancellationReason: json['cancellation_reason'] as String?,
      cancelledAt: json['cancelled_at'] != null ? DateTime.parse(json['cancelled_at'] as String) : null,
      supplierInvoiceDate: json['supplier_invoice_date'] != null ? DateTime.parse(json['supplier_invoice_date'] as String) : null,
      status: json['status'] as String? ?? 'POSTED',
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      ledgerEntries: (json['ledger_entries'] as List<dynamic>?)
          ?.map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      inventoryMovements: (json['inventory_movements'] as List<dynamic>?)
          ?.map((e) => InventoryMovement.fromJson(e as Map<String, dynamic>))
          .toList(),
      voucherItems: (json['voucher_items'] as List<dynamic>?)
          ?.map((e) => VoucherItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'financial_year_id': financialYearId,
      'voucher_no': voucherNo,
      'voucher_type': voucherType,
      'voucher_date': voucherDate.toIso8601String().split('T').first,
      'reference_no': referenceNo,
      'contact_id': contactId,
      'sales_type': salesType,
      'purchase_type': purchaseType,
      'payment_mode': paymentMode,
      'payment_account_id': paymentAccountId,
      'narration': narration,
      'total_amount': totalAmount,
      'subtotal': subtotal,
      'discount_amount': discountAmount,
      'tax_amount': taxAmount,
      'due_date': dueDate?.toIso8601String().split('T').first,
      'allocations': allocations,
      'cancellation_reason': cancellationReason,
      'cancelled_at': cancelledAt?.toIso8601String(),
      'supplier_invoice_date': supplierInvoiceDate?.toIso8601String().split('T').first,
      'status': status,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Voucher copyWith({
    String? id,
    String? companyId,
    String? financialYearId,
    String? voucherNo,
    String? voucherType,
    DateTime? voucherDate,
    String? referenceNo,
    String? contactId,
    String? contactName,
    String? contactType,
    String? salesType,
    String? purchaseType,
    String? paymentMode,
    String? paymentAccountId,
    String? narration,
    double? totalAmount,
    double? subtotal,
    double? discountAmount,
    double? taxAmount,
    DateTime? dueDate,
    List<dynamic>? allocations,
    String? cancellationReason,
    DateTime? cancelledAt,
    DateTime? supplierInvoiceDate,
    String? status,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<LedgerEntry>? ledgerEntries,
    List<InventoryMovement>? inventoryMovements,
    List<VoucherItem>? voucherItems,
  }) {
    return Voucher(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      financialYearId: financialYearId ?? this.financialYearId,
      voucherNo: voucherNo ?? this.voucherNo,
      voucherType: voucherType ?? this.voucherType,
      voucherDate: voucherDate ?? this.voucherDate,
      referenceNo: referenceNo ?? this.referenceNo,
      contactId: contactId ?? this.contactId,
      contactName: contactName ?? this.contactName,
      contactType: contactType ?? this.contactType,
      salesType: salesType ?? this.salesType,
      purchaseType: purchaseType ?? this.purchaseType,
      paymentMode: paymentMode ?? this.paymentMode,
      paymentAccountId: paymentAccountId ?? this.paymentAccountId,
      narration: narration ?? this.narration,
      totalAmount: totalAmount ?? this.totalAmount,
      subtotal: subtotal ?? this.subtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      taxAmount: taxAmount ?? this.taxAmount,
      dueDate: dueDate ?? this.dueDate,
      allocations: allocations ?? this.allocations,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      supplierInvoiceDate: supplierInvoiceDate ?? this.supplierInvoiceDate,
      status: status ?? this.status,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      ledgerEntries: ledgerEntries ?? this.ledgerEntries,
      inventoryMovements: inventoryMovements ?? this.inventoryMovements,
      voucherItems: voucherItems ?? this.voucherItems,
    );
  }
}

class LedgerEntry {
  final String id;
  final String voucherId;
  final String accountId;
  final String? accountName;
  final String? accountCode;
  final DateTime entryDate;
  final double debit;
  final double credit;
  final String? narration;
  final DateTime createdAt;

  const LedgerEntry({
    required this.id,
    required this.voucherId,
    required this.accountId,
    this.accountName,
    this.accountCode,
    required this.entryDate,
    this.debit = 0.0,
    this.credit = 0.0,
    this.narration,
    required this.createdAt,
  });

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    return LedgerEntry(
      id: json['id'] as String? ?? '',
      voucherId: json['voucher_id'] as String? ?? '',
      accountId: json['account_id'] as String,
      accountName: json['accounts']?['name'] as String?,
      accountCode: json['accounts']?['code'] as String?,
      entryDate: DateTime.parse(json['entry_date'] as String),
      debit: (json['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
      narration: json['narration'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'voucher_id': voucherId,
      'account_id': accountId,
      'entry_date': entryDate.toIso8601String().split('T').first,
      'debit': debit,
      'credit': credit,
      'narration': narration,
      'created_at': createdAt.toIso8601String(),
    };
  }

  LedgerEntry copyWith({
    String? id,
    String? voucherId,
    String? accountId,
    String? accountName,
    String? accountCode,
    DateTime? entryDate,
    double? debit,
    double? credit,
    String? narration,
    DateTime? createdAt,
  }) {
    return LedgerEntry(
      id: id ?? this.id,
      voucherId: voucherId ?? this.voucherId,
      accountId: accountId ?? this.accountId,
      accountName: accountName ?? this.accountName,
      accountCode: accountCode ?? this.accountCode,
      entryDate: entryDate ?? this.entryDate,
      debit: debit ?? this.debit,
      credit: credit ?? this.credit,
      narration: narration ?? this.narration,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class InventoryMovement {
  final String id;
  final String companyId;
  final String productId;
  final String? productName;
  final String voucherId;
  final String movementType;
  final double quantity;
  final double unitRate;
  final double totalValue;
  final DateTime movementDate;
  final DateTime createdAt;

  const InventoryMovement({
    required this.id,
    required this.companyId,
    required this.productId,
    this.productName,
    required this.voucherId,
    required this.movementType,
    required this.quantity,
    this.unitRate = 0.0,
    this.totalValue = 0.0,
    required this.movementDate,
    required this.createdAt,
  });

  factory InventoryMovement.fromJson(Map<String, dynamic> json) {
    return InventoryMovement(
      id: json['id'] as String? ?? '',
      companyId: json['company_id'] as String? ?? '',
      productId: json['product_id'] as String,
      productName: json['products']?['name'] as String?,
      voucherId: json['voucher_id'] as String? ?? '',
      movementType: json['movement_type'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unitRate: (json['unit_rate'] as num?)?.toDouble() ?? 0.0,
      totalValue: (json['total_value'] as num?)?.toDouble() ?? 0.0,
      movementDate: DateTime.parse(json['movement_date'] as String),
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
      'movement_type': movementType,
      'quantity': quantity,
      'unit_rate': unitRate,
      'total_value': totalValue,
      'movement_date': movementDate.toIso8601String().split('T').first,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class LedgerEntryInput {
  final String accountId;
  final double debit;
  final double credit;
  final String? narration;

  const LedgerEntryInput({
    required this.accountId,
    this.debit = 0.0,
    this.credit = 0.0,
    this.narration,
  });

  Map<String, dynamic> toJson() {
    return {
      'account_id': accountId,
      'debit': debit,
      'credit': credit,
      if (narration != null) 'narration': narration,
    };
  }
}

class InventoryMovementInput {
  final String productId;
  final String movementType; // 'PURCHASE', 'SALE', 'PURCHASE_RETURN', 'SALES_RETURN', 'ADJUSTMENT'
  final double quantity; // positive for in, negative for out
  final double unitRate;
  final double totalValue;

  const InventoryMovementInput({
    required this.productId,
    required this.movementType,
    required this.quantity,
    this.unitRate = 0.0,
    this.totalValue = 0.0,
  });

  Map<String, dynamic> toJson() {
    return {
      'product_id': productId,
      'movement_type': movementType,
      'quantity': quantity,
      'unit_rate': unitRate,
      'total_value': totalValue,
    };
  }
}

class VoucherItemInput {
  final String productId;
  final double quantity;
  final double unitRate;
  final double discountAmount;
  final String? taxRateId;
  final double taxAmount;
  final double totalAmount;

  const VoucherItemInput({
    required this.productId,
    required this.quantity,
    this.unitRate = 0.0,
    this.discountAmount = 0.0,
    this.taxRateId,
    this.taxAmount = 0.0,
    required this.totalAmount,
  });

  Map<String, dynamic> toJson() {
    return {
      'product_id': productId,
      'quantity': quantity,
      'unit_rate': unitRate,
      'discount_amount': discountAmount,
      'tax_rate_id': taxRateId,
      'tax_amount': taxAmount,
      'total_amount': totalAmount,
    };
  }
}

class VoucherPostRequest {
  final String companyId;
  final String financialYearId;
  final String voucherType;
  final String? voucherNo;
  final DateTime voucherDate;
  final DateTime? supplierInvoiceDate;
  final String? referenceNo;
  final String? contactId;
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
  final String? status;
  final List<LedgerEntryInput> ledgerEntries;
  final List<InventoryMovementInput> inventoryMovements;
  final List<VoucherItemInput> voucherItems;

  const VoucherPostRequest({
    required this.companyId,
    required this.financialYearId,
    required this.voucherType,
    this.voucherNo,
    required this.voucherDate,
    this.supplierInvoiceDate,
    this.referenceNo,
    this.contactId,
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
    this.status,
    this.ledgerEntries = const [],
    this.inventoryMovements = const [],
    this.voucherItems = const [],
  });

  double get totalDebit =>
      ledgerEntries.fold<double>(0.0, (sum, e) => sum + e.debit);

  double get totalCredit =>
      ledgerEntries.fold<double>(0.0, (sum, e) => sum + e.credit);

  double get difference => (totalDebit - totalCredit).abs();

  bool get isBalanced => difference < 0.01;

  void validate() {
    if (status == 'DRAFT') {
      return;
    }

    if (ledgerEntries.length < 2) {
      throw ArgumentError(
          'Double-entry rule violation: Voucher must have at least 2 ledger entries.');
    }

    if (!isBalanced) {
      throw ArgumentError(
        'Double-entry balance violation: Total Debit (₹${totalDebit.toStringAsFixed(2)}) does not equal Total Credit (₹${totalCredit.toStringAsFixed(2)}).',
      );
    }

    if (totalDebit <= 0) {
      throw ArgumentError('Financial validity error: Voucher total amount must be > 0.');
    }

    if (voucherItems.isNotEmpty) {
      for (final item in voucherItems) {
        if (item.quantity <= 0) {
          throw ArgumentError('Invalid quantity error: Line item quantity must be greater than zero.');
        }
        if (item.unitRate < 0) {
          throw ArgumentError('Invalid rate error: Line item unit rate cannot be negative.');
        }
        if (item.discountAmount != null && item.discountAmount! < 0) {
          throw ArgumentError('Invalid discount error: Line item discount cannot be negative.');
        }
        if (item.totalAmount < 0) {
          throw ArgumentError('Invalid line total: Line item total cannot be negative.');
        }
      }
    }
  }

  Map<String, dynamic> toSalesRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_voucher_no': voucherNo,
      'p_voucher_date': voucherDate.toIso8601String().split('T').first,
      'p_sales_type': (salesType ?? 'CREDIT').toUpperCase(),
      'p_customer_contact_id': contactId,
      'p_reference_no': referenceNo,
      'p_due_date': dueDate?.toIso8601String().split('T').first,
      'p_payment_account_id': paymentAccountId,
      'p_narration': narration,
      'p_subtotal': subtotal ?? totalAmount,
      'p_discount_amount': discountAmount ?? 0.0,
      'p_tax_amount': taxAmount ?? 0.0,
      'p_grand_total': totalAmount,
      'p_status': status ?? 'POSTED',
      'p_ledger_entries': ledgerEntries.map((e) => e.toJson()).toList(),
      'p_inventory_movements': inventoryMovements.map((e) => e.toJson()).toList(),
      'p_voucher_items': voucherItems.map((e) => e.toJson()).toList(),
    };
  }

  Map<String, dynamic> toPurchaseRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_voucher_no': voucherNo,
      'p_voucher_date': voucherDate.toIso8601String().split('T').first,
      'p_purchase_type': (purchaseType ?? 'CREDIT').toUpperCase(),
      'p_supplier_contact_id': contactId,
      'p_reference_no': referenceNo,
      'p_supplier_invoice_date': supplierInvoiceDate?.toIso8601String().split('T').first,
      'p_due_date': dueDate?.toIso8601String().split('T').first,
      'p_payment_account_id': paymentAccountId,
      'p_narration': narration,
      'p_subtotal': subtotal ?? totalAmount,
      'p_discount_amount': discountAmount ?? 0.0,
      'p_tax_amount': taxAmount ?? 0.0,
      'p_grand_total': totalAmount,
      'p_status': status ?? 'POSTED',
      'p_ledger_entries': ledgerEntries.map((e) => e.toJson()).toList(),
      'p_inventory_movements': inventoryMovements.map((e) => e.toJson()).toList(),
      'p_voucher_items': voucherItems.map((e) => e.toJson()).toList(),
    };
  }

  Map<String, dynamic> toPaymentRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_voucher_no': voucherNo,
      'p_voucher_date': voucherDate.toIso8601String().split('T').first,
      'p_supplier_contact_id': contactId,
      'p_payment_account_id': paymentAccountId,
      'p_payment_mode': (paymentMode ?? 'BANK').toUpperCase(),
      'p_reference_no': referenceNo,
      'p_narration': narration,
      'p_amount': totalAmount,
      'p_status': status ?? 'POSTED',
      'p_ledger_entries': ledgerEntries.map((e) => e.toJson()).toList(),
      'p_allocations': allocations?.map((a) {
        if (a is Map) return a;
        if (a is VoucherAllocationInput) return a.toJson();
        if (a is VoucherAllocation) return {'against_voucher_id': a.againstVoucherId, 'amount': a.amount};
        return (a as dynamic).toJson();
      }).toList() ?? [],
    };
  }

  Map<String, dynamic> toReceiptRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_voucher_no': voucherNo,
      'p_voucher_date': voucherDate.toIso8601String().split('T').first,
      'p_customer_contact_id': contactId,
      'p_receipt_account_id': paymentAccountId,
      'p_payment_mode': (paymentMode ?? 'BANK').toUpperCase(),
      'p_reference_no': referenceNo,
      'p_narration': narration,
      'p_amount': totalAmount,
      'p_status': status ?? 'POSTED',
      'p_ledger_entries': ledgerEntries.map((e) => e.toJson()).toList(),
      'p_allocations': allocations?.map((a) {
        if (a is Map) return a;
        if (a is VoucherAllocationInput) return a.toJson();
        if (a is VoucherAllocation) return {'against_voucher_id': a.againstVoucherId, 'amount': a.amount};
        return (a as dynamic).toJson();
      }).toList() ?? [],
    };
  }

  Map<String, dynamic> toRpcParams() {
    return {
      'p_company_id': companyId,
      'p_financial_year_id': financialYearId,
      'p_voucher_no': voucherNo,
      'p_voucher_type': voucherType,
      'p_voucher_date': voucherDate.toIso8601String().split('T').first,
      'p_supplier_invoice_date': supplierInvoiceDate?.toIso8601String().split('T').first,
      'p_reference_no': referenceNo,
      'p_contact_id': contactId,
      'p_sales_type': salesType,
      'p_purchase_type': purchaseType,
      'p_payment_mode': paymentMode,
      'p_payment_account_id': paymentAccountId,
      'p_narration': narration,
      'p_total_amount': totalAmount,
      'p_subtotal': subtotal,
      'p_discount_amount': discountAmount,
      'p_tax_amount': taxAmount,
      'p_due_date': dueDate?.toIso8601String().split('T').first,
      'p_allocations': allocations,
      'p_ledger_entries': ledgerEntries.map((e) => e.toJson()).toList(),
      'p_inventory_movements': inventoryMovements.map((e) => e.toJson()).toList(),
      'p_voucher_items': voucherItems.map((e) => e.toJson()).toList(),
    };
  }
}

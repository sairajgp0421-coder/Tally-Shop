/// Professional Voucher Architecture
/// Every transaction generates a unique sequential voucher.
enum VoucherType {
  sale,
  purchase,
  receipt,
  payment,
  expense,
  contra,
  journal,
  creditNote,
  debitNote,
  stockAdjustment,
}

extension VoucherTypeExtension on VoucherType {
  String get code {
    switch (this) {
      case VoucherType.sale:
        return 'SAL';
      case VoucherType.purchase:
        return 'PUR';
      case VoucherType.receipt:
        return 'REC';
      case VoucherType.payment:
        return 'PAY';
      case VoucherType.expense:
        return 'EXP';
      case VoucherType.contra:
        return 'CTR';
      case VoucherType.journal:
        return 'JRN';
      case VoucherType.creditNote:
        return 'CRN';
      case VoucherType.debitNote:
        return 'DBN';
      case VoucherType.stockAdjustment:
        return 'STK';
    }
  }

  String get displayName {
    switch (this) {
      case VoucherType.sale:
        return 'Sales Voucher';
      case VoucherType.purchase:
        return 'Purchase Voucher';
      case VoucherType.receipt:
        return 'Receipt Voucher';
      case VoucherType.payment:
        return 'Payment Voucher';
      case VoucherType.expense:
        return 'Direct Expense';
      case VoucherType.contra:
        return 'Contra (Cash/Bank)';
      case VoucherType.journal:
        return 'Journal Voucher';
      case VoucherType.creditNote:
        return 'Credit Note (Sales Return)';
      case VoucherType.debitNote:
        return 'Debit Note (Purchase Return)';
      case VoucherType.stockAdjustment:
        return 'Stock Adjustment';
    }
  }

  String get shortcutHint {
    switch (this) {
      case VoucherType.contra:
        return 'F4';
      case VoucherType.payment:
        return 'F5';
      case VoucherType.receipt:
        return 'F6';
      case VoucherType.journal:
        return 'F7';
      case VoucherType.sale:
        return 'F8';
      case VoucherType.purchase:
        return 'F9';
      case VoucherType.creditNote:
        return 'Ctrl+F8';
      case VoucherType.debitNote:
        return 'Ctrl+F9';
      case VoucherType.expense:
        return 'F10';
      case VoucherType.stockAdjustment:
        return 'Alt+F7';
    }
  }
}

/// Voucher constants and keyboard navigation helpers
enum VoucherKind {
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

class VoucherConstants {
  static const Map<VoucherKind, String> prefixes = {
    VoucherKind.sale: 'SAL',
    VoucherKind.purchase: 'PUR',
    VoucherKind.receipt: 'REC',
    VoucherKind.payment: 'PAY',
    VoucherKind.expense: 'EXP',
    VoucherKind.contra: 'CTR',
    VoucherKind.journal: 'JRN',
    VoucherKind.creditNote: 'CRN',
    VoucherKind.debitNote: 'DBN',
    VoucherKind.stockAdjustment: 'STK',
  };

  static const Map<VoucherKind, String> titles = {
    VoucherKind.sale: 'Sales Voucher',
    VoucherKind.purchase: 'Purchase Voucher',
    VoucherKind.receipt: 'Receipt Voucher',
    VoucherKind.payment: 'Payment Voucher',
    VoucherKind.expense: 'Direct Expense',
    VoucherKind.contra: 'Contra (Cash/Bank)',
    VoucherKind.journal: 'Journal Voucher',
    VoucherKind.creditNote: 'Credit Note (Return)',
    VoucherKind.debitNote: 'Debit Note (Return)',
    VoucherKind.stockAdjustment: 'Stock Adjustment',
  };

  static const Map<VoucherKind, String> shortcuts = {
    VoucherKind.contra: 'F4',
    VoucherKind.payment: 'F5',
    VoucherKind.receipt: 'F6',
    VoucherKind.journal: 'F7',
    VoucherKind.sale: 'F8',
    VoucherKind.purchase: 'F9',
    VoucherKind.expense: 'F10',
    VoucherKind.creditNote: 'Ctrl+F8',
    VoucherKind.debitNote: 'Ctrl+F9',
    VoucherKind.stockAdjustment: 'Alt+F7',
  };

  static String getPrefix(VoucherKind kind) => prefixes[kind] ?? 'VCH';
  static String getTitle(VoucherKind kind) => titles[kind] ?? 'Voucher';
  static String getShortcut(VoucherKind kind) => shortcuts[kind] ?? '';
}

class CompanySettings {
  final String legalName;
  final String tradeName;
  final String address;
  final String phone;
  final String email;
  final String gstin;
  final String currency;
  final String currencySymbol;
  final String invoiceFooter;
  final String termsAndConditions;

  const CompanySettings({
    this.legalName = 'Vijayrath Store Private Limited',
    this.tradeName = 'Vijayrath Store',
    this.address = 'Shop #4, Main Market Road, Commercial Complex, Sector 4, Indore - 452001',
    this.phone = '+91 98260 12345',
    this.email = 'accounts@vijayrath.com',
    this.gstin = '23AABCU9603R1ZM',
    this.currency = 'INR',
    this.currencySymbol = '₹',
    this.invoiceFooter = 'Thank you for your business! Subject to local jurisdiction.',
    this.termsAndConditions = '1. Goods once sold will be returned as per return policy.\n2. Interest @18% p.a. will be charged for overdue payments.',
  });

  factory CompanySettings.fromJson(Map<String, dynamic> json) {
    return CompanySettings(
      legalName: json['legal_name'] as String? ?? 'Vijayrath Store Private Limited',
      tradeName: json['trade_name'] as String? ?? 'Vijayrath Store',
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      gstin: json['gstin'] as String? ?? '',
      currency: json['currency'] as String? ?? 'INR',
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      invoiceFooter: json['invoice_footer'] as String? ?? '',
      termsAndConditions: json['terms_and_conditions'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'legal_name': legalName,
      'trade_name': tradeName,
      'address': address,
      'phone': phone,
      'email': email,
      'gstin': gstin,
      'currency': currency,
      'currency_symbol': currencySymbol,
      'invoice_footer': invoiceFooter,
      'terms_and_conditions': termsAndConditions,
    };
  }

  CompanySettings copyWith({
    String? legalName,
    String? tradeName,
    String? address,
    String? phone,
    String? email,
    String? gstin,
    String? currency,
    String? currencySymbol,
    String? invoiceFooter,
    String? termsAndConditions,
  }) {
    return CompanySettings(
      legalName: legalName ?? this.legalName,
      tradeName: tradeName ?? this.tradeName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gstin: gstin ?? this.gstin,
      currency: currency ?? this.currency,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      invoiceFooter: invoiceFooter ?? this.invoiceFooter,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
    );
  }
}

class AccountingSettings {
  final String defaultCashAccountId;
  final String defaultBankAccountId;
  final String defaultSalesAccountId;
  final String defaultPurchaseAccountId;
  final String defaultRoundOffAccountId;
  final int decimalPrecision;
  final bool autoRoundOffVouchers;

  const AccountingSettings({
    this.defaultCashAccountId = '00000000-0000-0000-0000-000000000201',
    this.defaultBankAccountId = '00000000-0000-0000-0000-000000000210',
    this.defaultSalesAccountId = '00000000-0000-0000-0000-000000000202',
    this.defaultPurchaseAccountId = '00000000-0000-0000-0000-000000000203',
    this.defaultRoundOffAccountId = '00000000-0000-0000-0000-000000000206',
    this.decimalPrecision = 2,
    this.autoRoundOffVouchers = true,
  });

  factory AccountingSettings.fromJson(Map<String, dynamic> json) {
    return AccountingSettings(
      defaultCashAccountId: json['default_cash_account_id'] as String? ?? '00000000-0000-0000-0000-000000000201',
      defaultBankAccountId: json['default_bank_account_id'] as String? ?? '00000000-0000-0000-0000-000000000210',
      defaultSalesAccountId: json['default_sales_account_id'] as String? ?? '00000000-0000-0000-0000-000000000202',
      defaultPurchaseAccountId: json['default_purchase_account_id'] as String? ?? '00000000-0000-0000-0000-000000000203',
      defaultRoundOffAccountId: json['default_round_off_account_id'] as String? ?? '00000000-0000-0000-0000-000000000206',
      decimalPrecision: json['decimal_precision'] as int? ?? 2,
      autoRoundOffVouchers: json['auto_round_off_vouchers'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'default_cash_account_id': defaultCashAccountId,
      'default_bank_account_id': defaultBankAccountId,
      'default_sales_account_id': defaultSalesAccountId,
      'default_purchase_account_id': defaultPurchaseAccountId,
      'default_round_off_account_id': defaultRoundOffAccountId,
      'decimal_precision': decimalPrecision,
      'auto_round_off_vouchers': autoRoundOffVouchers,
    };
  }

  AccountingSettings copyWith({
    String? defaultCashAccountId,
    String? defaultBankAccountId,
    String? defaultSalesAccountId,
    String? defaultPurchaseAccountId,
    String? defaultRoundOffAccountId,
    int? decimalPrecision,
    bool? autoRoundOffVouchers,
  }) {
    return AccountingSettings(
      defaultCashAccountId: defaultCashAccountId ?? this.defaultCashAccountId,
      defaultBankAccountId: defaultBankAccountId ?? this.defaultBankAccountId,
      defaultSalesAccountId: defaultSalesAccountId ?? this.defaultSalesAccountId,
      defaultPurchaseAccountId: defaultPurchaseAccountId ?? this.defaultPurchaseAccountId,
      defaultRoundOffAccountId: defaultRoundOffAccountId ?? this.defaultRoundOffAccountId,
      decimalPrecision: decimalPrecision ?? this.decimalPrecision,
      autoRoundOffVouchers: autoRoundOffVouchers ?? this.autoRoundOffVouchers,
    );
  }
}

class InventorySettings {
  final bool allowNegativeStock;
  final String valuationMethod; // 'WEIGHTED_AVERAGE', 'FIFO'
  final int quantityPrecision;
  final double defaultMinimumStockAlert;

  const InventorySettings({
    this.allowNegativeStock = false,
    this.valuationMethod = 'WEIGHTED_AVERAGE',
    this.quantityPrecision = 2,
    this.defaultMinimumStockAlert = 5.0,
  });

  factory InventorySettings.fromJson(Map<String, dynamic> json) {
    return InventorySettings(
      allowNegativeStock: json['allow_negative_stock'] as bool? ?? false,
      valuationMethod: json['valuation_method'] as String? ?? 'WEIGHTED_AVERAGE',
      quantityPrecision: json['quantity_precision'] as int? ?? 2,
      defaultMinimumStockAlert: (json['default_minimum_stock_alert'] as num?)?.toDouble() ?? 5.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'allow_negative_stock': allowNegativeStock,
      'valuation_method': valuationMethod,
      'quantity_precision': quantityPrecision,
      'default_minimum_stock_alert': defaultMinimumStockAlert,
    };
  }

  InventorySettings copyWith({
    bool? allowNegativeStock,
    String? valuationMethod,
    int? quantityPrecision,
    double? defaultMinimumStockAlert,
  }) {
    return InventorySettings(
      allowNegativeStock: allowNegativeStock ?? this.allowNegativeStock,
      valuationMethod: valuationMethod ?? this.valuationMethod,
      quantityPrecision: quantityPrecision ?? this.quantityPrecision,
      defaultMinimumStockAlert: defaultMinimumStockAlert ?? this.defaultMinimumStockAlert,
    );
  }
}

class InvoiceNumberingSettings {
  final String salesPrefix;
  final String purchasePrefix;
  final String receiptPrefix;
  final String paymentPrefix;
  final String expensePrefix;
  final String contraPrefix;
  final String journalPrefix;
  final String creditNotePrefix;
  final String debitNotePrefix;
  final String stockAdjustmentPrefix;
  final int paddingZeros;

  const InvoiceNumberingSettings({
    this.salesPrefix = 'SAL',
    this.purchasePrefix = 'PUR',
    this.receiptPrefix = 'REC',
    this.paymentPrefix = 'PAY',
    this.expensePrefix = 'EXP',
    this.contraPrefix = 'CTR',
    this.journalPrefix = 'JRN',
    this.creditNotePrefix = 'CRN',
    this.debitNotePrefix = 'DBN',
    this.stockAdjustmentPrefix = 'STK',
    this.paddingZeros = 6,
  });

  factory InvoiceNumberingSettings.fromJson(Map<String, dynamic> json) {
    return InvoiceNumberingSettings(
      salesPrefix: json['sales_prefix'] as String? ?? 'SAL',
      purchasePrefix: json['purchase_prefix'] as String? ?? 'PUR',
      receiptPrefix: json['receipt_prefix'] as String? ?? 'REC',
      paymentPrefix: json['payment_prefix'] as String? ?? 'PAY',
      expensePrefix: json['expense_prefix'] as String? ?? 'EXP',
      contraPrefix: json['contra_prefix'] as String? ?? 'CTR',
      journalPrefix: json['journal_prefix'] as String? ?? 'JRN',
      creditNotePrefix: json['credit_note_prefix'] as String? ?? 'CRN',
      debitNotePrefix: json['debit_note_prefix'] as String? ?? 'DBN',
      stockAdjustmentPrefix: json['stock_adjustment_prefix'] as String? ?? 'STK',
      paddingZeros: json['padding_zeros'] as int? ?? 6,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sales_prefix': salesPrefix,
      'purchase_prefix': purchasePrefix,
      'receipt_prefix': receiptPrefix,
      'payment_prefix': paymentPrefix,
      'expense_prefix': expensePrefix,
      'contra_prefix': contraPrefix,
      'journal_prefix': journalPrefix,
      'credit_note_prefix': creditNotePrefix,
      'debit_note_prefix': debitNotePrefix,
      'stock_adjustment_prefix': stockAdjustmentPrefix,
      'padding_zeros': paddingZeros,
    };
  }

  InvoiceNumberingSettings copyWith({
    String? salesPrefix,
    String? purchasePrefix,
    String? receiptPrefix,
    String? paymentPrefix,
    String? expensePrefix,
    String? contraPrefix,
    String? journalPrefix,
    String? creditNotePrefix,
    String? debitNotePrefix,
    String? stockAdjustmentPrefix,
    int? paddingZeros,
  }) {
    return InvoiceNumberingSettings(
      salesPrefix: salesPrefix ?? this.salesPrefix,
      purchasePrefix: purchasePrefix ?? this.purchasePrefix,
      receiptPrefix: receiptPrefix ?? this.receiptPrefix,
      paymentPrefix: paymentPrefix ?? this.paymentPrefix,
      expensePrefix: expensePrefix ?? this.expensePrefix,
      contraPrefix: contraPrefix ?? this.contraPrefix,
      journalPrefix: journalPrefix ?? this.journalPrefix,
      creditNotePrefix: creditNotePrefix ?? this.creditNotePrefix,
      debitNotePrefix: debitNotePrefix ?? this.debitNotePrefix,
      stockAdjustmentPrefix: stockAdjustmentPrefix ?? this.stockAdjustmentPrefix,
      paddingZeros: paddingZeros ?? this.paddingZeros,
    );
  }
}

class SystemAppSettings {
  final CompanySettings company;
  final AccountingSettings accounting;
  final InventorySettings inventory;
  final InvoiceNumberingSettings numbering;

  const SystemAppSettings({
    this.company = const CompanySettings(),
    this.accounting = const AccountingSettings(),
    this.inventory = const InventorySettings(),
    this.numbering = const InvoiceNumberingSettings(),
  });

  factory SystemAppSettings.fromJson(Map<String, dynamic> json) {
    return SystemAppSettings(
      company: json['company'] != null
          ? CompanySettings.fromJson(json['company'] as Map<String, dynamic>)
          : const CompanySettings(),
      accounting: json['accounting'] != null
          ? AccountingSettings.fromJson(json['accounting'] as Map<String, dynamic>)
          : const AccountingSettings(),
      inventory: json['inventory'] != null
          ? InventorySettings.fromJson(json['inventory'] as Map<String, dynamic>)
          : const InventorySettings(),
      numbering: json['numbering'] != null
          ? InvoiceNumberingSettings.fromJson(json['numbering'] as Map<String, dynamic>)
          : const InvoiceNumberingSettings(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'company': company.toJson(),
      'accounting': accounting.toJson(),
      'inventory': inventory.toJson(),
      'numbering': numbering.toJson(),
    };
  }

  SystemAppSettings copyWith({
    CompanySettings? company,
    AccountingSettings? accounting,
    InventorySettings? inventory,
    InvoiceNumberingSettings? numbering,
  }) {
    return SystemAppSettings(
      company: company ?? this.company,
      accounting: accounting ?? this.accounting,
      inventory: inventory ?? this.inventory,
      numbering: numbering ?? this.numbering,
    );
  }
}

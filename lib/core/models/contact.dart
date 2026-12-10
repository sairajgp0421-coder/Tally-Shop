enum ContactType {
  customer,
  supplier,
  both,
}

class RoleChangeValidationResult {
  final bool canChange;
  final int conflictingTransactionCount;
  final String? reason;

  const RoleChangeValidationResult({
    required this.canChange,
    this.conflictingTransactionCount = 0,
    this.reason,
  });
}

class Contact {
  final String id;
  final String companyId;
  final String name;
  final ContactType contactType;
  final String? mobile;
  final String? email;
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;
  final String? gstin;
  final String? pan;
  final double creditLimit;
  final double openingBalance;
  final String openingBalanceType; // 'DR' or 'CR'
  final String? ledgerAccountId;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Contact({
    required this.id,
    required this.companyId,
    required this.name,
    required this.contactType,
    this.mobile,
    this.email,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.gstin,
    this.pan,
    this.creditLimit = 0.0,
    this.openingBalance = 0.0,
    this.openingBalanceType = 'DR',
    this.ledgerAccountId,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCustomer => contactType == ContactType.customer || contactType == ContactType.both;
  bool get isSupplier => contactType == ContactType.supplier || contactType == ContactType.both;
  bool get isBoth => contactType == ContactType.both;

  bool get isEligibleForSales => isCustomer;
  bool get isEligibleForPurchase => isSupplier;
  bool get isEligibleForReceipt => isCustomer;
  bool get isEligibleForPayment => isSupplier;

  bool isEligibleForTransaction(String type) {
    final t = type.toUpperCase().trim();
    if (t == 'SALE' || t == 'SALES' || t == 'CREDIT_NOTE' || t == 'RECEIPT') return isCustomer;
    if (t == 'PURCHASE' || t == 'PURCHASES' || t == 'DEBIT_NOTE' || t == 'PAYMENT') return isSupplier;
    return true;
  }

  bool canSafelyChangeRoleToOld(ContactType newRole) {
    if (contactType == newRole) return true;
    if (newRole == ContactType.both) return true;
    return true;
  }

  RoleChangeValidationResult canSafelyChangeRoleTo(
    ContactType newRole, {
    int salesVoucherCount = 0,
    int purchaseVoucherCount = 0,
  }) {
    if (contactType == newRole || newRole == ContactType.both) {
      return const RoleChangeValidationResult(canChange: true, conflictingTransactionCount: 0);
    }
    if (newRole == ContactType.customer && purchaseVoucherCount > 0) {
      return RoleChangeValidationResult(
        canChange: false,
        conflictingTransactionCount: purchaseVoucherCount,
        reason: 'Cannot switch role to CUSTOMER because $purchaseVoucherCount purchase vouchers exist.',
      );
    }
    if (newRole == ContactType.supplier && salesVoucherCount > 0) {
      return RoleChangeValidationResult(
        canChange: false,
        conflictingTransactionCount: salesVoucherCount,
        reason: 'Cannot switch role to SUPPLIER because $salesVoucherCount sales vouchers exist.',
      );
    }
    return const RoleChangeValidationResult(canChange: true, conflictingTransactionCount: 0);
  }

  String get displayType {
    switch (contactType) {
      case ContactType.customer:
        return 'Customer';
      case ContactType.supplier:
        return 'Supplier';
      case ContactType.both:
        return 'Both (Customer & Supplier)';
    }
  }

  String get formattedAddress {
    final parts = [address, city, state, pincode]
        .where((p) => p != null && p.trim().isNotEmpty)
        .toList();
    return parts.isEmpty ? '—' : parts.join(', ');
  }

  String? get derivedPan {
    if (pan != null && pan!.trim().isNotEmpty) return pan;
    if (gstin != null && gstin!.trim().length == 15) {
      return gstin!.substring(2, 12);
    }
    return null;
  }

  List<String> get eligibleTransactionBadges {
    if (isBoth) {
      return ['Sales', 'Credit Note', 'Receipt', 'Purchase', 'Debit Note', 'Payment'];
    } else if (isCustomer) {
      return ['Sales', 'Credit Note', 'Receipt'];
    } else {
      return ['Purchase', 'Debit Note', 'Payment'];
    }
  }

  Contact copyWith({
    String? id,
    String? companyId,
    String? name,
    ContactType? contactType,
    String? mobile,
    String? email,
    String? address,
    String? city,
    String? state,
    String? pincode,
    String? gstin,
    String? pan,
    double? creditLimit,
    double? openingBalance,
    String? openingBalanceType,
    String? ledgerAccountId,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Contact(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      contactType: contactType ?? this.contactType,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      gstin: gstin ?? this.gstin,
      pan: pan ?? this.pan,
      creditLimit: creditLimit ?? this.creditLimit,
      openingBalance: openingBalance ?? this.openingBalance,
      openingBalanceType: openingBalanceType ?? this.openingBalanceType,
      ledgerAccountId: ledgerAccountId ?? this.ledgerAccountId,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      name: json['name'] as String,
      contactType: _parseType(json['contact_type'] as String),
      mobile: json['mobile'] as String?,
      email: json['email'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      pincode: json['pincode'] as String?,
      gstin: json['gstin'] as String?,
      pan: json['pan'] as String?,
      creditLimit: (json['credit_limit'] as num?)?.toDouble() ?? 0.0,
      openingBalance: (json['opening_balance'] as num?)?.toDouble() ?? 0.0,
      openingBalanceType: json['opening_balance_type'] as String? ?? 'DR',
      ledgerAccountId: json['ledger_account_id'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'name': name,
      'contact_type': contactType.name.toUpperCase(),
      'mobile': mobile,
      'email': email,
      'address': address,
      'city': city,
      'state': state,
      'pincode': pincode,
      'gstin': gstin,
      'pan': pan,
      'credit_limit': creditLimit,
      'opening_balance': openingBalance,
      'opening_balance_type': openingBalanceType,
      'ledger_account_id': ledgerAccountId,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  static ContactType _parseType(String value) {
    switch (value.toUpperCase()) {
      case 'CUSTOMER':
        return ContactType.customer;
      case 'SUPPLIER':
        return ContactType.supplier;
      case 'BOTH':
      default:
        return ContactType.both;
    }
  }
}

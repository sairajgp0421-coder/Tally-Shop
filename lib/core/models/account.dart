class Account {
  final String id;
  final String companyId;
  final String accountGroupId;
  final String name;
  final String? code;
  final String? accountType;
  final double openingBalance;
  final String openingBalanceType; // 'DR' or 'CR'
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Account({
    required this.id,
    required this.companyId,
    required this.accountGroupId,
    required this.name,
    this.code,
    this.accountType,
    this.openingBalance = 0.0,
    this.openingBalanceType = 'DR',
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  Account copyWith({
    String? id,
    String? companyId,
    String? accountGroupId,
    String? name,
    String? code,
    String? accountType,
    double? openingBalance,
    String? openingBalanceType,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Account(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      accountGroupId: accountGroupId ?? this.accountGroupId,
      name: name ?? this.name,
      code: code ?? this.code,
      accountType: accountType ?? this.accountType,
      openingBalance: openingBalance ?? this.openingBalance,
      openingBalanceType: openingBalanceType ?? this.openingBalanceType,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      accountGroupId: json['account_group_id'] as String,
      name: json['name'] as String,
      code: json['code'] as String?,
      accountType: json['account_type'] as String?,
      openingBalance: (json['opening_balance'] as num?)?.toDouble() ?? 0.0,
      openingBalanceType: json['opening_balance_type'] as String? ?? 'DR',
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'account_group_id': accountGroupId,
      'name': name,
      'code': code,
      'account_type': accountType,
      'opening_balance': openingBalance,
      'opening_balance_type': openingBalanceType,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

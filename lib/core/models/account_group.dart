enum AccountNature {
  asset,
  liability,
  equity,
  income,
  expense,
}

class AccountGroup {
  final String id;
  final String companyId;
  final String? parentId;
  final String name;
  final AccountNature nature;
  final bool affectsGrossProfit;
  final int sequenceOrder;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AccountGroup({
    required this.id,
    required this.companyId,
    this.parentId,
    required this.name,
    required this.nature,
    this.affectsGrossProfit = false,
    this.sequenceOrder = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  AccountGroup copyWith({
    String? id,
    String? companyId,
    String? parentId,
    String? name,
    AccountNature? nature,
    bool? affectsGrossProfit,
    int? sequenceOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AccountGroup(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      nature: nature ?? this.nature,
      affectsGrossProfit: affectsGrossProfit ?? this.affectsGrossProfit,
      sequenceOrder: sequenceOrder ?? this.sequenceOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AccountGroup.fromJson(Map<String, dynamic> json) {
    return AccountGroup(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      parentId: json['parent_id'] as String?,
      name: json['name'] as String,
      nature: _parseNature(json['nature'] as String),
      affectsGrossProfit: json['affects_gross_profit'] as bool? ?? false,
      sequenceOrder: json['sequence_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'parent_id': parentId,
      'name': name,
      'nature': nature.name.toUpperCase(),
      'affects_gross_profit': affectsGrossProfit,
      'sequence_order': sequenceOrder,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  static AccountNature _parseNature(String value) {
    switch (value.toUpperCase()) {
      case 'ASSET':
        return AccountNature.asset;
      case 'LIABILITY':
        return AccountNature.liability;
      case 'EQUITY':
        return AccountNature.equity;
      case 'INCOME':
        return AccountNature.income;
      case 'EXPENSE':
      default:
        return AccountNature.expense;
    }
  }
}

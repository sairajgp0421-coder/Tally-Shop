class TaxRate {
  final String id;
  final String companyId;
  final String name;
  final double rate;
  final double cgstRate;
  final double sgstRate;
  final double igstRate;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TaxRate({
    required this.id,
    required this.companyId,
    required this.name,
    required this.rate,
    this.cgstRate = 0.0,
    this.sgstRate = 0.0,
    this.igstRate = 0.0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  TaxRate copyWith({
    String? id,
    String? companyId,
    String? name,
    double? rate,
    double? cgstRate,
    double? sgstRate,
    double? igstRate,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaxRate(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      rate: rate ?? this.rate,
      cgstRate: cgstRate ?? this.cgstRate,
      sgstRate: sgstRate ?? this.sgstRate,
      igstRate: igstRate ?? this.igstRate,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory TaxRate.fromJson(Map<String, dynamic> json) {
    return TaxRate(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      name: json['name'] as String,
      rate: (json['rate'] as num).toDouble(),
      cgstRate: (json['cgst_rate'] as num?)?.toDouble() ?? 0.0,
      sgstRate: (json['sgst_rate'] as num?)?.toDouble() ?? 0.0,
      igstRate: (json['igst_rate'] as num?)?.toDouble() ?? 0.0,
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
      'name': name,
      'rate': rate,
      'cgst_rate': cgstRate,
      'sgst_rate': sgstRate,
      'igst_rate': igstRate,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

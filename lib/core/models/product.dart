class ProductCategory {
  final String id;
  final String companyId;
  final String? parentId;
  final String name;
  final String? description;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ProductCategory({
    required this.id,
    required this.companyId,
    this.parentId,
    required this.name,
    this.description,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  ProductCategory copyWith({
    String? id,
    String? companyId,
    String? parentId,
    String? name,
    String? description,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProductCategory(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      parentId: json['parent_id'] as String?,
      name: json['name'] as String,
      description: json['description'] as String?,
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
      'description': description,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class Unit {
  final String id;
  final String companyId;
  final String name;
  final String uqcCode;
  final int decimalPrecision;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Unit({
    required this.id,
    required this.companyId,
    required this.name,
    required this.uqcCode,
    this.decimalPrecision = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  Unit copyWith({
    String? id,
    String? companyId,
    String? name,
    String? uqcCode,
    int? decimalPrecision,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Unit(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      uqcCode: uqcCode ?? this.uqcCode,
      decimalPrecision: decimalPrecision ?? this.decimalPrecision,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      name: json['name'] as String,
      uqcCode: json['uqc_code'] as String,
      decimalPrecision: (json['decimal_precision'] as num?)?.toInt() ?? 0,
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
      'uqc_code': uqcCode,
      'decimal_precision': decimalPrecision,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class Product {
  final String id;
  final String companyId;
  final String? categoryId;
  final String unitId;
  final String? taxRateId;
  final String name;
  final String? sku;
  final String? hsnCode;
  final double purchasePrice;
  final double sellingPrice;
  final double openingQuantity;
  final double minimumStock;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.companyId,
    this.categoryId,
    required this.unitId,
    this.taxRateId,
    required this.name,
    this.sku,
    this.hsnCode,
    this.purchasePrice = 0.0,
    this.sellingPrice = 0.0,
    this.openingQuantity = 0.0,
    this.minimumStock = 0.0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  Product copyWith({
    String? id,
    String? companyId,
    String? categoryId,
    String? unitId,
    String? taxRateId,
    String? name,
    String? sku,
    String? hsnCode,
    double? purchasePrice,
    double? sellingPrice,
    double? openingQuantity,
    double? minimumStock,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      categoryId: categoryId ?? this.categoryId,
      unitId: unitId ?? this.unitId,
      taxRateId: taxRateId ?? this.taxRateId,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      hsnCode: hsnCode ?? this.hsnCode,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      openingQuantity: openingQuantity ?? this.openingQuantity,
      minimumStock: minimumStock ?? this.minimumStock,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      categoryId: json['category_id'] as String?,
      unitId: json['unit_id'] as String,
      taxRateId: json['tax_rate_id'] as String?,
      name: json['name'] as String,
      sku: json['sku'] as String?,
      hsnCode: json['hsn_code'] as String?,
      purchasePrice: (json['purchase_price'] as num?)?.toDouble() ?? 0.0,
      sellingPrice: (json['selling_price'] as num?)?.toDouble() ?? 0.0,
      openingQuantity: (json['opening_quantity'] as num?)?.toDouble() ?? 0.0,
      minimumStock: (json['minimum_stock'] as num?)?.toDouble() ?? 0.0,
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
      'category_id': categoryId,
      'unit_id': unitId,
      'tax_rate_id': taxRateId,
      'name': name,
      'sku': sku,
      'hsn_code': hsnCode,
      'purchase_price': purchasePrice,
      'selling_price': sellingPrice,
      'opening_quantity': openingQuantity,
      'minimum_stock': minimumStock,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

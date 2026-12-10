class Company {
  final String id;
  final String name;
  final String? legalName;
  final String? tradeName;
  final String? businessName;
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;
  final String? country;
  final String? phone;
  final String? email;
  final String? gstin;
  final String? pan;
  final String status;
  final bool isLocked;
  final DateTime? lockDate;
  final String currency;
  final String currencySymbol;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Company({
    required this.id,
    required this.name,
    this.legalName,
    this.tradeName,
    this.businessName,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.country = 'India',
    this.phone,
    this.email,
    this.gstin,
    this.pan,
    this.status = 'ACTIVE',
    this.isLocked = false,
    this.lockDate,
    this.currency = 'INR',
    this.currencySymbol = '₹',
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayName => tradeName ?? name;
  String get resolvedLegalName => legalName ?? name;

  Company copyWith({
    String? id,
    String? name,
    String? legalName,
    String? tradeName,
    String? businessName,
    String? address,
    String? city,
    String? state,
    String? pincode,
    String? country,
    String? phone,
    String? email,
    String? gstin,
    String? pan,
    String? status,
    bool? isLocked,
    DateTime? lockDate,
    String? currency,
    String? currencySymbol,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Company(
      id: id ?? this.id,
      name: name ?? this.name,
      legalName: legalName ?? this.legalName,
      tradeName: tradeName ?? this.tradeName,
      businessName: businessName ?? this.businessName,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      country: country ?? this.country,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gstin: gstin ?? this.gstin,
      pan: pan ?? this.pan,
      status: status ?? this.status,
      isLocked: isLocked ?? this.isLocked,
      lockDate: lockDate ?? this.lockDate,
      currency: currency ?? this.currency,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: json['id'] as String,
      name: json['name'] as String,
      legalName: json['legal_name'] as String?,
      tradeName: json['trade_name'] as String?,
      businessName: json['business_name'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      pincode: json['pincode'] as String?,
      country: json['country'] as String? ?? 'India',
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      gstin: json['gstin'] as String?,
      pan: json['pan'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      isLocked: json['is_locked'] as bool? ?? false,
      lockDate: json['lock_date'] != null ? DateTime.parse(json['lock_date'] as String) : null,
      currency: json['currency'] as String? ?? 'INR',
      currencySymbol: json['currency_symbol'] as String? ?? '₹',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'legal_name': legalName,
      'trade_name': tradeName,
      'business_name': businessName,
      'address': address,
      'city': city,
      'state': state,
      'pincode': pincode,
      'country': country,
      'phone': phone,
      'email': email,
      'gstin': gstin,
      'pan': pan,
      'status': status,
      'is_locked': isLocked,
      'lock_date': lockDate?.toIso8601String(),
      'currency': currency,
      'currency_symbol': currencySymbol,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

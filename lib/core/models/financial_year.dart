class FinancialYear {
  final String id;
  final String companyId;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;
  final bool isClosed;
  final bool isLocked;
  final DateTime? lockDate;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const FinancialYear({
    required this.id,
    required this.companyId,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.isActive = false,
    this.isClosed = false,
    this.isLocked = false,
    this.lockDate,
    required this.createdAt,
    this.updatedAt,
  });

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String get cycleString {
    final startStr = '${startDate.day.toString().padLeft(2, '0')}-${_months[startDate.month - 1]}-${startDate.year}';
    final endStr = '${endDate.day.toString().padLeft(2, '0')}-${_months[endDate.month - 1]}-${endDate.year}';
    return '$startStr to $endStr';
  }

  bool containsDate(DateTime date) {
    return !date.isBefore(startDate) && !date.isAfter(endDate);
  }

  bool isDateLocked(DateTime date) {
    if (!isLocked || lockDate == null) return false;
    final d = DateTime(date.year, date.month, date.day);
    final l = DateTime(lockDate!.year, lockDate!.month, lockDate!.day);
    return d.isBefore(l) || d.isAtSameMomentAs(l);
  }

  FinancialYear copyWith({
    String? id,
    String? companyId,
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
    bool? isClosed,
    bool? isLocked,
    DateTime? lockDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FinancialYear(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isActive: isActive ?? this.isActive,
      isClosed: isClosed ?? this.isClosed,
      isLocked: isLocked ?? this.isLocked,
      lockDate: lockDate ?? this.lockDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory FinancialYear.fromJson(Map<String, dynamic> json) {
    return FinancialYear(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      name: json['name'] as String,
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      isActive: json['is_active'] as bool? ?? false,
      isClosed: json['is_closed'] as bool? ?? false,
      isLocked: json['is_locked'] as bool? ?? false,
      lockDate: json['lock_date'] != null ? DateTime.parse(json['lock_date'] as String) : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'name': name,
      'start_date': startDate.toIso8601String().split('T').first,
      'end_date': endDate.toIso8601String().split('T').first,
      'is_active': isActive,
      'is_closed': isClosed,
      'is_locked': isLocked,
      'lock_date': lockDate?.toIso8601String().split('T').first,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}

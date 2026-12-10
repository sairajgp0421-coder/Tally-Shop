class AuditLogEntry {
  final String id;
  final String companyId;
  final String? userId;
  final String userName;
  final String module;
  final String action;
  final String entityType;
  final String entityId;
  final String entityReference;
  final Map<String, dynamic>? oldData;
  final Map<String, dynamic>? newData;
  final String? diffSummary;
  final DateTime timestamp;
  final String? ipAddress;

  const AuditLogEntry({
    required this.id,
    required this.companyId,
    this.userId,
    this.userName = 'System Administrator',
    required this.module,
    required this.action,
    required this.entityType,
    required this.entityId,
    this.entityReference = '',
    this.oldData,
    this.newData,
    this.diffSummary,
    required this.timestamp,
    this.ipAddress,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    return AuditLogEntry(
      id: json['id'] as String? ?? '',
      companyId: json['company_id'] as String? ?? '',
      userId: json['user_id'] as String?,
      userName: json['user_name'] as String? ?? 'Admin',
      module: json['module'] as String? ?? 'General',
      action: json['action'] as String? ?? 'ACTION',
      entityType: json['table_name'] as String? ?? json['entity_type'] as String? ?? 'Record',
      entityId: json['record_id'] as String? ?? json['entity_id'] as String? ?? '',
      entityReference: json['entity_reference'] as String? ?? '',
      oldData: json['old_data'] as Map<String, dynamic>?,
      newData: json['new_data'] as Map<String, dynamic>?,
      diffSummary: json['diff_summary'] as String?,
      timestamp: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      ipAddress: json['ip_address'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'user_id': userId,
      'user_name': userName,
      'module': module,
      'action': action,
      'table_name': entityType,
      'record_id': entityId,
      'entity_reference': entityReference,
      'old_data': oldData,
      'new_data': newData,
      'diff_summary': diffSummary,
      'created_at': timestamp.toIso8601String(),
      'ip_address': ipAddress,
    };
  }
}

class AuditFilterParams {
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String? module;
  final String? action;
  final String? userName;
  final String? searchQuery;

  const AuditFilterParams({
    this.dateFrom,
    this.dateTo,
    this.module,
    this.action,
    this.userName,
    this.searchQuery,
  });

  AuditFilterParams copyWith({
    DateTime? dateFrom,
    DateTime? dateTo,
    String? module,
    String? action,
    String? userName,
    String? searchQuery,
  }) {
    return AuditFilterParams(
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      module: module ?? this.module,
      action: action ?? this.action,
      userName: userName ?? this.userName,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

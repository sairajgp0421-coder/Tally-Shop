class AuditLog {
  final String id;
  final String? companyId;
  final String? userId;
  final String action;
  final String tableName;
  final String recordId;
  final Map<String, dynamic>? oldData;
  final Map<String, dynamic>? newData;
  final String? ipAddress;
  final DateTime createdAt;

  const AuditLog({
    required this.id,
    this.companyId,
    this.userId,
    required this.action,
    required this.tableName,
    required this.recordId,
    this.oldData,
    this.newData,
    this.ipAddress,
    required this.createdAt,
  });

  factory AuditLog.fromJson(Map<String, dynamic> json) {
    return AuditLog(
      id: json['id'] as String,
      companyId: json['company_id'] as String?,
      userId: json['user_id'] as String?,
      action: json['action'] as String,
      tableName: json['table_name'] as String,
      recordId: json['record_id'] as String,
      oldData: json['old_data'] as Map<String, dynamic>?,
      newData: json['new_data'] as Map<String, dynamic>?,
      ipAddress: json['ip_address'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'user_id': userId,
      'action': action,
      'table_name': tableName,
      'record_id': recordId,
      'old_data': oldData,
      'new_data': newData,
      'ip_address': ipAddress,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class BackupMetadata {
  final String id;
  final String backupNumber;
  final String backupType; // 'FULL', 'SAFETY_PRE_RESTORE'
  final String dataVersion;
  final Map<String, int> recordCounts;
  final String checksum;
  final int fileSizeBytes;
  final String status; // 'IN_PROGRESS', 'SUCCESS', 'FAILED'
  final String? errorMessage;
  final String createdBy;
  final DateTime createdAt;

  const BackupMetadata({
    required this.id,
    required this.backupNumber,
    this.backupType = 'FULL',
    this.dataVersion = 'v1.0',
    this.recordCounts = const {},
    required this.checksum,
    this.fileSizeBytes = 0,
    this.status = 'SUCCESS',
    this.errorMessage,
    required this.createdBy,
    required this.createdAt,
  });

  factory BackupMetadata.fromJson(Map<String, dynamic> json) {
    return BackupMetadata(
      id: json['id'] as String? ?? '',
      backupNumber: json['backup_number'] as String? ?? '',
      backupType: json['backup_type'] as String? ?? 'FULL',
      dataVersion: json['data_version'] as String? ?? 'v1.0',
      recordCounts: (json['record_counts'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          ) ??
          {},
      checksum: json['checksum'] as String? ?? '',
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'SUCCESS',
      errorMessage: json['error_message'] as String?,
      createdBy: json['created_by_name'] as String? ?? json['created_by'] as String? ?? 'Admin',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'backup_number': backupNumber,
      'backup_type': backupType,
      'data_version': dataVersion,
      'record_counts': recordCounts,
      'checksum': checksum,
      'file_size_bytes': fileSizeBytes,
      'status': status,
      'error_message': errorMessage,
      'created_by_name': createdBy,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class BackupPackage {
  final BackupMetadata metadata;
  final Map<String, dynamic> data;

  const BackupPackage({
    required this.metadata,
    required this.data,
  });

  factory BackupPackage.fromJson(Map<String, dynamic> json) {
    return BackupPackage(
      metadata: BackupMetadata.fromJson(json['metadata'] as Map<String, dynamic>),
      data: json['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'metadata': metadata.toJson(),
      'data': data,
    };
  }
}

class SystemHealthReport {
  final bool isHealthy;
  final String databaseStatus; // 'CONNECTED', 'OFFLINE_LOCAL'
  final String authStatus;     // 'HEALTHY', 'DEGRADED'
  final String rlsStatus;      // 'ACTIVE', 'ENFORCED'
  final int totalVouchers;
  final int totalAccounts;
  final int totalProducts;
  final int totalContacts;
  final int unbalancedVouchers;
  final int orphanRecords;
  final int duplicateVouchers;
  final DateTime checkedAt;
  final BackupMetadata? lastBackup;

  const SystemHealthReport({
    required this.isHealthy,
    this.databaseStatus = 'CONNECTED',
    this.authStatus = 'HEALTHY',
    this.rlsStatus = 'ACTIVE',
    this.totalVouchers = 0,
    this.totalAccounts = 0,
    this.totalProducts = 0,
    this.totalContacts = 0,
    this.unbalancedVouchers = 0,
    this.orphanRecords = 0,
    this.duplicateVouchers = 0,
    required this.checkedAt,
    this.lastBackup,
  });
}

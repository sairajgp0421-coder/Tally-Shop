enum MigrationEntityType {
  products('Products', 'Import inventory catalog with rates, GST, and opening quantities'),
  categories('Categories', 'Import product categories and taxonomy'),
  customers('Customers', 'Import customer party records with credit terms and GSTIN'),
  suppliers('Suppliers', 'Import supplier vendor records with credit terms'),
  accounts('Accounts', 'Import custom chart of accounts ledgers'),
  openingBalances('Opening Balances', 'Set initial double-entry financial ledger balances'),
  openingStock('Opening Stock', 'Import starting warehouse stock quantities and cost valuation');

  final String displayName;
  final String description;
  const MigrationEntityType(this.displayName, this.description);
}

class FieldDefinition {
  final String key;
  final String label;
  final bool required;
  final String dataType; // 'string', 'number', 'boolean', 'date'
  final String example;
  final List<String> aliases;

  const FieldDefinition({
    required this.key,
    required this.label,
    this.required = false,
    this.dataType = 'string',
    required this.example,
    this.aliases = const [],
  });
}

class ColumnMapping {
  final int sourceColumnIndex;
  final String sourceColumnName;
  final String? targetFieldKey;

  const ColumnMapping({
    required this.sourceColumnIndex,
    required this.sourceColumnName,
    this.targetFieldKey,
  });

  ColumnMapping copyWith({
    int? sourceColumnIndex,
    String? sourceColumnName,
    String? targetFieldKey,
  }) {
    return ColumnMapping(
      sourceColumnIndex: sourceColumnIndex ?? this.sourceColumnIndex,
      sourceColumnName: sourceColumnName ?? this.sourceColumnName,
      targetFieldKey: targetFieldKey ?? this.targetFieldKey,
    );
  }
}

enum ValidationSeverity { error, warning }

class ValidationIssue {
  final ValidationSeverity severity;
  final int rowIndex; // 1-based display row
  final String fieldKey;
  final String message;

  const ValidationIssue({
    required this.severity,
    required this.rowIndex,
    required this.fieldKey,
    required this.message,
  });
}

class ImportPreviewReport {
  final MigrationEntityType entityType;
  final int totalRows;
  final int validRows;
  final int invalidRows;
  final int duplicateRows;
  final List<ValidationIssue> issues;
  final List<Map<String, dynamic>> parsedRecords;
  final List<String> headers;

  const ImportPreviewReport({
    required this.entityType,
    required this.totalRows,
    required this.validRows,
    required this.invalidRows,
    required this.duplicateRows,
    required this.issues,
    required this.parsedRecords,
    required this.headers,
  });

  bool get hasErrors =>
      invalidRows > 0 || issues.any((i) => i.severity == ValidationSeverity.error);
  bool get canImport => validRows > 0 && !hasErrors;
}

class ImportCommitResult {
  final String importId;
  final MigrationEntityType entityType;
  final int totalProcessed;
  final int recordsCommitted;
  final int recordsSkipped;
  final DateTime timestamp;
  final String status; // 'COMMITTED', 'REJECTED', 'PARTIAL'
  final String summaryMessage;

  const ImportCommitResult({
    required this.importId,
    required this.entityType,
    required this.totalProcessed,
    required this.recordsCommitted,
    required this.recordsSkipped,
    required this.timestamp,
    required this.status,
    required this.summaryMessage,
  });
}

enum ReconciliationStatus { matched, discrepancy }

class ReconciliationItem {
  final String area; // Cash, Bank, Receivables, Payables, Stock Value, Capital
  final double oldValue;
  final double newValue;
  final String unit;
  final String notes;

  const ReconciliationItem({
    required this.area,
    required this.oldValue,
    required this.newValue,
    this.unit = '₹',
    this.notes = '',
  });

  double get difference => newValue - oldValue;
  bool get isBalanced => difference.abs() < 0.01;
  ReconciliationStatus get status =>
      isBalanced ? ReconciliationStatus.matched : ReconciliationStatus.discrepancy;
}

class GoLiveChecklistItem {
  final String id;
  final String title;
  final String description;
  final bool isCompleted;
  final bool isMandatory;

  const GoLiveChecklistItem({
    required this.id,
    required this.title,
    required this.description,
    this.isCompleted = false,
    this.isMandatory = true,
  });

  GoLiveChecklistItem copyWith({bool? isCompleted}) {
    return GoLiveChecklistItem(
      id: id,
      title: title,
      description: description,
      isCompleted: isCompleted ?? this.isCompleted,
      isMandatory: isMandatory,
    );
  }
}

class GoLiveCutoverPlan {
  final DateTime targetGoLiveDate;
  final List<GoLiveChecklistItem> checklist;
  final String? lastBackupId;
  final DateTime? lastBackupTime;
  final bool isCutoverReady;
  final String notes;

  const GoLiveCutoverPlan({
    required this.targetGoLiveDate,
    required this.checklist,
    this.lastBackupId,
    this.lastBackupTime,
    required this.isCutoverReady,
    this.notes = '',
  });

  GoLiveCutoverPlan copyWith({
    DateTime? targetGoLiveDate,
    List<GoLiveChecklistItem>? checklist,
    String? lastBackupId,
    DateTime? lastBackupTime,
    bool? isCutoverReady,
    String? notes,
  }) {
    return GoLiveCutoverPlan(
      targetGoLiveDate: targetGoLiveDate ?? this.targetGoLiveDate,
      checklist: checklist ?? this.checklist,
      lastBackupId: lastBackupId ?? this.lastBackupId,
      lastBackupTime: lastBackupTime ?? this.lastBackupTime,
      isCutoverReady: isCutoverReady ?? this.isCutoverReady,
      notes: notes ?? this.notes,
    );
  }
}

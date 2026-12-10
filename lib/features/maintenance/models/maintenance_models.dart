enum ErrorSeverity { info, warning, error, critical }

class AppErrorLogEntry {
  final String id;
  final DateTime timestamp;
  final String module;
  final String errorType;
  final String message;
  final String? stackTraceSnippet;
  final ErrorSeverity severity;
  final bool isResolved;

  const AppErrorLogEntry({
    required this.id,
    required this.timestamp,
    required this.module,
    required this.errorType,
    required this.message,
    this.stackTraceSnippet,
    this.severity = ErrorSeverity.error,
    this.isResolved = false,
  });

  AppErrorLogEntry copyWith({bool? isResolved}) {
    return AppErrorLogEntry(
      id: id,
      timestamp: timestamp,
      module: module,
      errorType: errorType,
      message: message,
      stackTraceSnippet: stackTraceSnippet,
      severity: severity,
      isResolved: isResolved ?? this.isResolved,
    );
  }
}

enum AnomalyType {
  negativeStock('Negative Inventory Stock', 'Physical or recorded quantity is below zero'),
  unbalancedVoucher('Unbalanced Double-Entry Voucher', 'Debit does not equal credit'),
  duplicateVoucher('Duplicate Voucher Sequence', 'Multiple documents share identical numbers'),
  missingReference('Missing Contact/Ledger Reference', 'Transaction references non-existent entity'),
  abnormalAdjustment('Abnormally Large Stock Adjustment', 'Inventory variance exceeds safety threshold');

  final String title;
  final String description;
  const AnomalyType(this.title, this.description);
}

enum AnomalySeverity { low, medium, high, critical }

class BusinessAnomaly {
  final String id;
  final AnomalyType type;
  final AnomalySeverity severity;
  final String message;
  final String entityReference;
  final DateTime detectedAt;
  final String suggestedAction;

  const BusinessAnomaly({
    required this.id,
    required this.type,
    required this.severity,
    required this.message,
    required this.entityReference,
    required this.detectedAt,
    required this.suggestedAction,
  });
}

class AccountingHealthReport {
  final bool isTrialBalanceBalanced;
  final double totalDebit;
  final double totalCredit;
  final double discrepancy;
  final bool isLedgerConsistent;
  final bool isCashBalanced;
  final int totalVouchersAudited;
  final DateTime auditedAt;

  const AccountingHealthReport({
    required this.isTrialBalanceBalanced,
    required this.totalDebit,
    required this.totalCredit,
    required this.discrepancy,
    required this.isLedgerConsistent,
    required this.isCashBalanced,
    required this.totalVouchersAudited,
    required this.auditedAt,
  });

  bool get isHealthy => isTrialBalanceBalanced && isLedgerConsistent && isCashBalanced;
}

class InventoryHealthReport {
  final bool stockLedgerConsistent;
  final int negativeStockCount;
  final List<String> negativeStockProductNames;
  final int orphanMovementsCount;
  final double totalInventoryValuation;
  final int totalProductsAudited;
  final DateTime auditedAt;

  const InventoryHealthReport({
    required this.stockLedgerConsistent,
    required this.negativeStockCount,
    required this.negativeStockProductNames,
    required this.orphanMovementsCount,
    required this.totalInventoryValuation,
    required this.totalProductsAudited,
    required this.auditedAt,
  });

  bool get isHealthy => stockLedgerConsistent && negativeStockCount == 0 && orphanMovementsCount == 0;
}

class BackupHealthReport {
  final String? lastBackupNumber;
  final DateTime? lastBackupTime;
  final int lastBackupSizeBytes;
  final int ageHours;
  final bool isOverdue;
  final int totalBackupsArchived;
  final String statusMessage;

  const BackupHealthReport({
    this.lastBackupNumber,
    this.lastBackupTime,
    this.lastBackupSizeBytes = 0,
    required this.ageHours,
    required this.isOverdue,
    required this.totalBackupsArchived,
    required this.statusMessage,
  });

  bool get isHealthy => !isOverdue && lastBackupNumber != null;
}

enum CheckStatus { pass, warn, fail }

class AuditCheckItem {
  final String code;
  final String name;
  final CheckStatus status;
  final String message;

  const AuditCheckItem({
    required this.code,
    required this.name,
    required this.status,
    required this.message,
  });
}

class ComprehensiveAccountingAudit {
  final CheckStatus overallStatus;
  final List<String> discrepancies;
  final bool isDoubleEntryBalanced;
  final bool isTrialBalanceBalanced;
  final bool isPurchaseReconciled;
  final bool isSalesReconciled;
  final bool isPaymentReconciled;
  final bool isReceiptReconciled;
  final bool isOutstandingReconciled;
  final bool isPartyLedgerReconciled;
  final bool isInventoryReconciled;
  final bool isPnlAndBalanceSheetReconciled;
  final bool isDuplicateFree;
  final bool isBusinessIsolated;
  final List<AuditCheckItem> checks;
  final DateTime auditedAt;

  const ComprehensiveAccountingAudit({
    required this.overallStatus,
    required this.discrepancies,
    required this.isDoubleEntryBalanced,
    required this.isTrialBalanceBalanced,
    required this.isPurchaseReconciled,
    required this.isSalesReconciled,
    required this.isPaymentReconciled,
    required this.isReceiptReconciled,
    required this.isOutstandingReconciled,
    required this.isPartyLedgerReconciled,
    required this.isInventoryReconciled,
    required this.isPnlAndBalanceSheetReconciled,
    required this.isDuplicateFree,
    required this.isBusinessIsolated,
    required this.checks,
    required this.auditedAt,
  });
}

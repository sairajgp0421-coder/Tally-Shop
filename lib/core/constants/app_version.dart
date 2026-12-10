class ReleaseNoteItem {
  final String version;
  final String releaseDate;
  final String releaseTag;
  final List<String> added;
  final List<String> improved;
  final List<String> fixed;
  final List<String> security;

  const ReleaseNoteItem({
    required this.version,
    required this.releaseDate,
    required this.releaseTag,
    this.added = const [],
    this.improved = const [],
    this.fixed = const [],
    this.security = const [],
  });
}

class AppVersionInfo {
  static const String appName = 'Tally Shop';
  static const String version = '1.0.0';
  static const int buildNumber = 1;
  static const String releaseTag = 'v1.0.0';
  static const String releaseDate = '05-Sep-2026';
  static const String channel = 'production';
  static const String license = 'Proprietary Private Commercial';
  static const String schemaVersion = 'v1.0.9';

  static const List<ReleaseNoteItem> releaseHistory = [
    ReleaseNoteItem(
      version: '1.0.0',
      releaseDate: '05-Sep-2026',
      releaseTag: 'v1.0.0',
      added: [
        'Complete double-entry accounting engine with Day Book, Cash Book, Bank Book, Trial Balance, P&L, Balance Sheet',
        'Real-time inventory engine with automated stock movements, valuation, and min-stock alerts',
        'Multi-voucher posting subsystem (Sales, Purchases, Payments, Receipts, Contra, Journal, Expenses)',
        'Indian GST engine supporting CGST, SGST, IGST, HSN/SAC codes, and print-ready Tax Invoices',
        'Executive Dashboard with KPI metric cards, liquidity meters, and quick action launchers',
        'PDF & Print subsystem generating vector documents directly in memory',
        'Immutable audit trail with before/after JSON delta diffing and PostgreSQL mutation prevention',
        'Cryptographic SHA-256 backup creation, restore, and automated safety snapshots',
        'Controlled Excel/CSV data migration wizard with auto-column mapping and double-entry equilibrium validation',
        'Continuous maintenance, business anomaly monitoring, and system diagnostics hub',
      ],
      improved: [
        'Optimized keyboard-driven navigation (F8 Sales, F9 Purchase, F6 Receipt, F5 Payment, F4 Contra)',
        'Zero-latency local caching with offline fallback handlers',
        'Vector font asset tree-shaking reducing binary footprint by over 98%',
      ],
      fixed: [
        'Resolved double-entry initial trial balance equity balancing',
        'Eliminated all Flutter framework deprecations and lint warnings',
      ],
      security: [
        'Row-Level Security (RLS) enforcing multi-tenant company isolation',
        'Role-Based Access Control (RBAC) restricting Staff from Accounting, GST, Settings, and Migration',
        'Cryptographic SHA-256 tamper rejection for database backup archives',
      ],
    ),
  ];
}

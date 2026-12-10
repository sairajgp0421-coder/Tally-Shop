import 'package:flutter/material.dart';
import '../core/widgets/placeholder_module_page.dart';
import '../features/auth/domain/user_profile.dart';
import '../features/auth/presentation/access_denied_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/masters/presentation/account_groups_page.dart';
import '../features/masters/presentation/accounts_page.dart';
import '../features/masters/presentation/categories_page.dart';
import '../features/masters/presentation/customers_page.dart';
import '../features/masters/presentation/masters_hub_page.dart';
import '../features/masters/presentation/parties_page.dart';
import '../features/masters/presentation/products_page.dart';
import '../features/masters/presentation/suppliers_page.dart';
import '../features/masters/presentation/tax_rates_page.dart';
import '../features/masters/presentation/units_page.dart';
import '../core/constants/voucher_types.dart';
import '../features/transactions/presentation/day_book_page.dart';
import '../features/transactions/presentation/transactions_hub_page.dart';
import '../features/transactions/presentation/voucher_entry_page.dart';
import '../features/inventory/presentation/inventory_hub_page.dart';
import '../features/inventory/presentation/stock_ledger_page.dart';
import '../features/inventory/presentation/stock_reports_page.dart';
import '../features/accounting/presentation/trial_balance_page.dart';
import '../features/accounting/presentation/profit_loss_page.dart';
import '../features/accounting/presentation/balance_sheet_page.dart';
import '../features/accounting/presentation/general_ledger_page.dart';
import '../features/accounting/presentation/cash_book_page.dart';
import '../features/accounting/presentation/bank_book_page.dart';
import '../features/accounting/presentation/party_ledger_page.dart';
import '../features/accounting/presentation/purchase_register_page.dart';
import '../features/accounting/presentation/sales_register_page.dart';
import '../features/accounting/presentation/accounting_reconciliation_page.dart';
import '../features/reports/presentation/reports_hub_page.dart';
import '../features/reports/presentation/outstanding_hub_page.dart';
import '../features/settings/presentation/settings_view.dart';
import '../features/migration/presentation/data_migration_hub_page.dart';
import '../features/maintenance/presentation/maintenance_dashboard_page.dart';

/// Centralized Router with Role Guard & Authentication Enforcement
class AppRouter {
  static const String initialRoute = '/dashboard';

  static Widget getPageForRoute(
    String route, {
    UserProfile? currentUser,
    ValueChanged<String>? onNavigate,
    VoidCallback? onLoginSuccess,
  }) {
    // 1. Unauthenticated Route Guard
    if (currentUser == null) {
      return LoginPage(
        onLoginSuccess: () {
          onLoginSuccess?.call();
          onNavigate?.call('/dashboard');
        },
      );
    }

    // 2. Role-Based Authorization Guard
    if (!currentUser.canAccessRoute(route)) {
      return AccessDeniedPage(
        attemptedRoute: route,
        userRole: currentUser.role.displayName,
        onReturnToDashboard: () => onNavigate?.call('/dashboard'),
      );
    }

    // 3. Authorized Page Routing
    switch (route) {
      case '/':
      case '/dashboard':
        return DashboardPage(onNavigate: onNavigate);

      // --- Transactions Routes ---
      case '/transactions':
        return TransactionsHubPage(onNavigate: onNavigate);
      case '/transactions/sales':
        return VoucherEntryPage(
          initialType: VoucherType.sale,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/purchase':
        return VoucherEntryPage(
          initialType: VoucherType.purchase,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/receipt':
        return VoucherEntryPage(
          initialType: VoucherType.receipt,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/payment':
        return VoucherEntryPage(
          initialType: VoucherType.payment,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/expense':
        return VoucherEntryPage(
          initialType: VoucherType.expense,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/contra':
        return VoucherEntryPage(
          initialType: VoucherType.contra,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/journal':
        return VoucherEntryPage(
          initialType: VoucherType.journal,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/credit-note':
        return VoucherEntryPage(
          initialType: VoucherType.creditNote,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );
      case '/transactions/debit-note':
        return VoucherEntryPage(
          initialType: VoucherType.debitNote,
          onVoucherPosted: () => onNavigate?.call('/transactions'),
        );

      // --- Masters Routes ---
      case '/masters':
        return MastersHubPage(onNavigate: onNavigate);
      case '/masters/products':
        return const ProductsPage();
      case '/masters/categories':
        return const CategoriesPage();
      case '/masters/units':
        return const UnitsPage();
      case '/masters/customers':
        return const CustomersPage();
      case '/masters/suppliers':
        return const SuppliersPage();
      case '/masters/parties':
        return const PartiesPage();
      case '/masters/accounts':
        return const AccountsPage();
      case '/masters/account-groups':
        return const AccountGroupsPage();
      case '/masters/tax-rates':
        return const TaxRatesPage();

      // --- Inventory Routes (Phase 6) ---
      case '/inventory':
        return InventoryHubPage(onNavigate: onNavigate);
      case '/inventory/ledger':
        return const StockLedgerPage();
      case '/inventory/reports':
      case '/inventory/adjustments':
        return const StockReportsPage();

      // --- Accounting Routes ---
      case '/accounting':
      case '/accounting/day-book':
        return DayBookPage(onNavigate: onNavigate);
      case '/accounting/purchase-register':
      case '/purchase-register':
        return PurchaseRegisterPage(onNavigate: onNavigate);
      case '/accounting/sales-register':
      case '/sales-register':
        return SalesRegisterPage(onNavigate: onNavigate);
      case '/accounting/outstanding':
      case '/outstanding':
      case '/reports/outstanding':
        return OutstandingHubPage(onNavigate: onNavigate);
      case '/accounting/ledger':
        return const GeneralLedgerPage();
      case '/accounting/party-ledger':
      case '/party-ledger':
        return PartyLedgerPage(onNavigate: onNavigate);
      case '/accounting/cash-book':
        return const CashBookPage();
      case '/accounting/bank-book':
        return const BankBookPage();
      case '/accounting/trial-balance':
        return const TrialBalancePage();
      case '/accounting/profit-loss':
        return const ProfitLossPage();
      case '/accounting/balance-sheet':
        return const BalanceSheetPage();
      case '/accounting/reconciliation':
      case '/accounting/integrity':
        return AccountingReconciliationPage(onNavigate: onNavigate);

      // --- GST Route ---
      case '/gst':
        return const PlaceholderModulePage(
          title: 'GST Compliance & Returns',
          targetPhase: 'Phase 8 (GST & Compliance Engine)',
          description:
              'GSTR-1, GSTR-3B summaries, HSN summary, and automated tax liability calculations from sales & purchases.',
          icon: Icons.assessment_outlined,
          breadcrumbs: ['Home', 'GST Compliance'],
        );

      // --- Reports Route ---
      case '/reports':
        return const ReportsHubPage();

      // --- Settings Route ---
      case '/settings':
        return const SettingsView();

      // --- Data Migration & Go-Live Hub ---
      case '/migration':
        return const DataMigrationHubPage();

      // --- Continuous Maintenance & Monitoring Hub ---
      case '/maintenance':
        return const MaintenanceDashboardPage();

      default:
        return Center(
          child: Text('Route not found: $route', style: const TextStyle(fontSize: 14)),
        );
    }
  }
}

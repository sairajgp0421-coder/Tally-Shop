import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/account.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/product.dart';
import 'package:tally_shop/core/models/report_models.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/reports/data/reports_repository.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository masterRepo;
  late SupabaseInventoryRepository inventoryRepo;
  late SupabaseVoucherRepository voucherRepo;
  late SupabaseReportsRepository reportsRepo;

  const companyId = '00000000-0000-0000-0000-000000000001';
  const otherCompanyId = '00000000-0000-0000-0000-000000000099';
  const fyId = '00000000-0000-0000-0000-000000000010';

  // Standard pre-seeded IDs from Master Repository
  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const capitalAccountId = '00000000-0000-0000-0000-000000000200';
  const salesAccountId = '00000000-0000-0000-0000-000000000202';
  const purchaseAccountId = '00000000-0000-0000-0000-000000000203';

  // Specific Test IDs
  const expenseAccountId = '00000000-0000-0000-0000-000000000299';
  const customerContactId = '00000000-0000-0000-0000-000000000102';
  const customerLedgerId = '00000000-0000-0000-0000-000000000302';

  const supplierContactId = '00000000-0000-0000-0000-000000000101';
  const supplierLedgerId = '00000000-0000-0000-0000-000000000301';

  const testProductId = '00000000-0000-0000-0000-000000000501';

  setUp(() async {
    masterRepo = SupabaseMasterRepository(seedSampleData: false);
    inventoryRepo = SupabaseInventoryRepository();
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
      seedSampleData: false,
    );
    reportsRepo = SupabaseReportsRepository(
      voucherRepository: voucherRepo,
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );

    // Ensure balanced baseline: Cash 50,000 DR = Capital 50,000 CR
    await masterRepo.saveAccount(Account(
      id: cashAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000112',
      code: 'CASH',
      name: 'Cash',
      openingBalance: 50000.0,
      openingBalanceType: 'DR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveAccount(Account(
      id: capitalAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000103',
      code: 'CAPITAL',
      name: 'Owner Capital',
      openingBalance: 50000.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // Expense Account
    await masterRepo.saveAccount(Account(
      id: expenseAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000151',
      code: 'RENT',
      name: 'Office Rent Expense',
      openingBalance: 0.0,
      openingBalanceType: 'DR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // Customer Party & Ledger
    await masterRepo.saveAccount(Account(
      id: customerLedgerId,
      companyId: companyId,
      accountGroupId: SupabaseMasterRepository.sundryDebtorsGroupId,
      code: 'CUST-001',
      name: 'Radha Traders (Debtor)',
      openingBalance: 0.0,
      openingBalanceType: 'DR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveContact(Contact(
      id: customerContactId,
      companyId: companyId,
      name: 'Radha Traders',
      contactType: ContactType.customer,
      ledgerAccountId: customerLedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // Supplier Party & Ledger
    await masterRepo.saveAccount(Account(
      id: supplierLedgerId,
      companyId: companyId,
      accountGroupId: SupabaseMasterRepository.sundryCreditorsGroupId,
      code: 'SUPP-001',
      name: 'Vikas Wholesalers (Creditor)',
      openingBalance: 0.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveContact(Contact(
      id: supplierContactId,
      companyId: companyId,
      name: 'Vikas Wholesalers',
      contactType: ContactType.supplier,
      ledgerAccountId: supplierLedgerId,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // Product
    await masterRepo.saveProduct(Product(
      id: testProductId,
      companyId: companyId,
      unitId: '00000000-0000-0000-0000-000000000401',
      name: 'Premium Basmati Rice 25kg',
      sku: 'RICE-25',
      purchasePrice: 1500.0,
      sellingPrice: 2000.0,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));
  });

  group('A11.1 — Trial Balance & Double-Entry Mathematical Equality', () {
    test('Initial balanced baseline: Total Closing Debit == Total Closing Credit', () async {
      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final tb = await reportsRepo.getTrialBalance(filter);
      expect(tb.rows.isNotEmpty, isTrue);
      expect(tb.isBalanced, isTrue);
      expect(tb.totalClosingDebit, tb.totalClosingCredit);
      expect(tb.totalClosingDebit, 50000.0);
    });

    test('After Purchase, Sales, Payment and Receipt: Debit == Credit remains strictly balanced', () async {
      // 1. Post Purchase Bill: ₹30,000 from Vikas Wholesalers
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 5, 10),
        contactId: supplierContactId,
        totalAmount: 30000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 20.0,
            unitRate: 1500.0,
            totalAmount: 30000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 30000.0),
        ],
      ));

      // 2. Post Sales Invoice: ₹40,000 to Radha Traders
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 6, 15),
        contactId: customerContactId,
        totalAmount: 40000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 20.0,
            unitRate: 2000.0,
            totalAmount: 40000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 40000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 40000.0),
        ],
      ));

      // 3. Post Receipt: Customer pays ₹25,000 via Cash
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 7, 1),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 25000.0),
        ],
      ));

      // 4. Post Payment: Pay supplier ₹20,000 via Cash
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 7, 10),
        contactId: supplierContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 20000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // Verify Trial Balance
      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final tb = await reportsRepo.getTrialBalance(filter);
      expect(tb.isBalanced, isTrue);
      expect(tb.totalClosingDebit, tb.totalClosingCredit);
      expect(tb.totalPeriodDebit, tb.totalPeriodCredit);

      // Verify specific closing balances
      final cashRow = tb.rows.firstWhere((r) => r.accountId == cashAccountId);
      // Cash: 50,000 + 25,000 - 20,000 = 55,000 Dr
      expect(cashRow.closingDebit, 55000.0);

      final customerRow = tb.rows.firstWhere((r) => r.accountId == customerLedgerId);
      // Customer: 40,000 - 25,000 = 15,000 Dr
      expect(customerRow.closingDebit, 15000.0);

      final supplierRow = tb.rows.firstWhere((r) => r.accountId == supplierLedgerId);
      // Supplier: 30,000 - 20,000 = 10,000 Cr
      expect(supplierRow.closingCredit, 10000.0);

      final salesRow = tb.rows.firstWhere((r) => r.accountId == salesAccountId);
      expect(salesRow.closingCredit, 40000.0);

      final purchaseRow = tb.rows.firstWhere((r) => r.accountId == purchaseAccountId);
      expect(purchaseRow.closingDebit, 30000.0);
    });

    test('Date range filtering preserves prior opening balances without resetting', () async {
      // Transaction in May 2026
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 5, 1),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 10000.0),
        ],
      ));

      // Query from June 1, 2026 to June 30, 2026
      final juneFilter = ReportFilterParams(
        dateFrom: DateTime(2026, 6, 1),
        dateTo: DateTime(2026, 6, 30),
      );

      final tb = await reportsRepo.getTrialBalance(juneFilter);
      final cashRow = tb.rows.firstWhere((r) => r.accountId == cashAccountId);

      // Cash opening on June 1 includes the May receipt: 50,000 + 10,000 = 60,000 Dr
      expect(cashRow.openingDebit, 60000.0);
      expect(cashRow.periodDebit, 0.0);
      expect(cashRow.closingDebit, 60000.0);
      expect(tb.isBalanced, isTrue);
    });
  });

  group('A11.2 — Profit & Loss Statement & Inventory COGS', () {
    test('Calculates sales revenue, purchases, direct/indirect expenses, and net profit', () async {
      // 1. Sales: ₹50,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 1),
        contactId: customerContactId,
        totalAmount: 50000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 25.0,
            unitRate: 2000.0,
            totalAmount: 50000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 50000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 50000.0),
        ],
      ));

      // 2. Purchases: ₹30,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 5, 5),
        contactId: supplierContactId,
        totalAmount: 30000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 20.0,
            unitRate: 1500.0,
            totalAmount: 30000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 30000.0),
        ],
      ));

      // 3. Operating Expense: Rent ₹5,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'EXPENSE',
        voucherDate: DateTime(2026, 5, 20),
        narration: 'Rent Paid to Landlord Sharma',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: expenseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final pnl = await reportsRepo.getProfitAndLoss(filter);

      expect(pnl.sales, 50000.0);
      expect(pnl.purchases, 30000.0);
      expect(pnl.indirectExpenses, 5000.0);
      expect(pnl.grossProfit, greaterThan(0));
      expect(pnl.netProfit, greaterThan(0));
    });

    test('Empty period returns 0 with no errors', () async {
      final emptyFilter = ReportFilterParams(
        dateFrom: DateTime(2028, 1, 1),
        dateTo: DateTime(2028, 1, 31),
      );

      final pnl = await reportsRepo.getProfitAndLoss(emptyFilter);
      expect(pnl.sales, 0.0);
      expect(pnl.purchases, 0.0);
      expect(pnl.netProfit, 0.0);
    });
  });

  group('A11.3 — Balance Sheet & P&L Linkage', () {
    test('Fundamental Equation: Assets == Liabilities + Equity holds', () async {
      // Add a Sale to create receivables and revenue
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 6, 1),
        contactId: customerContactId,
        totalAmount: 20000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 10.0,
            unitRate: 2000.0,
            totalAmount: 20000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 20000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2026, 6, 30),
      );

      final bs = await reportsRepo.getBalanceSheet(filter);

      expect(bs.isBalanced, isTrue);
      expect(bs.totalAssets, bs.totalLiabilities);
      // Receivables are accounted for
      expect(bs.receivables, 20000.0);
    });
  });

  group('A11.4 — Party Financial Reports (Customer / Supplier / Both)', () {
    test('Customer Financial Summary correctly captures sales, receipts, and outstanding dues', () async {
      // 1. Sales to Radha Traders: ₹40,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 10),
        contactId: customerContactId,
        totalAmount: 40000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 20.0,
            unitRate: 2000.0,
            totalAmount: 40000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 40000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 40000.0),
        ],
      ));

      // 2. Receipt from Radha Traders: ₹15,000 via Cash
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 5, 25),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 15000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 15000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 15000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final partyReport = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'CUSTOMER');
      expect(partyReport.rows.isNotEmpty, isTrue);

      final radha = partyReport.rows.firstWhere((r) => r.contactId == customerContactId);
      expect(radha.contactName, 'Radha Traders');
      expect(radha.totalSales, 40000.0);
      expect(radha.totalReceipts, 15000.0);
      expect(radha.periodDebit, 40000.0);
      expect(radha.periodCredit, 15000.0);
      // Net closing debit = Outstanding due = 25,000
      expect(radha.closingDebit, 25000.0);
      expect(radha.outstandingDue, 25000.0);
    });

    test('Supplier Financial Summary correctly captures purchases, payments, and payable dues', () async {
      // 1. Purchase from Vikas Wholesalers: ₹60,000
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 6, 1),
        contactId: supplierContactId,
        totalAmount: 60000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 40.0,
            unitRate: 1500.0,
            totalAmount: 60000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 60000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 60000.0),
        ],
      ));

      // 2. Payment to Vikas Wholesalers: ₹35,000 via Cash
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 6, 15),
        contactId: supplierContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 35000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 35000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 35000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final partyReport = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'SUPPLIER');
      expect(partyReport.rows.isNotEmpty, isTrue);

      final vikas = partyReport.rows.firstWhere((r) => r.contactId == supplierContactId);
      expect(vikas.contactName, 'Vikas Wholesalers');
      expect(vikas.totalPurchases, 60000.0);
      expect(vikas.totalPayments, 35000.0);
      expect(vikas.periodDebit, 35000.0);
      expect(vikas.periodCredit, 60000.0);
      // Net closing credit = Outstanding due = 25,000
      expect(vikas.closingCredit, 25000.0);
      expect(vikas.outstandingDue, 25000.0);
    });

    test('Consolidated Party Summary (ALL) includes both customers and suppliers without duplication', () async {
      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final allParties = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'ALL');
      expect(allParties.rows.any((r) => r.contactId == customerContactId), isTrue);
      expect(allParties.rows.any((r) => r.contactId == supplierContactId), isTrue);

      // Verify no duplicate party ledger entries exist
      final ids = allParties.rows.map((r) => r.contactId).toSet();
      expect(ids.length, allParties.rows.length);
    });
  });

  group('A11.5 — Multi-Tenant Isolation & Security', () {
    test('Other company vouchers are completely isolated from reporting', () async {
      // Post voucher in other company
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: otherCompanyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 10),
        contactId: customerContactId,
        totalAmount: 999999.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 999999.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 999999.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final pnl = await reportsRepo.getProfitAndLoss(filter);
      // Default company sales must NOT be polluted by 999,999
      expect(pnl.sales, isNot(999999.0));

      final partyReport = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'CUSTOMER');
      final cust = partyReport.rows.firstWhere((r) => r.contactId == customerContactId);
      expect(cust.totalSales, isNot(999999.0));
    });
  });

  group('A11.6 — End-to-End Cross-Module Accounting Integration', () {
    test('When ledger entries are intentionally unbalanced, Trial Balance truthfully reports imbalance without artificial correction', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'JOURNAL',
        voucherDate: DateTime(2026, 8, 1),
        narration: 'Unbalanced Journal Test',
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: capitalAccountId, debit: 0.0, credit: 5000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final tb = await reportsRepo.getTrialBalance(filter);
      expect(tb.isBalanced, isFalse);
      expect((tb.totalClosingDebit - tb.totalClosingCredit).abs(), 5000.0);
    });

    test('P&L correctly computes Net Loss when operational expenses exceed revenues', () async {
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 5, 1),
        contactId: customerContactId,
        totalAmount: 10000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
        ],
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'EXPENSE',
        voucherDate: DateTime(2026, 5, 15),
        narration: 'Major Factory Maintenance',
        totalAmount: 25000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: expenseAccountId, debit: 25000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 25000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      final pnl = await reportsRepo.getProfitAndLoss(filter);
      expect(pnl.sales, 10000.0);
      expect(pnl.indirectExpenses, 25000.0);
      expect(pnl.netProfit, lessThan(0));
      expect(pnl.netProfit, -15000.0);
    });

    test('Complete Purchase -> Stock In -> Supplier Payable -> Payment Settlement -> Financial Statements', () async {
      // 1. Purchase Bill ₹20,000
      final bill = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: DateTime(2026, 5, 1),
        contactId: supplierContactId,
        totalAmount: 20000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 10.0,
            unitRate: 2000.0,
            totalAmount: 20000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 20000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierLedgerId, debit: 0.0, credit: 20000.0),
        ],
      ));

      // 2. Payment ₹12,000 allocated against bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: DateTime(2026, 5, 15),
        contactId: supplierContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 12000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: bill.id, amount: 12000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: supplierLedgerId, debit: 12000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 12000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      // Verify Trial Balance: Balanced
      final tb = await reportsRepo.getTrialBalance(filter);
      expect(tb.isBalanced, isTrue);

      // Verify Supplier Outstanding: 8,000
      final suppReport = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'SUPPLIER');
      final supp = suppReport.rows.firstWhere((r) => r.contactId == supplierContactId);
      expect(supp.outstandingDue, 8000.0);

      // Verify Balance Sheet: Accounts Payable is 8,000
      final bs = await reportsRepo.getBalanceSheet(filter);
      expect(bs.isBalanced, isTrue);
      expect(bs.payables, 8000.0);
    });

    test('Complete Sales -> Stock Out -> Customer Receivable -> Receipt Settlement -> Financial Statements', () async {
      // 1. Sales Invoice ₹30,000
      final inv = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: DateTime(2026, 6, 1),
        contactId: customerContactId,
        totalAmount: 30000.0,
        voucherItems: [
          VoucherItemInput(
            productId: testProductId,
            quantity: 15.0,
            unitRate: 2000.0,
            totalAmount: 30000.0,
          ),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: customerLedgerId, debit: 30000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 30000.0),
        ],
      ));

      // 2. Receipt ₹18,000 allocated against invoice
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: DateTime(2026, 6, 20),
        contactId: customerContactId,
        paymentAccountId: cashAccountId,
        paymentMode: 'CASH',
        totalAmount: 18000.0,
        allocations: [
          VoucherAllocationInput(againstVoucherId: inv.id, amount: 18000.0),
        ],
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: 18000.0, credit: 0.0),
          LedgerEntryInput(accountId: customerLedgerId, debit: 0.0, credit: 18000.0),
        ],
      ));

      final filter = ReportFilterParams(
        dateFrom: DateTime(2026, 4, 1),
        dateTo: DateTime(2027, 3, 31),
      );

      // Verify Trial Balance: Balanced
      final tb = await reportsRepo.getTrialBalance(filter);
      expect(tb.isBalanced, isTrue);

      // Verify Customer Outstanding: 12,000
      final custReport = await reportsRepo.getPartyFinancialSummary(filter, reportType: 'CUSTOMER');
      final cust = custReport.rows.firstWhere((r) => r.contactId == customerContactId);
      expect(cust.outstandingDue, 12000.0);

      // Verify Balance Sheet: Accounts Receivable is 12,000
      final bs = await reportsRepo.getBalanceSheet(filter);
      expect(bs.isBalanced, isTrue);
      expect(bs.receivables, 12000.0);
    });
  });
}

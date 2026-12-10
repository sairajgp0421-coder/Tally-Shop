import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/models/account.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/product.dart';
import 'package:tally_shop/core/models/report_models.dart';
import 'package:tally_shop/core/models/voucher.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/reports/data/reports_repository.dart';
import 'package:tally_shop/features/reports/services/invoice_print_service.dart';
import 'package:tally_shop/features/reports/services/pdf_report_service.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  group('Phase 10 — Real Shop Workflow & Complete System Audit', () {
    late IMasterRepository masterRepo;
    late SupabaseVoucherRepository voucherRepo;
    late SupabaseInventoryRepository inventoryRepo;
    late IReportsRepository reportsRepo;

    setUp(() {
      masterRepo = SupabaseMasterRepository();
      inventoryRepo = SupabaseInventoryRepository();
      voucherRepo = SupabaseVoucherRepository(inventoryRepository: inventoryRepo);
      reportsRepo = SupabaseReportsRepository(
        voucherRepository: voucherRepo,
        inventoryRepository: inventoryRepo,
        masterRepository: masterRepo,
      );
    });

    test('Step 1 to 15: Full Lifecycle Real-World Shop Workflow', () async {
      const companyId = '00000000-0000-0000-0000-000000000001';
      const fyId = '00000000-0000-0000-0000-000000000010';
      final now = DateTime.now();

      // ======================================================================
      // 1. CREATE MASTER PRODUCT
      // ======================================================================
      final categories = await masterRepo.getCategories();
      final units = await masterRepo.getUnits();
      final taxes = await masterRepo.getTaxRates();

      final testProduct = Product(
        id: 'prod-rice-25kg',
        companyId: companyId,
        categoryId: categories.first.id,
        unitId: units.first.id,
        taxRateId: taxes.first.id,
        name: 'Royal Basmati Rice 25kg Bag',
        sku: 'RICE-BAS-25KG',
        hsnCode: '10063020',
        purchasePrice: 1850.00,
        sellingPrice: 2200.00,
        minimumStock: 5.0,
        openingQuantity: 10.0,
        createdAt: now,
        updatedAt: now,
      );
      final savedProduct = await masterRepo.saveProduct(testProduct);
      expect(savedProduct.name, equals('Royal Basmati Rice 25kg Bag'));
      expect(savedProduct.openingQuantity, equals(10.0));

      // ======================================================================
      // 2. CREATE CUSTOMER
      // ======================================================================
      final testCustomer = Contact(
        id: 'contact-cust-ramesh',
        companyId: companyId,
        contactType: ContactType.customer,
        name: 'Ramesh Supermarket',
        mobile: '+91 98260 55443',
        gstin: '23AABCR1234F1Z1',
        address: 'MG Road, Indore, MP',
        createdAt: now,
        updatedAt: now,
      );
      final savedCustomer = await masterRepo.saveContact(testCustomer);
      expect(savedCustomer.name, equals('Ramesh Supermarket'));
      expect(savedCustomer.isCustomer, isTrue);

      // ======================================================================
      // 3. CREATE SUPPLIER & BANK/EXPENSE ACCOUNTS
      // ======================================================================
      final testSupplier = Contact(
        id: 'contact-supp-golden',
        companyId: companyId,
        contactType: ContactType.supplier,
        name: 'Golden Grains Wholesale',
        mobile: '+91 94250 11223',
        gstin: '23AABCG9876E1Z9',
        address: 'Grain Market, Ujjain, MP',
        createdAt: now,
        updatedAt: now,
      );
      final savedSupplier = await masterRepo.saveContact(testSupplier);
      expect(savedSupplier.name, equals('Golden Grains Wholesale'));
      expect(savedSupplier.isSupplier, isTrue);

      final custAccountId = savedCustomer.ledgerAccountId!;
      final suppAccountId = savedSupplier.ledgerAccountId!;

      final groups = await masterRepo.getAccountGroups();
      final bankGrp = groups.firstWhere((g) => g.name.contains('Bank'), orElse: () => groups.first);
      final expGrp = groups.firstWhere((g) => g.name.contains('Expense'), orElse: () => groups.first);

      final bankAcc = await masterRepo.saveAccount(Account(
        id: 'acc-bank-hdfc',
        companyId: companyId,
        accountGroupId: bankGrp.id,
        name: 'HDFC Current Account',
        code: 'HDFC',
        accountType: 'BANK',
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      final expAcc = await masterRepo.saveAccount(Account(
        id: 'acc-exp-electricity',
        companyId: companyId,
        accountGroupId: expGrp.id,
        name: 'Electricity & Utilities Expense',
        code: 'ELEC',
        accountType: 'EXPENSE',
        createdAt: now,
        updatedAt: now,
      ));

      // ======================================================================
      // 4. ENTER OPENING STOCK
      // ======================================================================
      final initialOpening = savedProduct.openingQuantity;
      expect(initialOpening, equals(10.0));

      // ======================================================================
      // 5. PURCHASE STOCK (20 Bags @ ₹1,850 = ₹37,000 + 5% GST = ₹38,850)
      // ======================================================================
      final purchaseReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: savedSupplier.id,
        referenceNo: 'BILL-1001',
        narration: 'Purchase 20 bags Basmati Rice from Golden Grains',
        totalAmount: 38850.00,
        ledgerEntries: [
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000203', // Purchase
            debit: 37000.00,
            credit: 0.0,
          ),
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000204', // Input GST
            debit: 1850.00,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: suppAccountId, // Sundry Creditor
            debit: 0.0,
            credit: 38850.00,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-rice-25kg',
            quantity: 20.0,
            unitRate: 1850.00,
            taxAmount: 1850.00,
            totalAmount: 38850.00,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-rice-25kg',
            movementType: 'PURCHASE',
            quantity: 20.0, // Stock IN
            unitRate: 1850.00,
            totalValue: 37000.00,
          ),
        ],
      );
      final savedPur = await voucherRepo.postVoucher(purchaseReq);
      expect(savedPur.status, equals('POSTED'));
      expect(savedPur.totalDebit, equals(savedPur.totalCredit));
      expect(savedPur.voucherNo, startsWith('PUR-'));

      // ======================================================================
      // 6. SALE STOCK (15 Bags @ ₹2,200 = ₹33,000 + 5% GST = ₹34,650)
      // ======================================================================
      final saleReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        contactId: savedCustomer.id,
        referenceNo: 'INV-1001',
        narration: 'Sale of 15 bags Basmati Rice to Ramesh Supermarket',
        totalAmount: 34650.00,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: custAccountId, // Sundry Debtor
            debit: 34650.00,
            credit: 0.0,
          ),
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000202', // Sales Account
            debit: 0.0,
            credit: 33000.00,
          ),
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000205', // Output GST
            debit: 0.0,
            credit: 1650.00,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-rice-25kg',
            quantity: 15.0,
            unitRate: 2200.00,
            taxAmount: 1650.00,
            totalAmount: 34650.00,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-rice-25kg',
            movementType: 'SALE',
            quantity: -15.0, // Stock OUT
            unitRate: 1850.00,
            totalValue: 27750.00,
          ),
        ],
      );
      final savedSale = await voucherRepo.postVoucher(saleReq);
      expect(savedSale.status, equals('POSTED'));
      expect(savedSale.totalDebit, equals(savedSale.totalCredit));
      expect(savedSale.voucherNo, startsWith('SAL-'));

      // ======================================================================
      // 7. RECEIVE CUSTOMER PAYMENT (₹20,000 Cash from Ramesh Supermarket)
      // ======================================================================
      final receiptReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'RECEIPT',
        voucherDate: now,
        contactId: savedCustomer.id,
        narration: 'Part payment received in Cash from Ramesh Supermarket',
        totalAmount: 20000.00,
        ledgerEntries: [
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000201', // Cash
            debit: 20000.00,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: custAccountId, // Sundry Debtors
            debit: 0.0,
            credit: 20000.00,
          ),
        ],
      );
      final savedReceipt = await voucherRepo.postVoucher(receiptReq);
      expect(savedReceipt.status, equals('POSTED'));
      expect(savedReceipt.voucherNo, startsWith('REC-'));

      // ======================================================================
      // 7.5 CONTRA VOUCHER (Deposit ₹30,000 from Cash into Bank Account)
      // ======================================================================
      final contraReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'CONTRA',
        voucherDate: now,
        narration: 'Cash deposited into HDFC Bank Account',
        totalAmount: 30000.00,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: bankAcc.id, // Bank DR
            debit: 30000.00,
            credit: 0.0,
          ),
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000201', // Cash CR
            debit: 0.0,
            credit: 30000.00,
          ),
        ],
      );
      final savedContra = await voucherRepo.postVoucher(contraReq);
      expect(savedContra.status, equals('POSTED'));
      expect(savedContra.voucherNo, startsWith('CTR-'));

      // ======================================================================
      // 8. PAY SUPPLIER (₹25,000 Bank Payment to Golden Grains Wholesale)
      // ======================================================================
      final paymentReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PAYMENT',
        voucherDate: now,
        contactId: savedSupplier.id,
        narration: 'Bank payment to Golden Grains Wholesale',
        totalAmount: 25000.00,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: suppAccountId, // Sundry Creditors
            debit: 25000.00,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: bankAcc.id, // Bank
            debit: 0.0,
            credit: 25000.00,
          ),
        ],
      );
      final savedPayment = await voucherRepo.postVoucher(paymentReq);
      expect(savedPayment.status, equals('POSTED'));
      expect(savedPayment.voucherNo, startsWith('PAY-'));

      // ======================================================================
      // 9. RECORD EXPENSE (Shop Electricity Bill ₹2,500 Cash)
      // ======================================================================
      final expenseReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'EXPENSE',
        voucherDate: now,
        narration: 'Shop electricity bill payment for the month',
        totalAmount: 2500.00,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: expAcc.id, // Electricity Expense
            debit: 2500.00,
            credit: 0.0,
          ),
          const LedgerEntryInput(
            accountId: '00000000-0000-0000-0000-000000000201', // Cash
            debit: 0.0,
            credit: 2500.00,
          ),
        ],
      );
      final savedExpense = await voucherRepo.postVoucher(expenseReq);
      expect(savedExpense.status, equals('POSTED'));
      expect(savedExpense.voucherNo, startsWith('EXP-'));

      // ======================================================================
      // 10. INVENTORY RECONCILIATION
      // Opening (10) + In (20) - Out (15) = Closing (15 units)
      // ======================================================================
      final movements = await inventoryRepo.getStockMovements(productId: savedProduct.id);
      final inQty = movements.where((m) => m.quantity > 0).fold(0.0, (s, m) => s + m.quantity);
      final outQty = movements.where((m) => m.quantity < 0).fold(0.0, (s, m) => s + m.quantity.abs());
      final finalStock = initialOpening + inQty - outQty;

      expect(inQty, equals(20.0));
      expect(outQty, equals(15.0));
      expect(finalStock, equals(15.0));

      // ======================================================================
      // 11. PARTY OUTSTANDING RECONCILIATION
      // ======================================================================
      // Customer: Ramesh Supermarket (Billed ₹34,650 - Paid ₹20,000 = Due ₹14,650)
      final allCustEntries = [savedSale, savedReceipt]
          .expand((v) => v.ledgerEntries ?? <LedgerEntry>[])
          .where((le) => le.accountId == custAccountId);
      final custDr = allCustEntries.fold(0.0, (s, e) => s + e.debit);
      final custCr = allCustEntries.fold(0.0, (s, e) => s + e.credit);
      expect(custDr - custCr, equals(14650.00));

      // Supplier: Golden Grains (Billed ₹38,850 - Paid ₹25,000 = Payable ₹13,850)
      final allSuppEntries = [savedPur, savedPayment]
          .expand((v) => v.ledgerEntries ?? <LedgerEntry>[])
          .where((le) => le.accountId == suppAccountId);
      final suppDr = allSuppEntries.fold(0.0, (s, e) => s + e.debit);
      final suppCr = allSuppEntries.fold(0.0, (s, e) => s + e.credit);
      expect(suppCr - suppDr, equals(13850.00));

      // ======================================================================
      // 12. CASH RECONCILIATION
      // Cash In: Receipt (₹20,000)
      // Cash Out: Contra Deposit to Bank (₹30,000) + Expense (₹2,500) = ₹32,500
      // Net Cash Flow for period = -₹12,500
      // ======================================================================
      final cashEntries = [savedReceipt, savedContra, savedExpense]
          .expand((v) => v.ledgerEntries ?? <LedgerEntry>[])
          .where((le) => le.accountId == '00000000-0000-0000-0000-000000000201');
      final cashDr = cashEntries.fold(0.0, (s, e) => s + e.debit);
      final cashCr = cashEntries.fold(0.0, (s, e) => s + e.credit);
      expect(cashDr - cashCr, equals(-12500.00));

      // Bank Balance: Contra In (₹30,000) - Payment Out (₹25,000) = ₹5,000 DR
      final bankEntries = [savedContra, savedPayment]
          .expand((v) => v.ledgerEntries ?? <LedgerEntry>[])
          .where((le) => le.accountId == bankAcc.id);
      final bankDr = bankEntries.fold(0.0, (s, e) => s + e.debit);
      final bankCr = bankEntries.fold(0.0, (s, e) => s + e.credit);
      expect(bankDr - bankCr, equals(5000.00));

      // ======================================================================
      // 13. ACCOUNTING DOUBLE-ENTRY BALANCING RECONCILIATION
      // Across all newly posted vouchers: sum(Debits) == sum(Credits)
      // ======================================================================
      final shopVouchers = [savedPur, savedSale, savedReceipt, savedContra, savedPayment, savedExpense];
      for (final v in shopVouchers) {
        expect(v.totalDebit, equals(v.totalCredit), reason: 'Voucher ${v.voucherNo} must be balanced');
      }

      final totalDr = shopVouchers.fold(0.0, (s, v) => s + v.totalDebit);
      final totalCr = shopVouchers.fold(0.0, (s, v) => s + v.totalCredit);
      expect(totalDr, equals(totalCr));
      expect(totalDr, equals(151000.00)); // 38850 + 34650 + 20000 + 30000 + 25000 + 2500

      // ======================================================================
      // 14. FINANCIAL STATEMENT RECONCILIATION (Trial Balance & P&L)
      // ======================================================================
      final filter = ReportFilterParams(
        dateFrom: now.subtract(const Duration(days: 1)),
        dateTo: now.add(const Duration(days: 1)),
      );
      final trialBalance = await reportsRepo.getTrialBalance(filter);
      expect(trialBalance.isBalanced, isTrue);

      final pnl = await reportsRepo.getProfitAndLoss(filter);
      expect(pnl.sales, greaterThanOrEqualTo(0));

      // ======================================================================
      // 15. PDF GENERATION & INVOICE PRINTING SUBSYSTEM TEST
      // ======================================================================
      final invoicePdfBytes = await InvoicePrintService.generateVoucherDocumentPdf(
        savedSale,
      );
      expect(invoicePdfBytes.isNotEmpty, isTrue);
      expect(invoicePdfBytes.length, greaterThan(500)); // Valid binary PDF

      final tbPdfBytes = await PdfReportService.generateTrialBalancePdf(
        trialBalance,
        filter,
      );
      expect(tbPdfBytes.isNotEmpty, isTrue);
      expect(tbPdfBytes.length, greaterThan(500));
    });
  });
}

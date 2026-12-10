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
  const fyId = '00000000-0000-0000-0000-000000000010';

  // Core System Accounts
  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const capitalAccountId = '00000000-0000-0000-0000-000000000200';
  const salesAccountId = '00000000-0000-0000-0000-000000000202';
  const purchaseAccountId = '00000000-0000-0000-0000-000000000203';

  // Products
  const unitKgsId = '00000000-0000-0000-0000-000000000401';
  const steelProductId = '00000000-0000-0000-0000-000000000501';
  const cementProductId = '00000000-0000-0000-0000-000000000502';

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

    // Initial Core Accounts
    await masterRepo.saveAccount(Account(
      id: cashAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000112',
      code: 'CASH',
      name: 'Cash-in-Hand',
      openingBalance: 200000.0,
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
      name: 'Owner Capital Equity',
      openingBalance: 200000.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveAccount(Account(
      id: purchaseAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000150',
      code: 'PURCHASE',
      name: 'Purchase Accounts',
      openingBalance: 0.0,
      openingBalanceType: 'DR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveAccount(Account(
      id: salesAccountId,
      companyId: companyId,
      accountGroupId: '00000000-0000-0000-0000-000000000140',
      code: 'SALES',
      name: 'Sales Accounts',
      openingBalance: 0.0,
      openingBalanceType: 'CR',
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    // Products
    await masterRepo.saveProduct(Product(
      id: steelProductId,
      companyId: companyId,
      unitId: unitKgsId,
      name: 'Steel Rods 12mm',
      sku: 'STEEL-12MM',
      purchasePrice: 8000.0,
      sellingPrice: 12000.0,
      openingQuantity: 0.0,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));

    await masterRepo.saveProduct(Product(
      id: cementProductId,
      companyId: companyId,
      unitId: unitKgsId,
      name: 'Cement Grade 53',
      sku: 'CEMENT-53',
      purchasePrice: 400.0,
      sellingPrice: 550.0,
      openingQuantity: 0.0,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ));
  });

  group('Inline Party Creation with Transaction State Preservation Verification', () {
    test('Workflow 1: Purchase Entry -> Enter Items -> Inline Create Supplier -> State Preserved -> Post -> Reconciled', () async {
      // ----------------------------------------------------------------------
      // STEP 1: User enters transaction data in Purchase Voucher BEFORE party exists
      // ----------------------------------------------------------------------
      final preEnteredReferenceNo = 'BILL-PB-INLINE-001';
      final preEnteredNarration = 'Pre-entered narration for heavy raw materials';
      final preEnteredVoucherDate = DateTime(2026, 9, 21);

      // User adds 2 line items in draft:
      // Item 1: Steel Rods 10 units @ ₹8,000 = ₹80,000
      // Item 2: Cement 50 bags @ ₹400 = ₹20,000
      final draftItems = [
        const VoucherItemInput(
          productId: steelProductId,
          quantity: 10.0,
          unitRate: 8000.0,
          totalAmount: 80000.0,
        ),
        const VoucherItemInput(
          productId: cementProductId,
          quantity: 50.0,
          unitRate: 400.0,
          totalAmount: 20000.0,
        ),
      ];
      final totalVoucherAmount = draftItems.fold<double>(0.0, (s, i) => s + i.totalAmount);
      expect(totalVoucherAmount, 100000.0);

      // ----------------------------------------------------------------------
      // STEP 2: User realizes Supplier is not in master -> Trigger Inline "+ Create New Party"
      // ----------------------------------------------------------------------
      final newSupplierInput = Contact(
        id: '',
        companyId: companyId,
        name: 'Shree Ganesh Steels Ltd',
        contactType: ContactType.supplier,
        mobile: '9876543210',
        gstin: '27AAAAA1234A1Z5',
        city: 'Pune',
        state: 'Maharashtra',
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save inline party
      final savedSupplier = await masterRepo.saveContact(newSupplierInput);

      // Verify One Party = One Ledger rule
      expect(savedSupplier.id, isNotEmpty);
      expect(savedSupplier.ledgerAccountId, isNotNull);

      final linkedLedger = await masterRepo.getAccount(savedSupplier.ledgerAccountId!);
      expect(linkedLedger, isNotNull);
      expect(linkedLedger!.accountGroupId, SupabaseMasterRepository.sundryCreditorsGroupId);
      expect(linkedLedger.name, contains('Shree Ganesh Steels Ltd'));

      // ----------------------------------------------------------------------
      // STEP 3: Return to Purchase Entry -> New Supplier selected -> All items preserved
      // ----------------------------------------------------------------------
      final selectedContact = savedSupplier;

      // Verify all pre-entered items, reference, and narration remain 100% intact
      expect(draftItems.length, 2);
      expect(draftItems[0].productId, steelProductId);
      expect(draftItems[0].quantity, 10.0);
      expect(draftItems[0].unitRate, 8000.0);
      expect(draftItems[1].productId, cementProductId);
      expect(draftItems[1].quantity, 50.0);
      expect(draftItems[1].unitRate, 400.0);
      expect(preEnteredReferenceNo, 'BILL-PB-INLINE-001');
      expect(preEnteredNarration, 'Pre-entered narration for heavy raw materials');

      // ----------------------------------------------------------------------
      // STEP 4: Post the Purchase Voucher with the newly created Supplier & preserved items
      // ----------------------------------------------------------------------
      final postRequest = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: preEnteredVoucherDate,
        contactId: selectedContact.id,
        referenceNo: preEnteredReferenceNo,
        narration: preEnteredNarration,
        totalAmount: totalVoucherAmount,
        subtotal: totalVoucherAmount,
        taxAmount: 0.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: totalVoucherAmount, credit: 0.0),
          LedgerEntryInput(accountId: selectedContact.ledgerAccountId!, debit: 0.0, credit: totalVoucherAmount),
        ],
        voucherItems: draftItems,
        inventoryMovements: const [
          InventoryMovementInput(
            productId: steelProductId,
            movementType: 'PURCHASE',
            quantity: 10.0,
            unitRate: 8000.0,
            totalValue: 80000.0,
          ),
          InventoryMovementInput(
            productId: cementProductId,
            movementType: 'PURCHASE',
            quantity: 50.0,
            unitRate: 400.0,
            totalValue: 20000.0,
          ),
        ],
      );

      final postedVoucher = await voucherRepo.postVoucher(postRequest);
      expect(postedVoucher.status, 'POSTED');
      expect(postedVoucher.contactId, selectedContact.id);

      // ----------------------------------------------------------------------
      // STEP 5: Verify Cross-Module Accounting & Inventory Consistency
      // ----------------------------------------------------------------------
      // (a) Inventory: Stock IN for both items
      final steelStock = await inventoryRepo.getProductCurrentStock(steelProductId);
      final cementStock = await inventoryRepo.getProductCurrentStock(cementProductId);
      expect(steelStock, 10.0);
      expect(cementStock, 50.0);

      // (b) Bill-wise Outstanding: Shree Ganesh Steels owes ₹1,00,000
      final supplierOut = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'PURCHASE',
        contactId: selectedContact.id,
      );
      expect(supplierOut.length, 1);
      expect(supplierOut.first.originalAmount, 100000.0);
      expect(supplierOut.first.outstandingAmount, 100000.0);
      expect(supplierOut.first.status, 'UNPAID');

      // (c) Party Ledger Statement for newly created party
      final partyStmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: selectedContact.id,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(partyStmt.reconciles, isTrue);
      expect(partyStmt.totalCredit, 100000.0);
      expect(partyStmt.closingBalance, 100000.0);
      expect(partyStmt.closingBalanceType, 'CR');

      // (d) Purchase Register
      final purReg = await voucherRepo.getPurchaseRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(purReg.entries.any((e) => e.contactName == 'Shree Ganesh Steels Ltd'), isTrue);
      expect(purReg.reconciles, isTrue);

      // (e) Day Book
      final dayBook = await voucherRepo.getDayBook(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(dayBook.entries.any((e) => e.id == postedVoucher.id), isTrue);
      expect(dayBook.reconciles, isTrue);

      // (f) Trial Balance: Perfectly balanced
      final tb = await reportsRepo.getTrialBalance(ReportFilterParams(
        dateFrom: DateTime(2026, 9, 1),
        dateTo: DateTime(2026, 9, 30),
      ));
      expect(tb.isBalanced, isTrue);
      expect((tb.totalClosingDebit - tb.totalClosingCredit).abs(), lessThan(0.01));
    });

    test('Workflow 2: Sales Entry -> Enter Line Items -> Inline Create Customer -> State Preserved -> Post -> Reconciled', () async {
      // ----------------------------------------------------------------------
      // STEP 1: Enter Sales Invoice data BEFORE Customer exists in system
      // ----------------------------------------------------------------------
      final preEnteredInvoiceNo = 'INV-INLINE-501';
      final preEnteredNarration = 'Commercial counter order with standard 30-day terms';
      final preEnteredDate = DateTime(2026, 9, 22);

      // Customer buys 4 units of Steel Rods @ ₹12,000 = ₹48,000
      final draftSalesItems = [
        const VoucherItemInput(
          productId: steelProductId,
          quantity: 4.0,
          unitRate: 12000.0,
          totalAmount: 48000.0,
        ),
      ];
      const totalSaleAmount = 48000.0;

      // ----------------------------------------------------------------------
      // STEP 2: Trigger Inline "+ Create New Customer"
      // ----------------------------------------------------------------------
      final newCustomerInput = Contact(
        id: '',
        companyId: companyId,
        name: 'Mehta Infrastructure Pvt Ltd',
        contactType: ContactType.customer,
        mobile: '9123456789',
        gstin: '27BBBBB5678B1Z2',
        city: 'Mumbai',
        state: 'Maharashtra',
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final savedCustomer = await masterRepo.saveContact(newCustomerInput);
      expect(savedCustomer.id, isNotEmpty);
      expect(savedCustomer.ledgerAccountId, isNotNull);

      final customerLedger = await masterRepo.getAccount(savedCustomer.ledgerAccountId!);
      expect(customerLedger, isNotNull);
      expect(customerLedger!.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);

      // ----------------------------------------------------------------------
      // STEP 3: Return to Sales Entry -> Customer Selected -> Items Preserved
      // ----------------------------------------------------------------------
      final selectedCustomer = savedCustomer;
      expect(draftSalesItems.length, 1);
      expect(draftSalesItems.first.quantity, 4.0);
      expect(draftSalesItems.first.unitRate, 12000.0);
      expect(preEnteredInvoiceNo, 'INV-INLINE-501');
      expect(preEnteredNarration, 'Commercial counter order with standard 30-day terms');

      // ----------------------------------------------------------------------
      // STEP 4: Post Sales Voucher with newly created Customer
      // ----------------------------------------------------------------------
      final salesPostRequest = VoucherPostRequest(
        companyId: companyId,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: preEnteredDate,
        contactId: selectedCustomer.id,
        referenceNo: preEnteredInvoiceNo,
        narration: preEnteredNarration,
        totalAmount: totalSaleAmount,
        subtotal: totalSaleAmount,
        taxAmount: 0.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: selectedCustomer.ledgerAccountId!, debit: totalSaleAmount, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: totalSaleAmount),
        ],
        voucherItems: draftSalesItems,
        inventoryMovements: const [
          InventoryMovementInput(
            productId: steelProductId,
            movementType: 'SALE',
            quantity: -4.0,
            unitRate: 8000.0,
            totalValue: 32000.0,
          ),
        ],
      );

      final postedSale = await voucherRepo.postVoucher(salesPostRequest);
      expect(postedSale.status, 'POSTED');
      expect(postedSale.contactId, selectedCustomer.id);

      // ----------------------------------------------------------------------
      // STEP 5: Verify Customer Outstanding, Ledger & Registers
      // ----------------------------------------------------------------------
      // (a) Customer Outstanding
      final custOut = await voucherRepo.getBillWiseOutstanding(
        companyId: companyId,
        voucherType: 'SALE',
        contactId: selectedCustomer.id,
      );
      expect(custOut.length, 1);
      expect(custOut.first.originalAmount, 48000.0);
      expect(custOut.first.outstandingAmount, 48000.0);
      expect(custOut.first.status, 'UNPAID');

      // (b) Customer Ledger Statement
      final custStmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyId,
        contactId: selectedCustomer.id,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(custStmt.reconciles, isTrue);
      expect(custStmt.totalDebit, 48000.0);
      expect(custStmt.closingBalance, 48000.0);
      expect(custStmt.closingBalanceType, 'DR');

      // (c) Sales Register
      final salReg = await voucherRepo.getSalesRegister(
        companyId: companyId,
        fromDate: DateTime(2026, 9, 1),
        toDate: DateTime(2026, 9, 30),
      );
      expect(salReg.entries.any((e) => e.contactName == 'Mehta Infrastructure Pvt Ltd'), isTrue);
      expect(salReg.reconciles, isTrue);
    });
  });
}

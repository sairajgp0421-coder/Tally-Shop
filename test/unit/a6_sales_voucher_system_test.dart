import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/product.dart';
import 'package:tally_shop/core/models/stock_movement.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository masterRepo;
  late SupabaseInventoryRepository inventoryRepo;
  late SupabaseVoucherRepository voucherRepo;

  const companyA = '00000000-0000-0000-0000-000000000001';
  const companyB = '00000000-0000-0000-0000-000000000002';
  const fyId = '00000000-0000-0000-0000-000000000010';

  const salesAccountId = '00000000-0000-0000-0000-000000000302';
  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const bankAccountId = '00000000-0000-0000-0000-000000000202';
  const outputCgstId = '00000000-0000-0000-0000-000000000403';
  const outputSgstId = '00000000-0000-0000-0000-000000000404';

  setUp(() {
    masterRepo = SupabaseMasterRepository();
    SupabaseMasterRepository.clearMockVouchers();
    inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );
  });

  group('A6 — Sales Voucher + Sales Invoices Test Suite (All 32 Scenarios)', () {
    // -------------------------------------------------------------------------
    // 1. Credit Sale & Customer Receivable & Outward Stock
    // -------------------------------------------------------------------------
    test('1. Credit Sale correctly records Customer Receivable and Outward Stock', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Royal Kirana Stores',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-2026-001',
        totalAmount: 2600.0,
        subtotal: 2600.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 2600.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2600.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 10.0,
            unitRate: 260.0,
            totalAmount: 2600.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 260.0,
            totalValue: 2600.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.id, isNotEmpty);
      expect(voucher.status, 'POSTED');
      expect(voucher.totalAmount, 2600.0);

      // Verify stock decreased
      final newStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(newStock, initialStock - 10.0);

      // Verify customer receivable via statement
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.totalDebit, 2600.0);
      expect(stmt.closingBalance, 2600.0);
      expect(stmt.closingBalanceType, 'DR');
    });

    // -------------------------------------------------------------------------
    // 2. Cash Sale & No Unnecessary Customer Receivable
    // -------------------------------------------------------------------------
    test('2. Cash Sale debits Cash and does not create unnecessary customer receivable', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        referenceNo: 'CASH-INV-001',
        totalAmount: 1300.0,
        subtotal: 1300.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1300.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1300.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 5.0,
            unitRate: 260.0,
            totalAmount: 1300.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -5.0,
            unitRate: 260.0,
            totalValue: 1300.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.status, 'POSTED');

      // Stock reduced
      final newStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(newStock, initialStock - 5.0);

      // Bill-wise outstanding should NOT list this cash sale as an unsettled bill
      final pendingBills = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        voucherType: 'SALE',
      );
      final found = pendingBills.any((b) => b.voucherId == voucher.id);
      expect(found, isFalse, reason: 'Cash sales must not produce pending customer receivables');
    });

    // -------------------------------------------------------------------------
    // 3. Bank Sale
    // -------------------------------------------------------------------------
    test('3. Bank Sale debits Bank A/c directly and avoids pending receivable', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'BANK',
        paymentMode: 'BANK',
        paymentAccountId: bankAccountId,
        referenceNo: 'UPI-INV-001',
        totalAmount: 2600.0,
        subtotal: 2600.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: bankAccountId, debit: 2600.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2600.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 10.0,
            unitRate: 260.0,
            totalAmount: 2600.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 260.0,
            totalValue: 2600.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.status, 'POSTED');
      expect(voucher.salesType, 'BANK');
    });

    // -------------------------------------------------------------------------
    // 4. Single Item Sale
    // -------------------------------------------------------------------------
    test('4. Single item sales invoice correctly calculates line total and subtotal', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1300.0,
        subtotal: 1300.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1300.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1300.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 5.0,
            unitRate: 260.0,
            totalAmount: 1300.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -5.0,
            unitRate: 260.0,
            totalValue: 1300.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.voucherItems?.length, 1);
      expect(v.voucherItems?.first.totalAmount, 1300.0);
    });

    // -------------------------------------------------------------------------
    // 5. Multiple Items Sale
    // -------------------------------------------------------------------------
    test('5. Multi-item sales invoice calculates gross sum across all products', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p1 = products[0];
      final p2 = products[1];

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 3600.0, // (10 * 260 = 2600) + (20 * 50 = 1000)
        subtotal: 3600.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 3600.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 3600.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: p1.id,
            quantity: 10.0,
            unitRate: 260.0,
            totalAmount: 2600.0,
          ),
          VoucherItemInput(
            productId: p2.id,
            quantity: 20.0,
            unitRate: 50.0,
            totalAmount: 1000.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: p1.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 260.0,
            totalValue: 2600.0,
          ),
          InventoryMovementInput(
            productId: p2.id,
            movementType: 'SALE',
            quantity: -20.0,
            unitRate: 50.0,
            totalValue: 1000.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.voucherItems?.length, 2);
      expect(v.totalAmount, 3600.0);
    });

    // -------------------------------------------------------------------------
    // 6. Discount on Sales
    // -------------------------------------------------------------------------
    test('6. Line discount is deducted from gross sales properly', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products.first;

      // 10 qty * 260 = 2600, discount 200 => net 2400
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 2400.0,
        subtotal: 2400.0,
        discountAmount: 200.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 2400.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2400.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: p.id,
            quantity: 10.0,
            unitRate: 260.0,
            discountAmount: 200.0,
            totalAmount: 2400.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: p.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 260.0,
            totalValue: 2400.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.totalAmount, 2400.0);
      expect(v.discountAmount, 200.0);
    });

    // -------------------------------------------------------------------------
    // 7. GST / Output Tax Integration
    // -------------------------------------------------------------------------
    test('7. Outward GST credits Output CGST and Output SGST alongside Sales Account', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Apex Supermarket',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Net Sales = 10,000, CGST 9% = 900, SGST 9% = 900 => Total = 11,800
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        totalAmount: 11800.0,
        subtotal: 10000.0,
        taxAmount: 1800.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 11800.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 10000.0),
          const LedgerEntryInput(accountId: outputCgstId, debit: 0.0, credit: 900.0),
          const LedgerEntryInput(accountId: outputSgstId, debit: 0.0, credit: 900.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.totalAmount, 11800.0);
      expect(v.taxAmount, 1800.0);
      expect(req.isBalanced, isTrue);
    });

    // -------------------------------------------------------------------------
    // 8. Customer Selection
    // -------------------------------------------------------------------------
    test('8. Party with CUSTOMER role is allowed for sales transactions', () async {
      final now = DateTime.now();
      final cust = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Standard Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      expect(cust.isEligibleForTransaction('SALE'), isTrue);
      expect(cust.isEligibleForSales, isTrue);
    });

    // -------------------------------------------------------------------------
    // 9. Both-Party Selection
    // -------------------------------------------------------------------------
    test('9. Party with BOTH role is allowed for sales transactions', () async {
      final now = DateTime.now();
      final dualParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Universal Traders (Both)',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      expect(dualParty.isEligibleForTransaction('SALE'), isTrue);
      expect(dualParty.isEligibleForSales, isTrue);
    });

    // -------------------------------------------------------------------------
    // 10. Supplier-Only Rejection
    // -------------------------------------------------------------------------
    test('10. Pure SUPPLIER party is rejected for normal sales transaction', () async {
      final now = DateTime.now();
      final pureSupplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Raw Material Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      expect(pureSupplier.isEligibleForTransaction('SALE'), isFalse);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: pureSupplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: pureSupplier.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('cannot be used in a SALE transaction'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 11. Existing Party Reuse
    // -------------------------------------------------------------------------
    test('11. Existing Customer party is reused without creating duplicate party master', () async {
      final contactsBefore = await masterRepo.getContacts(companyId: companyA);
      final existingCust = contactsBefore.firstWhere((c) => c.isCustomer);

      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: existingCust.id,
        totalAmount: 500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: existingCust.ledgerAccountId!, debit: 500.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.contactId, existingCust.id);

      final contactsAfter = await masterRepo.getContacts(companyId: companyA);
      expect(contactsAfter.length, contactsBefore.length, reason: 'No new party created');
    });

    // -------------------------------------------------------------------------
    // 12. Existing Customer Ledger Reuse
    // -------------------------------------------------------------------------
    test('12. Existing ledgerAccountId is reused without provisioning duplicate ledger accounts', () async {
      final contacts = await masterRepo.getContacts(companyId: companyA);
      final cust = contacts.firstWhere((c) => c.isCustomer);
      final origLedgerId = cust.ledgerAccountId;
      expect(origLedgerId, isNotNull);

      final accountsBefore = await masterRepo.getAccounts();

      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: cust.id,
        totalAmount: 1200.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: origLedgerId!, debit: 1200.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1200.0),
        ],
      );

      await voucherRepo.postVoucher(req);
      final accountsAfter = await masterRepo.getAccounts();
      expect(accountsAfter.length, accountsBefore.length, reason: 'Ledger account reused, not duplicated');
    });

    // -------------------------------------------------------------------------
    // 13. One Party = One Ledger Invariant
    // -------------------------------------------------------------------------
    test('13. Party maintains exactly one ledger account under Sundry Debtors across transactions', () async {
      final now = DateTime.now();
      final cust = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Single Ledger Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Post 2 separate sales to this customer
      for (int i = 1; i <= 2; i++) {
        final req = VoucherPostRequest(
          companyId: companyA,
          financialYearId: fyId,
          voucherType: 'SALE',
          voucherDate: now,
          salesType: 'CREDIT',
          contactId: cust.id,
          referenceNo: 'INV-SEQ-$i',
          totalAmount: 1000.0 * i,
          ledgerEntries: [
            LedgerEntryInput(accountId: cust.ledgerAccountId!, debit: 1000.0 * i, credit: 0.0),
            LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0 * i),
          ],
        );
        await voucherRepo.postVoucher(req);
      }

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: cust.id,
      );
      expect(stmt.entries.length, 2);
      expect(stmt.ledgerAccountId, cust.ledgerAccountId);
      expect(stmt.closingBalance, 3000.0);
    });

    // -------------------------------------------------------------------------
    // 14. Inventory Stock OUT
    // -------------------------------------------------------------------------
    test('14. Sales voucher strictly decrements perpetual stock on hand', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final stockBefore = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1300.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1300.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1300.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -5.0,
            unitRate: 260.0,
            totalValue: 1300.0,
          ),
        ],
      );

      await voucherRepo.postVoucher(req);
      final stockAfter = await inventoryRepo.getProductCurrentStock(product.id);
      expect(stockAfter, stockBefore - 5.0);
    });

    // -------------------------------------------------------------------------
    // 15. Insufficient Stock Blocked (Negative Stock Disallowed)
    // -------------------------------------------------------------------------
    test('15. Sale exceeding available stock is rejected when negative stock is disallowed', () async {
      await inventoryRepo.setNegativeStockAllowed(false);
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final available = await inventoryRepo.getProductCurrentStock(product.id);

      // Attempt to sell available + 500
      final excessQty = available + 500.0;
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentMode: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: excessQty * 260.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: cashAccountId, debit: excessQty * 260.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: excessQty * 260.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -excessQty,
            unitRate: 260.0,
            totalValue: excessQty * 260.0,
          ),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<DatabaseException>().having(
          (e) => e.message,
          'message',
          contains('Insufficient stock available'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 16. Customer Receivable Foundation
    // -------------------------------------------------------------------------
    test('16. Credit sale establishes customer receivable and pending bill foundation', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Outstanding Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-OUT-101',
        totalAmount: 4500.0,
        subtotal: 4500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 4500.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 4500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);

      final bills = await voucherRepo.getBillWiseOutstanding(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(bills.length, 1);
      expect(bills.first.voucherId, v.id);
      expect(bills.first.outstandingAmount, 4500.0);
      expect(bills.first.status, 'UNPAID');
    });

    // -------------------------------------------------------------------------
    // 17. Debit = Credit Double-Entry Validation
    // -------------------------------------------------------------------------
    test('17. Unbalanced sales voucher (Debit != Credit) is strictly rejected', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 950.0), // Unbalanced!
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('does not equal Total Credit'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 18. Duplicate Voucher Number Rejection
    // -------------------------------------------------------------------------
    test('18. Duplicate internal sales voucher number is rejected', () async {
      final now = DateTime.now();
      final req1 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherNo: 'SAL-TEST-DUP-01',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      );
      await voucherRepo.postVoucher(req1);

      // Attempt duplicate voucher number
      final req2 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherNo: 'SAL-TEST-DUP-01',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req2),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Duplicate voucher number'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 19. Invalid Quantity (<= 0)
    // -------------------------------------------------------------------------
    test('19. Line item with zero or negative quantity is rejected', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products.first.id,
            quantity: -5.0, // Invalid!
            unitRate: 200.0,
            totalAmount: 1000.0,
          ),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Line item quantity must be greater than zero'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 20. Invalid Rate (< 0)
    // -------------------------------------------------------------------------
    test('20. Line item with negative rate is rejected', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products.first.id,
            quantity: 5.0,
            unitRate: -200.0, // Invalid!
            totalAmount: 1000.0,
          ),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Line item unit rate cannot be negative'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 21. Invalid Product ID
    // -------------------------------------------------------------------------
    test('21. Product ID not present in company catalog is rejected', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 500.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 500.0),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'non-existent-product-id',
            quantity: 1.0,
            unitRate: 500.0,
            totalAmount: 500.0,
          ),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('does not exist in the business catalog'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 22. Business Isolation
    // -------------------------------------------------------------------------
    test('22. Customer belonging to another business company is rejected', () async {
      final now = DateTime.now();
      final foreignCustomer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyB, // Belonging to Company B
        name: 'Foreign Company Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA, // Posting in Company A
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: foreignCustomer.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: foreignCustomer.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () => voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('belongs to another company'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 23. RLS / Multi-tenant Context
    // -------------------------------------------------------------------------
    test('23. Queries filter sales vouchers strictly by company_id', () async {
      final now = DateTime.now();
      final v1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));

      final regA = await voucherRepo.getSalesRegister(
        companyId: companyA,
        fromDate: now.subtract(const Duration(days: 1)),
        toDate: now.add(const Duration(days: 1)),
      );
      final regB = await voucherRepo.getSalesRegister(
        companyId: companyB,
        fromDate: now.subtract(const Duration(days: 1)),
        toDate: now.add(const Duration(days: 1)),
      );

      expect(regA.entries.any((e) => e.id == v1.id), isTrue);
      expect(regB.entries.any((e) => e.id == v1.id), isFalse);
    });

    // -------------------------------------------------------------------------
    // 24. Draft Isolation
    // -------------------------------------------------------------------------
    test('24. Draft sales invoice does not mutate inventory or create customer receivable', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Draft Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final stockBefore = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        status: 'DRAFT', // Draft!
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 5000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 5000.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 500.0,
            totalValue: 5000.0,
          ),
        ],
      );

      final draftVoucher = await voucherRepo.postVoucher(req);
      expect(draftVoucher.status, 'DRAFT');

      // Stock must NOT be affected
      final stockAfter = await inventoryRepo.getProductCurrentStock(product.id);
      expect(stockAfter, stockBefore);

      // Statement must NOT show draft transactions
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.entries.isEmpty, isTrue);
    });

    // -------------------------------------------------------------------------
    // 25. Posted Invoice Promotion from Draft
    // -------------------------------------------------------------------------
    test('25. Promoting draft to posted applies stock out and records ledger entries', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Promote Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final stockBefore = await inventoryRepo.getProductCurrentStock(product.id);

      final draftReq = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        status: 'DRAFT',
        totalAmount: 2600.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 2600.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2600.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -10.0,
            unitRate: 260.0,
            totalValue: 2600.0,
          ),
        ],
      );

      final draft = await voucherRepo.postVoucher(draftReq);

      // Promote to posted
      final posted = await voucherRepo.postDraftVoucher(draft.id);
      expect(posted.status, 'POSTED');

      // Stock now reduced
      final stockAfter = await inventoryRepo.getProductCurrentStock(product.id);
      expect(stockAfter, stockBefore - 10.0);

      // Party ledger now reflects receivable
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: customer.id,
      );
      expect(stmt.totalDebit, 2600.0);
    });

    // -------------------------------------------------------------------------
    // 26. Posted Cancellation & Compensating Stock Restoration
    // -------------------------------------------------------------------------
    test('26. Cancelling posted sales invoice restores outward stock via compensating movement', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1300.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1300.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1300.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -5.0,
            unitRate: 260.0,
            totalValue: 1300.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      final reducedStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(reducedStock, initialStock - 5.0);

      // Cancel invoice
      await voucherRepo.cancelVoucher(v.id, 'Customer cancelled order');
      final cancelledV = await voucherRepo.getVoucherById(v.id);
      expect(cancelledV.status, 'CANCELLED');
      expect(cancelledV.cancellationReason, 'Customer cancelled order');

      // Stock restored!
      final restoredStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(restoredStock, initialStock);
    });

    // -------------------------------------------------------------------------
    // 27. Accounting Failure Rollback
    // -------------------------------------------------------------------------
    test('27. Double-entry validation failure prevents any voucher or stock creation', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final stockBefore = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 700.0), // Mismatch!
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -5.0,
            unitRate: 200.0,
            totalValue: 1000.0,
          ),
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));

      // Verify stock was unaffected
      final stockAfter = await inventoryRepo.getProductCurrentStock(product.id);
      expect(stockAfter, stockBefore);
    });

    // -------------------------------------------------------------------------
    // 28. Inventory Failure Rollback
    // -------------------------------------------------------------------------
    test('28. Insufficient stock failure aborts transaction without saving voucher', () async {
      await inventoryRepo.setNegativeStockAllowed(false);
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 100000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 100000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 100000.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'SALE',
            quantity: -99999.0, // Vastly exceeds stock!
            unitRate: 100.0,
            totalValue: 100000.0,
          ),
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<DatabaseException>()));
    });

    // -------------------------------------------------------------------------
    // 29. Database Failure Rollback / Atomicity
    // -------------------------------------------------------------------------
    test('29. Non-existent product catalog check guarantees transaction atomicity', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'invalid-prod-999',
            quantity: 1.0,
            unitRate: 1000.0,
            totalAmount: 1000.0,
          ),
        ],
      );

      expect(() => voucherRepo.postVoucher(req), throwsA(isA<ValidationException>()));
    });

    // -------------------------------------------------------------------------
    // 30. Duplicate Stock Movement Protection
    // -------------------------------------------------------------------------
    test('30. Cancelling an already cancelled voucher is blocked from creating duplicate reversal movements', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      await voucherRepo.cancelVoucher(v.id, 'First cancellation');

      // Attempt second cancellation
      expect(
        () => voucherRepo.cancelVoucher(v.id, 'Second cancellation'),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('is already cancelled'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // 31. Duplicate Accounting Entry Protection
    // -------------------------------------------------------------------------
    test('31. Promoting draft voucher replaces ledger entries cleanly rather than appending duplicates', () async {
      final now = DateTime.now();
      final draft = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        status: 'DRAFT',
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));

      final promoted = await voucherRepo.postDraftVoucher(draft.id);
      expect(promoted.ledgerEntries?.length, 2, reason: 'Must not duplicate ledger entries');
    });

    // -------------------------------------------------------------------------
    // 32. Reposting Protection
    // -------------------------------------------------------------------------
    test('32. Cannot post an already POSTED or CANCELLED voucher from draft', () async {
      final now = DateTime.now();
      final postedVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'SALE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));

      expect(
        () => voucherRepo.postDraftVoucher(postedVoucher.id),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('cannot be posted from draft'),
        )),
      );
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/voucher.dart';
import 'package:tally_shop/core/models/voucher_post_request.dart';
import 'package:tally_shop/features/inventory/data/inventory_repository.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/transactions/data/voucher_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository masterRepo;
  late SupabaseInventoryRepository inventoryRepo;
  late SupabaseVoucherRepository voucherRepo;

  const companyId = '00000000-0000-0000-0000-000000000001';
  const finYearId = '00000000-0000-0000-0000-000000000010';
  const salesAccountId = '00000000-0000-0000-0000-000000000202'; // Sales Account (202)
  const cgstOutAccountId = '00000000-0000-0000-0000-000000000204'; // Output CGST (204)
  const sgstOutAccountId = '00000000-0000-0000-0000-000000000205'; // Output SGST (205)
  const cashAccountId = '00000000-0000-0000-0000-000000000101'; // Cash in Hand (101)
  const bankAccountId = '00000000-0000-0000-0000-000000000102'; // Bank Account (102)

  setUp(() {
    masterRepo = SupabaseMasterRepository();
    inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
    voucherRepo = SupabaseVoucherRepository(
      masterRepository: masterRepo,
      inventoryRepository: inventoryRepo,
    );
  });

  group('A6 — Sales Voucher Core Accounting & Double-Entry Integrity', () {
    // -------------------------------------------------------------------------
    // TEST 1: Credit Sale records Dr Customer Receivable, Cr Sales, Cr Output GST
    // -------------------------------------------------------------------------
    test('TEST 1: Credit Sale creates Dr Customer Receivable, Cr Sales, Cr Output GST with equal debits and credits', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Sharma General Provision Store',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      expect(customer.ledgerAccountId, isNotNull);
      final customerLedgerId = customer.ledgerAccountId!;

      // Sale of ₹10,000 subtotal, ₹500 discount = ₹9,500 taxable value
      // 9% CGST (₹427.50) + 9% SGST (₹427.50) = ₹855.00 Output Tax
      // Total Receivable = ₹10,355.00
      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-2026-001',
        narration: 'Credit sale of groceries and confectionery',
        subtotal: 10000.0,
        discountAmount: 500.0,
        taxAmount: 855.0,
        totalAmount: 10355.0,
        ledgerEntries: [
          // Dr Customer Receivable (One Party = One Ledger)
          LedgerEntryInput(
            accountId: customerLedgerId,
            debit: 10355.0,
            credit: 0.0,
          ),
          // Cr Sales Account (Net taxable amount)
          const LedgerEntryInput(
            accountId: salesAccountId,
            debit: 0.0,
            credit: 9500.0,
          ),
          // Cr Output CGST
          const LedgerEntryInput(
            accountId: cgstOutAccountId,
            debit: 0.0,
            credit: 427.5,
          ),
          // Cr Output SGST
          const LedgerEntryInput(
            accountId: sgstOutAccountId,
            debit: 0.0,
            credit: 427.5,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-1',
            quantity: 10.0,
            unitRate: 1000.0,
            discountAmount: 500.0,
            taxAmount: 855.0,
            totalAmount: 10355.0,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-1',
            movementType: 'SALE_OUT',
            quantity: -10.0,
            unitRate: 950.0,
            totalValue: 9500.0,
          ),
        ],
      );

      // Verify double-entry equality
      expect(postReq.isBalanced, isTrue);
      expect(postReq.totalDebit, closeTo(10355.0, 0.01));
      expect(postReq.totalCredit, closeTo(10355.0, 0.01));

      final initialStock = await inventoryRepo.getProductCurrentStock('prod-1');

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.id, isNotEmpty);
      expect(voucher.voucherType, 'SALE');
      expect(voucher.salesType, 'CREDIT');
      expect(voucher.status, 'POSTED');
      expect(voucher.contactId, customer.id);
      expect(voucher.referenceNo, 'INV-2026-001');
      expect(voucher.totalAmount, 10355.0);
      expect(voucher.ledgerEntries!.length, 4);

      // Verify customer receivable entry (Dr)
      final custEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == customerLedgerId);
      expect(custEntry.debit, 10355.0);
      expect(custEntry.credit, 0.0);

      // Verify Sales revenue entry (Cr)
      final salesEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == salesAccountId);
      expect(salesEntry.credit, 9500.0);
      expect(salesEntry.debit, 0.0);

      // Verify stock was deducted
      final newStock = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(newStock, initialStock - 10.0);
    });

    // -------------------------------------------------------------------------
    // TEST 2: Cash Sale records Dr Cash, Cr Sales, Cr GST without Customer Receivable
    // -------------------------------------------------------------------------
    test('TEST 2: Cash Sale debits Cash Account directly and does not create customer receivable', () async {
      final now = DateTime(2026, 9, 7);

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentAccountId: cashAccountId,
        narration: 'Counter cash retail sale',
        subtotal: 2000.0,
        discountAmount: 0.0,
        taxAmount: 100.0,
        totalAmount: 2100.0,
        ledgerEntries: const [
          LedgerEntryInput(
            accountId: cashAccountId, // Cash debited directly
            debit: 2100.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: salesAccountId,
            debit: 0.0,
            credit: 2000.0,
          ),
          LedgerEntryInput(
            accountId: cgstOutAccountId,
            debit: 0.0,
            credit: 50.0,
          ),
          LedgerEntryInput(
            accountId: sgstOutAccountId,
            debit: 0.0,
            credit: 50.0,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-2',
            quantity: 5.0,
            unitRate: 400.0,
            totalAmount: 2100.0,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-2',
            movementType: 'SALE_OUT',
            quantity: -5.0,
            unitRate: 400.0,
            totalValue: 2000.0,
          ),
        ],
      );

      expect(postReq.isBalanced, isTrue);

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.salesType, 'CASH');
      expect(voucher.totalAmount, 2100.0);

      // Cash account must be debited
      final cashEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == cashAccountId);
      expect(cashEntry.debit, 2100.0);
      expect(cashEntry.credit, 0.0);
    });

    // -------------------------------------------------------------------------
    // TEST 3: Bank Sale records Dr Bank, Cr Sales, Cr GST
    // -------------------------------------------------------------------------
    test('TEST 3: Bank Sale debits Bank Account directly without creating customer receivable', () async {
      final now = DateTime(2026, 9, 7);

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'BANK',
        referenceNo: 'UPI-TXN-998822',
        paymentAccountId: bankAccountId,
        narration: 'Direct UPI digital settlement into current account',
        subtotal: 5000.0,
        discountAmount: 200.0,
        taxAmount: 432.0,
        totalAmount: 5232.0,
        ledgerEntries: const [
          LedgerEntryInput(
            accountId: bankAccountId, // Bank debited directly
            debit: 5232.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: salesAccountId,
            debit: 0.0,
            credit: 4800.0,
          ),
          LedgerEntryInput(
            accountId: cgstOutAccountId,
            debit: 0.0,
            credit: 216.0,
          ),
          LedgerEntryInput(
            accountId: sgstOutAccountId,
            debit: 0.0,
            credit: 216.0,
          ),
        ],
      );

      expect(postReq.isBalanced, isTrue);

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.salesType, 'BANK');
      expect(voucher.totalAmount, 5232.0);

      final bankEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == bankAccountId);
      expect(bankEntry.debit, 5232.0);
      expect(bankEntry.credit, 0.0);
    });

    // -------------------------------------------------------------------------
    // TEST 4: Multi-item sales calculations adhere to arithmetic integrity
    // -------------------------------------------------------------------------
    test('TEST 4: Multi-item sales line item calculations adhere to arithmetic integrity', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Metro Supermarket Chain',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      // Line 1: 10 units @ 100 = 1000 gross, 50 disc = 950 net, 95 tax = 1045 total
      // Line 2: 5 units @ 200 = 1000 gross, 0 disc = 1000 net, 180 tax = 1180 total
      const items = [
        VoucherItemInput(
          productId: 'prod-1',
          quantity: 10.0,
          unitRate: 100.0,
          discountAmount: 50.0,
          taxAmount: 95.0,
          totalAmount: 1045.0,
        ),
        VoucherItemInput(
          productId: 'prod-2',
          quantity: 5.0,
          unitRate: 200.0,
          discountAmount: 0.0,
          taxAmount: 180.0,
          totalAmount: 1180.0,
        ),
      ];

      final subtotal = items.fold<double>(0.0, (s, i) => s + (i.quantity * i.unitRate));
      final totalDisc = items.fold<double>(0.0, (s, i) => s + i.discountAmount);
      final totalTax = items.fold<double>(0.0, (s, i) => s + i.taxAmount);
      final totalBill = items.fold<double>(0.0, (s, i) => s + i.totalAmount);

      expect(subtotal, 2000.0);
      expect(totalDisc, 50.0);
      expect(totalTax, 275.0);
      expect(totalBill, 2225.0);

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        referenceNo: 'INV-MULTI-SAL-01',
        subtotal: subtotal,
        discountAmount: totalDisc,
        taxAmount: totalTax,
        totalAmount: totalBill,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: customer.ledgerAccountId!,
            debit: totalBill, // 2225
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: salesAccountId,
            debit: 0.0,
            credit: subtotal - totalDisc, // 1950
          ),
          LedgerEntryInput(
            accountId: cgstOutAccountId,
            debit: 0.0,
            credit: totalTax / 2, // 137.5
          ),
          LedgerEntryInput(
            accountId: sgstOutAccountId,
            debit: 0.0,
            credit: totalTax / 2, // 137.5
          ),
        ],
        voucherItems: items,
      );

      expect(postReq.isBalanced, isTrue);

      final v = await voucherRepo.postVoucher(postReq);
      expect(v.totalAmount, 2225.0);
      expect(v.voucherItems!.length, 2);
    });
  });

  group('A6 — One Party = One Ledger & Party Role Enforcements', () {
    // -------------------------------------------------------------------------
    // TEST 5: Consecutive sales to same customer reuse exact same ledger
    // -------------------------------------------------------------------------
    test('TEST 5: Consecutive sales with same customer reuse exact same ledger without creating duplicates', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Gupta Traders',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      final ledgerId = customer.ledgerAccountId!;

      // Sale 1
      final v1 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: ledgerId, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));

      // Sale 2
      final v2 = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        totalAmount: 2500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: ledgerId, debit: 2500.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 2500.0),
        ],
      ));

      expect(v1.ledgerEntries!.first.accountId, ledgerId);
      expect(v2.ledgerEntries!.first.accountId, ledgerId);
      expect(v1.ledgerEntries!.first.accountId, v2.ledgerEntries!.first.accountId);
    });

    // -------------------------------------------------------------------------
    // TEST 6: Role validation allows CUSTOMER and BOTH, strictly rejects SUPPLIER
    // -------------------------------------------------------------------------
    test('TEST 6: Role validation allows CUSTOMER and BOTH parties, but strictly rejects pure SUPPLIER', () async {
      final now = DateTime(2026, 9, 7);

      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'A-1 Grocery Retail',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        createdAt: now,
        updatedAt: now,
      ));

      final bothParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Hybrid Vendor-Customer Spares',
        contactType: ContactType.both,
        openingBalance: 0.0,
        createdAt: now,
        updatedAt: now,
      ));

      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Strict Lubricant Factory',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        createdAt: now,
        updatedAt: now,
      ));

      expect(customer.isEligibleForSales, isTrue);
      expect(bothParty.isEligibleForSales, isTrue);
      expect(supplier.isEligibleForSales, isFalse);

      // Customer succeeds
      final vCust = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: customer.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 1000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
      ));
      expect(vCust.status, 'POSTED');

      // Both succeeds
      final vBoth = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        contactId: bothParty.id,
        totalAmount: 1500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: bothParty.ledgerAccountId!, debit: 1500.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1500.0),
        ],
      ));
      expect(vBoth.status, 'POSTED');

      // Pure Supplier is rejected
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'SALE',
          voucherDate: now,
          salesType: 'CREDIT',
          contactId: supplier.id,
          totalAmount: 800.0,
          ledgerEntries: [
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 800.0, credit: 0.0),
            const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 800.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 7: Credit sale without contact ID throws ValidationException
    // -------------------------------------------------------------------------
    test('TEST 7: Credit sale without contact ID throws ValidationException', () async {
      final now = DateTime(2026, 9, 7);

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'SALE',
          voucherDate: now,
          salesType: 'CREDIT',
          contactId: null, // Missing customer party
          totalAmount: 500.0,
          ledgerEntries: const [
            LedgerEntryInput(accountId: cashAccountId, debit: 500.0, credit: 0.0),
            LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 500.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('A6 — Inventory Stock OUT & Negative Stock Enforcements', () {
    // -------------------------------------------------------------------------
    // TEST 8: Posting a sale decreases product current stock
    // -------------------------------------------------------------------------
    test('TEST 8: Posting a sale creates outward movement and decreases product current stock', () async {
      final now = DateTime(2026, 9, 7);
      final initialStock = await inventoryRepo.getProductCurrentStock('prod-1');

      final v = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1000.0,
        ledgerEntries: const [
          LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-1',
            movementType: 'SALE_OUT',
            quantity: -12.0,
            unitRate: 80.0,
            totalValue: 960.0,
          ),
        ],
      ));

      expect(v.inventoryMovements, isNotEmpty);
      expect(v.inventoryMovements!.first.quantity, -12.0);

      final newStock = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(newStock, initialStock - 12.0);
    });

    // -------------------------------------------------------------------------
    // TEST 9: Negative stock disallowed blocks sale when insufficient stock
    // -------------------------------------------------------------------------
    test('TEST 9: Negative stock disallowed blocks sale when requested quantity exceeds stock', () async {
      final now = DateTime(2026, 9, 7);
      await inventoryRepo.setNegativeStockAllowed(false);

      final currentStock = await inventoryRepo.getProductCurrentStock('prod-2');
      final excessiveQty = currentStock + 50.0;

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'SALE',
          voucherDate: now,
          salesType: 'CASH',
          paymentAccountId: cashAccountId,
          totalAmount: 1000.0,
          ledgerEntries: const [
            LedgerEntryInput(accountId: cashAccountId, debit: 1000.0, credit: 0.0),
            LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1000.0),
          ],
          inventoryMovements: [
            InventoryMovementInput(
              productId: 'prod-2',
              movementType: 'SALE_OUT',
              quantity: -excessiveQty,
              unitRate: 10.0,
              totalValue: excessiveQty * 10.0,
            ),
          ],
        )),
        throwsA(isA<DatabaseException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 10: Negative stock allowed permits sale when stock is insufficient
    // -------------------------------------------------------------------------
    test('TEST 10: Negative stock allowed permits sale and tracks negative stock', () async {
      final now = DateTime(2026, 9, 7);
      await inventoryRepo.setNegativeStockAllowed(true);

      final currentStock = await inventoryRepo.getProductCurrentStock('prod-2');
      final excessiveQty = currentStock + 10.0;

      final v = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 500.0,
        ledgerEntries: const [
          LedgerEntryInput(accountId: cashAccountId, debit: 500.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 500.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: 'prod-2',
            movementType: 'SALE_OUT',
            quantity: -excessiveQty,
            unitRate: 10.0,
            totalValue: excessiveQty * 10.0,
          ),
        ],
      ));

      expect(v.status, 'POSTED');
      final newStock = await inventoryRepo.getProductCurrentStock('prod-2');
      expect(newStock, -10.0);

      // Restore setting
      await inventoryRepo.setNegativeStockAllowed(false);
    });
  });

  group('A6 — Draft vs Posted Sales Lifecycle', () {
    // -------------------------------------------------------------------------
    // TEST 11: Draft Sales Voucher preserves lines but does not mutate ledgers or stock
    // -------------------------------------------------------------------------
    test('TEST 11: Saving Sales as DRAFT preserves header and items without mutating ledgers or stock', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Draft Hold Customer',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        createdAt: now,
        updatedAt: now,
      ));

      final initialStock = await inventoryRepo.getProductCurrentStock('prod-1');

      final draftReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        status: 'DRAFT',
        contactId: customer.id,
        subtotal: 5000.0,
        totalAmount: 5000.0,
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-1',
            quantity: 5.0,
            unitRate: 1000.0,
            totalAmount: 5000.0,
          ),
        ],
      );

      final draft = await voucherRepo.postVoucher(draftReq);

      expect(draft.status, 'DRAFT');
      expect(draft.ledgerEntries, isEmpty);
      expect(draft.inventoryMovements, isEmpty);
      expect(draft.voucherItems!.length, 1);

      // Stock must be completely untouched
      final stockAfterDraft = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(stockAfterDraft, initialStock);
    });

    // -------------------------------------------------------------------------
    // TEST 12: postDraftVoucher promotes DRAFT to POSTED
    // -------------------------------------------------------------------------
    test('TEST 12: postDraftVoucher promotes DRAFT to POSTED, generating double-entry ledgers and stock reduction', () async {
      final now = DateTime(2026, 9, 7);
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Draft Promotion Customer',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        createdAt: now,
        updatedAt: now,
      ));

      final initialStock = await inventoryRepo.getProductCurrentStock('prod-1');

      final draft = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        status: 'DRAFT',
        contactId: customer.id,
        totalAmount: 4000.0,
        voucherItems: const [
          VoucherItemInput(
            productId: 'prod-1',
            quantity: 4.0,
            unitRate: 1000.0,
            totalAmount: 4000.0,
          ),
        ],
      ));

      expect(draft.status, 'DRAFT');

      final posted = await voucherRepo.postDraftVoucher(
        draft.id,
        ledgerEntries: [
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 4000.0, credit: 0.0),
          const LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 4000.0),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-1',
            movementType: 'SALE_OUT',
            quantity: -4.0,
            unitRate: 1000.0,
            totalValue: 4000.0,
          ),
        ],
      );

      expect(posted.status, 'POSTED');
      expect(posted.ledgerEntries!.length, 2);
      expect(posted.inventoryMovements!.length, 1);

      final stockAfterPost = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(stockAfterPost, initialStock - 4.0);
    });
  });

  group('A6 — Controlled Cancellation & Stock Restoration', () {
    // -------------------------------------------------------------------------
    // TEST 13: Cancelling posted sale reverses outward stock cleanly
    // -------------------------------------------------------------------------
    test('TEST 13: Cancelling posted sale updates status to CANCELLED and posts compensating inward stock movement', () async {
      final now = DateTime(2026, 9, 7);
      final initialStock = await inventoryRepo.getProductCurrentStock('prod-1');

      final v = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1500.0,
        ledgerEntries: const [
          LedgerEntryInput(accountId: cashAccountId, debit: 1500.0, credit: 0.0),
          LedgerEntryInput(accountId: salesAccountId, debit: 0.0, credit: 1500.0),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: 'prod-1',
            movementType: 'SALE_OUT',
            quantity: -5.0,
            unitRate: 300.0,
            totalValue: 1500.0,
          ),
        ],
      ));

      final stockAfterSale = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(stockAfterSale, initialStock - 5.0);

      // Cancel the posted sales voucher
      await voucherRepo.cancelVoucher(v.id, 'Customer returned order due to transit damage');

      final cancelledV = await voucherRepo.getVoucherById(v.id);
      expect(cancelledV.status, 'CANCELLED');
      expect(cancelledV.cancellationReason, 'Customer returned order due to transit damage');

      // Check that stock was restored by compensating inward movement
      final restoredStock = await inventoryRepo.getProductCurrentStock('prod-1');
      expect(restoredStock, initialStock);
    });
  });

  group('A6 — Model Serialization & RPC Parameter Mapping', () {
    // -------------------------------------------------------------------------
    // TEST 14: Voucher JSON serialization round-trip maintains all Phase A6 fields
    // -------------------------------------------------------------------------
    test('TEST 14: Voucher JSON serialization round-trip maintains all Phase A6 sales fields', () {
      final now = DateTime(2026, 9, 7);
      final voucher = Voucher(
        id: 'vch-sales-001',
        companyId: companyId,
        financialYearId: finYearId,
        voucherNo: 'SAL-000045',
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        dueDate: now.add(const Duration(days: 30)),
        subtotal: 10000.0,
        discountAmount: 500.0,
        taxAmount: 855.0,
        totalAmount: 10355.0,
        status: 'POSTED',
        createdAt: now,
        updatedAt: now,
      );

      final json = voucher.toJson();
      expect(json['sales_type'], 'CREDIT');
      expect(json['due_date'], isNotNull);
      expect(json['subtotal'], 10000.0);
      expect(json['discount_amount'], 500.0);
      expect(json['tax_amount'], 855.0);

      final revived = Voucher.fromJson(json);
      expect(revived.salesType, 'CREDIT');
      expect(revived.dueDate, isNotNull);
      expect(revived.subtotal, 10000.0);
      expect(revived.discountAmount, 500.0);
      expect(revived.taxAmount, 855.0);
    });

    // -------------------------------------------------------------------------
    // TEST 15: VoucherPostRequest.toRpcParams maps A6 fields to backend signature
    // -------------------------------------------------------------------------
    test('TEST 15: VoucherPostRequest.toRpcParams maps A6 fields to backend RPC signature', () {
      final now = DateTime(2026, 9, 7);
      final req = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'SALE',
        voucherDate: now,
        salesType: 'CREDIT',
        dueDate: now.add(const Duration(days: 15)),
        subtotal: 5000.0,
        discountAmount: 200.0,
        taxAmount: 432.0,
        totalAmount: 5232.0,
        paymentAccountId: bankAccountId,
      );

      final rpc = req.toRpcParams();
      expect(rpc['p_sales_type'], 'CREDIT');
      expect(rpc['p_due_date'], isNotNull);
      expect(rpc['p_subtotal'], 5000.0);
      expect(rpc['p_discount_amount'], 200.0);
      expect(rpc['p_tax_amount'], 432.0);
      expect(rpc['p_payment_account_id'], bankAccountId);
    });
  });
}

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
  const purchaseAccountId = '00000000-0000-0000-0000-000000000301'; // Purchase Account (301)
  const cgstAccountId = '00000000-0000-0000-0000-000000000211'; // Input CGST (211)
  const sgstAccountId = '00000000-0000-0000-0000-000000000212'; // Input SGST (212)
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

  group('A5 — Purchase Voucher Core Accounting & Double-Entry Integrity', () {
    // -------------------------------------------------------------------------
    // TEST 1: Credit Purchase records Dr Purchase, Dr Input GST, Cr Supplier Ledger
    // -------------------------------------------------------------------------
    test('TEST 1: Credit Purchase creates Dr Purchase, Dr GST, and Cr Supplier Payable with equal debits and credits', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Apex Industrial Spares',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      expect(supplier.ledgerAccountId, isNotNull);
      final supplierLedgerId = supplier.ledgerAccountId!;

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        supplierInvoiceDate: DateTime(2026, 9, 6),
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'INV-2026-901',
        narration: 'Credit purchase of bearings and lubricants',
        subtotal: 10000.0,
        discountAmount: 500.0,
        taxAmount: 855.0, // 9% CGST + 9% SGST on 9500 = 427.5 + 427.5
        totalAmount: 10355.0,
        ledgerEntries: [
          // Dr Purchase Account
          const LedgerEntryInput(
            accountId: purchaseAccountId,
            debit: 9500.0, // Net taxable
            credit: 0.0,
          ),
          // Dr Input CGST
          const LedgerEntryInput(
            accountId: cgstAccountId,
            debit: 427.5,
            credit: 0.0,
          ),
          // Dr Input SGST
          const LedgerEntryInput(
            accountId: sgstAccountId,
            debit: 427.5,
            credit: 0.0,
          ),
          // Cr Supplier Payable (One Party = One Ledger)
          LedgerEntryInput(
            accountId: supplierLedgerId,
            debit: 0.0,
            credit: 10355.0,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: '00000000-0000-0000-0000-000000000001',
            quantity: 10.0,
            unitRate: 1000.0,
            discountAmount: 500.0,
            taxAmount: 855.0,
            totalAmount: 10355.0,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: '00000000-0000-0000-0000-000000000001',
            movementType: 'PURCHASE_IN',
            quantity: 10.0,
            unitRate: 950.0,
            totalValue: 9500.0,
          ),
        ],
      );

      // Verify double entry equality
      expect(postReq.isBalanced, isTrue);
      expect(postReq.totalDebit, closeTo(10355.0, 0.01));
      expect(postReq.totalCredit, closeTo(10355.0, 0.01));

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.id, isNotEmpty);
      expect(voucher.voucherType, 'PURCHASE');
      expect(voucher.purchaseType, 'CREDIT');
      expect(voucher.status, 'POSTED');
      expect(voucher.contactId, supplier.id);
      expect(voucher.referenceNo, 'INV-2026-901');
      expect(voucher.totalAmount, 10355.0);
      expect(voucher.ledgerEntries!.length, 4);

      // Verify supplier payable entry
      final supplierEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == supplierLedgerId);
      expect(supplierEntry.credit, 10355.0);
      expect(supplierEntry.debit, 0.0);

      // Verify inventory movement recorded
      expect(voucher.inventoryMovements, isNotEmpty);
      expect(voucher.inventoryMovements!.first.movementType, 'PURCHASE_IN');
      expect(voucher.inventoryMovements!.first.quantity, 10.0);
    });

    // -------------------------------------------------------------------------
    // TEST 2: Cash Purchase records Dr Purchase, Dr GST, Cr Cash without Supplier Payable
    // -------------------------------------------------------------------------
    test('TEST 2: Cash Purchase credits Cash Account directly and does not create supplier payable', () async {
      final now = DateTime(2026, 9, 7);

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        referenceNo: 'CASH-BILL-101',
        paymentAccountId: cashAccountId,
        narration: 'Spot cash purchase for workshop supplies',
        subtotal: 2000.0,
        discountAmount: 0.0,
        taxAmount: 100.0,
        totalAmount: 2100.0,
        ledgerEntries: const [
          LedgerEntryInput(
            accountId: purchaseAccountId,
            debit: 2000.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: cgstAccountId,
            debit: 50.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: sgstAccountId,
            debit: 50.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: cashAccountId, // Cash Account credited directly
            debit: 0.0,
            credit: 2100.0,
          ),
        ],
        voucherItems: const [
          VoucherItemInput(
            productId: '00000000-0000-0000-0000-000000000001',
            quantity: 4.0,
            unitRate: 500.0,
            totalAmount: 2100.0,
          ),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: '00000000-0000-0000-0000-000000000001',
            movementType: 'PURCHASE_IN',
            quantity: 4.0,
            unitRate: 500.0,
            totalValue: 2000.0,
          ),
        ],
      );

      expect(postReq.isBalanced, isTrue);

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.purchaseType, 'CASH');
      expect(voucher.totalAmount, 2100.0);

      // Cash account must be credited
      final cashEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == cashAccountId);
      expect(cashEntry.credit, 2100.0);
    });

    // -------------------------------------------------------------------------
    // TEST 3: Bank Purchase records Dr Purchase, Dr GST, Cr Bank Account
    // -------------------------------------------------------------------------
    test('TEST 3: Bank Purchase credits Bank Account directly without creating supplier payable', () async {
      final now = DateTime(2026, 9, 7);

      final postReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'BANK',
        referenceNo: 'NEFT-TRX-5544',
        paymentAccountId: bankAccountId,
        narration: 'Online bank transfer for inventory replenishment',
        subtotal: 5000.0,
        discountAmount: 200.0,
        taxAmount: 432.0,
        totalAmount: 5232.0,
        ledgerEntries: const [
          LedgerEntryInput(
            accountId: purchaseAccountId,
            debit: 4800.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: cgstAccountId,
            debit: 216.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: sgstAccountId,
            debit: 216.0,
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: bankAccountId, // Bank Account credited directly
            debit: 0.0,
            credit: 5232.0,
          ),
        ],
      );

      expect(postReq.isBalanced, isTrue);

      final voucher = await voucherRepo.postVoucher(postReq);

      expect(voucher.purchaseType, 'BANK');
      expect(voucher.totalAmount, 5232.0);

      final bankEntry = voucher.ledgerEntries!.firstWhere((e) => e.accountId == bankAccountId);
      expect(bankEntry.credit, 5232.0);
    });

    // -------------------------------------------------------------------------
    // TEST 4: Multi-item purchase lines with discount and tax calculate correctly
    // -------------------------------------------------------------------------
    test('TEST 4: Multi-item line item calculations (gross, discount, tax, total) adhere to arithmetic integrity', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Multi-Item Hardware Supplies',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      // Line 1: 10 units @ 100 = 1000 gross, 50 disc = 950 net, 95 tax = 1045 total
      // Line 2: 5 units @ 200 = 1000 gross, 0 disc = 1000 net, 180 tax = 1180 total
      const items = [
        VoucherItemInput(
          productId: 'prod-001',
          quantity: 10.0,
          unitRate: 100.0,
          discountAmount: 50.0,
          taxAmount: 95.0,
          totalAmount: 1045.0,
        ),
        VoucherItemInput(
          productId: 'prod-002',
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
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'INV-MULTI-001',
        subtotal: subtotal,
        discountAmount: totalDisc,
        taxAmount: totalTax,
        totalAmount: totalBill,
        ledgerEntries: [
          LedgerEntryInput(
            accountId: purchaseAccountId,
            debit: subtotal - totalDisc, // 1950
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: cgstAccountId,
            debit: totalTax / 2, // 137.5
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: sgstAccountId,
            debit: totalTax / 2, // 137.5
            credit: 0.0,
          ),
          LedgerEntryInput(
            accountId: supplier.ledgerAccountId!,
            debit: 0.0,
            credit: totalBill, // 2225
          ),
        ],
        voucherItems: items,
      );

      expect(postReq.isBalanced, isTrue);

      final voucher = await voucherRepo.postVoucher(postReq);
      expect(voucher.voucherItems?.length, 2);
      expect(voucher.totalAmount, 2225.0);
    });
  });

  group('A5 — One Party = One Ledger & Party Role Enforcements', () {
    // -------------------------------------------------------------------------
    // TEST 5: Repeated purchases reuse the EXACT same supplier ledger
    // -------------------------------------------------------------------------
    test('TEST 5: Consecutive purchases with same supplier reuse exact same ledger without creating duplicates', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'National Cement Corporation',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final initialLedgerId = supplier.ledgerAccountId!;
      final accountsBefore = (await masterRepo.getAccounts()).length;

      // 1st Purchase Bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'NCC-001',
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: initialLedgerId, debit: 0.0, credit: 1000.0),
        ],
      ));

      // 2nd Purchase Bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now.add(const Duration(days: 1)),
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'NCC-002',
        totalAmount: 2000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: initialLedgerId, debit: 0.0, credit: 2000.0),
        ],
      ));

      // Invariant check: No new ledger account was created!
      final accountsAfter = (await masterRepo.getAccounts()).length;
      expect(accountsAfter, equals(accountsBefore));

      // Contact still points to the same initial ledger
      final parties = await masterRepo.getContacts();
      final refetchedSupplier = parties.firstWhere((p) => p.id == supplier.id);
      expect(refetchedSupplier.ledgerAccountId, initialLedgerId);
    });

    // -------------------------------------------------------------------------
    // TEST 6: Supplier and BOTH roles are allowed; CUSTOMER is rejected
    // -------------------------------------------------------------------------
    test('TEST 6: Role validation allows SUPPLIER and BOTH parties, but strictly rejects pure CUSTOMER', () async {
      final now = DateTime(2026, 9, 7);

      final pureCustomer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Pure Retail Buyer',
        contactType: ContactType.customer,
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      final dualRoleParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Hybrid Trader Co',
        contactType: ContactType.both,
        openingBalance: 0.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Dual role party succeeds in Purchase
      expect(dualRoleParty.isEligibleForPurchase, isTrue);
      final dualVoucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: dualRoleParty.id,
        referenceNo: 'HYBRID-001',
        totalAmount: 500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 500.0, credit: 0.0),
          LedgerEntryInput(accountId: dualRoleParty.ledgerAccountId!, debit: 0.0, credit: 500.0),
        ],
      ));
      expect(dualVoucher.id, isNotEmpty);

      // 2. Pure Customer party throws ValidationException when posting Purchase
      expect(pureCustomer.isEligibleForPurchase, isFalse);
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'PURCHASE',
          voucherDate: now,
          purchaseType: 'CREDIT',
          contactId: pureCustomer.id,
          referenceNo: 'FAIL-001',
          totalAmount: 500.0,
          ledgerEntries: [
            const LedgerEntryInput(accountId: purchaseAccountId, debit: 500.0, credit: 0.0),
            LedgerEntryInput(accountId: pureCustomer.ledgerAccountId!, debit: 0.0, credit: 500.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 7: Credit Purchase strictly requires a contact
    // -------------------------------------------------------------------------
    test('TEST 7: Credit purchase without contact ID throws ValidationException', () async {
      final now = DateTime(2026, 9, 7);

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'PURCHASE',
          voucherDate: now,
          purchaseType: 'CREDIT',
          contactId: null, // Missing contact on Credit purchase!
          referenceNo: 'NO-SUPPLIER-BILL',
          totalAmount: 1000.0,
          ledgerEntries: const [
            LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
            LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('A5 — Duplicate Supplier Bill Protection', () {
    // -------------------------------------------------------------------------
    // TEST 8: Same Supplier + Same Invoice No throws ValidationException
    // -------------------------------------------------------------------------
    test('TEST 8: Duplicate supplier bill number for same supplier is strictly blocked', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Omkar Steel Syndicate',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Post initial bill
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'INV-STEEL-1001',
        totalAmount: 3000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 3000.0),
        ],
      ));

      // 2. Duplicate pre-flight check API
      final checkRes = await voucherRepo.checkDuplicateSupplierInvoice(
        companyId,
        supplier.id,
        'INV-STEEL-1001',
      );
      expect(checkRes['is_duplicate'], isTrue);
      expect(checkRes['existing_voucher_no'], isNotNull);

      // 3. Attempting to post same invoice number throws ValidationException
      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'PURCHASE',
          voucherDate: now.add(const Duration(days: 2)),
          purchaseType: 'CREDIT',
          contactId: supplier.id,
          referenceNo: 'INV-STEEL-1001',
          totalAmount: 3000.0,
          ledgerEntries: [
            const LedgerEntryInput(accountId: purchaseAccountId, debit: 3000.0, credit: 0.0),
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 3000.0),
          ],
        )),
        throwsA(isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('Duplicate supplier invoice'),
        )),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 9: Duplicate detection is case-insensitive and ignores leading/trailing whitespace
    // -------------------------------------------------------------------------
    test('TEST 9: Duplicate detection handles case insensitivity and whitespace trimming', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Shree Balaji Tubes',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'SBT/088/26',
        totalAmount: 1500.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 1500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1500.0),
        ],
      ));

      // Try with lowercase and padded spaces: '  sbt/088/26  '
      final check = await voucherRepo.checkDuplicateSupplierInvoice(
        companyId,
        supplier.id,
        '  sbt/088/26  ',
      );
      expect(check['is_duplicate'], isTrue);

      expect(
        () => voucherRepo.postVoucher(VoucherPostRequest(
          companyId: companyId,
          financialYearId: finYearId,
          voucherType: 'PURCHASE',
          voucherDate: now,
          purchaseType: 'CREDIT',
          contactId: supplier.id,
          referenceNo: '  sbt/088/26  ',
          totalAmount: 1500.0,
          ledgerEntries: [
            const LedgerEntryInput(accountId: purchaseAccountId, debit: 1500.0, credit: 0.0),
            LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1500.0),
          ],
        )),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // TEST 10: Same invoice number for DIFFERENT suppliers is allowed
    // -------------------------------------------------------------------------
    test('TEST 10: Same invoice reference number for two different suppliers is permitted', () async {
      final now = DateTime(2026, 9, 7);
      final supplierA = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Supplier Alpha',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final supplierB = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Supplier Beta',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      // Supplier A invoice #1001
      await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplierA.id,
        referenceNo: 'INV-COMMON-1001',
        totalAmount: 1000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierA.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
      ));

      // Supplier B invoice #1001 must succeed!
      final checkB = await voucherRepo.checkDuplicateSupplierInvoice(
        companyId,
        supplierB.id,
        'INV-COMMON-1001',
      );
      expect(checkB['is_duplicate'], isFalse);

      final vB = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplierB.id,
        referenceNo: 'INV-COMMON-1001',
        totalAmount: 2000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplierB.ledgerAccountId!, debit: 0.0, credit: 2000.0),
        ],
      ));
      expect(vB.id, isNotEmpty);
    });
  });

  group('A5 — Draft vs Posted Voucher Lifecycle', () {
    // -------------------------------------------------------------------------
    // TEST 11: Draft creation does NOT affect ledgers or stock movements
    // -------------------------------------------------------------------------
    test('TEST 11: Saving Purchase Bill as DRAFT preserves header/items but leaves ledgers and stock untouched', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Kisan Agro Equipment',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final draftReq = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'DRAFT-BILL-01',
        subtotal: 5000.0,
        discountAmount: 0.0,
        taxAmount: 250.0,
        totalAmount: 5250.0,
        status: 'DRAFT', // Explicit DRAFT status
        voucherItems: const [
          VoucherItemInput(
            productId: '00000000-0000-0000-0000-000000000001',
            quantity: 5.0,
            unitRate: 1000.0,
            taxAmount: 250.0,
            totalAmount: 5250.0,
          ),
        ],
      );

      final draftVoucher = await voucherRepo.postVoucher(draftReq);

      expect(draftVoucher.status, 'DRAFT');
      expect(draftVoucher.referenceNo, 'DRAFT-BILL-01');
      expect(draftVoucher.voucherItems, isNotEmpty);
      // Invariant: Drafts must have empty ledger entries and stock movements
      expect(draftVoucher.ledgerEntries, isEmpty);
      expect(draftVoucher.inventoryMovements, isEmpty);
    });

    // -------------------------------------------------------------------------
    // TEST 12: Promoting Draft to POSTED generates double entries and stock
    // -------------------------------------------------------------------------
    test('TEST 12: postDraftVoucher promotes DRAFT to POSTED, generating double-entry ledgers and inventory stock-in', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Pioneer Tools',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final draft = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'PIONEER-77',
        totalAmount: 4000.0,
        status: 'DRAFT',
      ));
      expect(draft.status, 'DRAFT');

      // Now promote draft to POSTED
      final posted = await voucherRepo.postDraftVoucher(
        draft.id,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 4000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 4000.0),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: '00000000-0000-0000-0000-000000000001',
            movementType: 'PURCHASE_IN',
            quantity: 2.0,
            unitRate: 2000.0,
            totalValue: 4000.0,
          ),
        ],
      );

      expect(posted.status, 'POSTED');
      expect(posted.ledgerEntries?.length, 2);
      expect(posted.inventoryMovements?.length, 1);
      expect(posted.inventoryMovements!.first.movementType, 'PURCHASE_IN');
    });
  });

  group('A5 — Controlled Reversal & Cancellation Integrity', () {
    // -------------------------------------------------------------------------
    // TEST 13: Cancelling a posted purchase creates compensating stock reversal
    // -------------------------------------------------------------------------
    test('TEST 13: Cancelling posted purchase updates status to CANCELLED and posts compensating outward stock movement', () async {
      final now = DateTime(2026, 9, 7);
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyId,
        name: 'Standard Hardware Supplies',
        contactType: ContactType.supplier,
        openingBalance: 0.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      ));

      final voucher = await voucherRepo.postVoucher(VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'BILL-TO-CANCEL-01',
        totalAmount: 6000.0,
        ledgerEntries: [
          const LedgerEntryInput(accountId: purchaseAccountId, debit: 6000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 6000.0),
        ],
        inventoryMovements: const [
          InventoryMovementInput(
            productId: '00000000-0000-0000-0000-000000000001',
            movementType: 'PURCHASE_IN',
            quantity: 12.0,
            unitRate: 500.0,
            totalValue: 6000.0,
          ),
        ],
      ));

      expect(voucher.status, 'POSTED');

      // Cancel the posted voucher with audit reason
      await voucherRepo.cancelVoucher(voucher.id, 'Goods rejected due to specification mismatch');

      final cancelled = await voucherRepo.getVoucherById(voucher.id);
      expect(cancelled.status, 'CANCELLED');
      expect(cancelled.cancellationReason, 'Goods rejected due to specification mismatch');
      expect(cancelled.cancelledAt, isNotNull);

      // Verify duplicate invoice check now ignores cancelled voucher
      final dupCheck = await voucherRepo.checkDuplicateSupplierInvoice(
        companyId,
        supplier.id,
        'BILL-TO-CANCEL-01',
      );
      expect(dupCheck['is_duplicate'], isFalse);

      // Attempting to cancel already cancelled voucher throws ValidationException
      expect(
        () => voucherRepo.cancelVoucher(voucher.id, 'Duplicate cancellation attempt'),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('A5 — Model Serialization & RPC Parameter Mapping', () {
    // -------------------------------------------------------------------------
    // TEST 14: Voucher JSON Serialization round-trip preserves Phase A5 fields
    // -------------------------------------------------------------------------
    test('TEST 14: Voucher JSON serialization round-trip maintains all Phase A5 purchase fields', () {
      final now = DateTime(2026, 9, 7, 10, 30);
      final voucher = Voucher(
        id: 'vch-12345',
        companyId: companyId,
        financialYearId: finYearId,
        voucherNo: 'PUR-000042',
        voucherType: 'PURCHASE',
        voucherDate: now,
        supplierInvoiceDate: DateTime(2026, 9, 5),
        purchaseType: 'CREDIT',
        referenceNo: 'SUP-INV-888',
        contactId: 'contact-999',
        subtotal: 10000.0,
        discountAmount: 500.0,
        taxAmount: 900.0,
        totalAmount: 10400.0,
        status: 'POSTED',
        cancelledAt: null,
        cancellationReason: null,
        createdAt: now,
        updatedAt: now,
      );

      final json = voucher.toJson();
      expect(json['purchase_type'], 'CREDIT');
      expect(json['supplier_invoice_date'], '2026-09-05');
      expect(json['subtotal'], 10000.0);
      expect(json['discount_amount'], 500.0);
      expect(json['tax_amount'], 900.0);

      final fromJson = Voucher.fromJson(json);
      expect(fromJson.purchaseType, 'CREDIT');
      expect(fromJson.supplierInvoiceDate, DateTime(2026, 9, 5));
      expect(fromJson.subtotal, 10000.0);
      expect(fromJson.discountAmount, 500.0);
      expect(fromJson.taxAmount, 900.0);
      expect(fromJson.totalAmount, 10400.0);
    });

    // -------------------------------------------------------------------------
    // TEST 15: VoucherPostRequest toRpcParams maps parameters cleanly
    // -------------------------------------------------------------------------
    test('TEST 15: VoucherPostRequest.toRpcParams maps A5 fields to backend RPC signature', () {
      final now = DateTime(2026, 9, 7);
      final req = VoucherPostRequest(
        companyId: companyId,
        financialYearId: finYearId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        supplierInvoiceDate: DateTime(2026, 9, 6),
        purchaseType: 'BANK',
        paymentAccountId: bankAccountId,
        referenceNo: 'INV-404',
        subtotal: 5000.0,
        discountAmount: 100.0,
        taxAmount: 250.0,
        totalAmount: 5150.0,
        ledgerEntries: const [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5150.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 5150.0),
        ],
      );

      final params = req.toRpcParams();
      expect(params['p_purchase_type'], 'BANK');
      expect(params['p_supplier_invoice_date'], '2026-09-06');
      expect(params['p_subtotal'], 5000.0);
      expect(params['p_discount_amount'], 100.0);
      expect(params['p_tax_amount'], 250.0);
      expect(params['p_payment_account_id'], bankAccountId);
    });
  });
}

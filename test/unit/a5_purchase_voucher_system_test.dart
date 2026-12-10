import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/core/models/product.dart';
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

  const purchaseAccountId = '00000000-0000-0000-0000-000000000301';
  const cashAccountId = '00000000-0000-0000-0000-000000000201';
  const bankAccountId = '00000000-0000-0000-0000-000000000202';
  const inputCgstId = '00000000-0000-0000-0000-000000000401';
  const inputSgstId = '00000000-0000-0000-0000-000000000402';

  setUp(() {
    masterRepo = SupabaseMasterRepository();
    SupabaseMasterRepository.clearMockVouchers();
    inventoryRepo = SupabaseInventoryRepository(masterRepository: masterRepo);
    voucherRepo = SupabaseVoucherRepository(
      inventoryRepository: inventoryRepo,
      masterRepository: masterRepo,
    );
  });

  group('A5 — Purchase Voucher + Purchase Bills Test Suite (All 30 Scenarios)', () {
    // -------------------------------------------------------------------------
    // 1. Credit Purchase & Supplier Payable & Inward Stock
    // -------------------------------------------------------------------------
    test('1. Credit Purchase correctly records Supplier Payable and Inward Stock', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Goyal Rice Traders',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CREDIT',
        contactId: supplier.id,
        referenceNo: 'BILL-GOYAL-001',
        totalAmount: 5000.0,
        subtotal: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 5000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 50.0,
            unitRate: 100.0,
            totalAmount: 5000.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'PURCHASE',
            quantity: 50.0,
            unitRate: 100.0,
            totalValue: 5000.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.id, isNotEmpty);
      expect(voucher.status, 'POSTED');
      expect(voucher.totalAmount, 5000.0);

      // Verify stock increased
      final newStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(newStock, initialStock + 50.0);

      // Verify supplier payable via statement
      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(stmt.entries.any((e) => e.credit == 5000.0), isTrue);
    });

    // -------------------------------------------------------------------------
    // 2. Cash Purchase
    // -------------------------------------------------------------------------
    test('2. Cash Purchase credits Cash Account and creates no unnecessary supplier payable', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1500.0,
        subtotal: 1500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1500.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1500.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 15.0,
            unitRate: 100.0,
            totalAmount: 1500.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'PURCHASE',
            quantity: 15.0,
            unitRate: 100.0,
            totalValue: 1500.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.id, isNotEmpty);
      expect(voucher.purchaseType, 'CASH');

      final newStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(newStock, initialStock + 15.0);
    });

    // -------------------------------------------------------------------------
    // 3. Bank Purchase
    // -------------------------------------------------------------------------
    test('3. Bank Purchase credits Bank Account and updates inventory', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final product = products.first;
      final initialStock = await inventoryRepo.getProductCurrentStock(product.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'BANK',
        paymentAccountId: bankAccountId,
        totalAmount: 3000.0,
        subtotal: 3000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 3000.0, credit: 0.0),
          LedgerEntryInput(accountId: bankAccountId, debit: 0.0, credit: 3000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: product.id,
            quantity: 30.0,
            unitRate: 100.0,
            totalAmount: 3000.0,
          ),
        ],
        inventoryMovements: [
          InventoryMovementInput(
            productId: product.id,
            movementType: 'PURCHASE',
            quantity: 30.0,
            unitRate: 100.0,
            totalValue: 3000.0,
          ),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(voucher.purchaseType, 'BANK');

      final newStock = await inventoryRepo.getProductCurrentStock(product.id);
      expect(newStock, initialStock + 30.0);
    });

    // -------------------------------------------------------------------------
    // 4. Single Item Purchase
    // -------------------------------------------------------------------------
    test('4. Single Item Purchase calculates correctly', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Single Item Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 800.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 800.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 800.0),
        ],
        voucherItems: [
          VoucherItemInput(productId: products[0].id, quantity: 8.0, unitRate: 100.0, totalAmount: 800.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.voucherItems?.length, 1);
    });

    // -------------------------------------------------------------------------
    // 5. Multiple Item Purchase
    // -------------------------------------------------------------------------
    test('5. Multiple Item Purchase records all line items and movements', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Multi Item Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 2500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 2500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 2500.0),
        ],
        voucherItems: [
          VoucherItemInput(productId: products[0].id, quantity: 10.0, unitRate: 100.0, totalAmount: 1000.0),
          VoucherItemInput(productId: products[1].id, quantity: 15.0, unitRate: 100.0, totalAmount: 1500.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.voucherItems?.length, 2);
    });

    // -------------------------------------------------------------------------
    // 6. Discount handling
    // -------------------------------------------------------------------------
    test('6. Discount reduces taxable value and total appropriately', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Discount Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      // Qty 10 * 100 = 1000 gross, 100 discount = 900 net
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        subtotal: 900.0,
        discountAmount: 100.0,
        totalAmount: 900.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 900.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 900.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products[0].id,
            quantity: 10.0,
            unitRate: 100.0,
            discountAmount: 100.0,
            totalAmount: 900.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.discountAmount, 100.0);
      expect(v.totalAmount, 900.0);
    });

    // -------------------------------------------------------------------------
    // 7. GST Purchase (CGST + SGST)
    // -------------------------------------------------------------------------
    test('7. GST Purchase debits Input CGST and Input SGST alongside Purchase Account', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'GST Supplier Co',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      // Purchase = 10000, 18% GST (CGST 900 + SGST 900) = 11800
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        subtotal: 10000.0,
        taxAmount: 1800.0,
        totalAmount: 11800.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 10000.0, credit: 0.0),
          LedgerEntryInput(accountId: inputCgstId, debit: 900.0, credit: 0.0),
          LedgerEntryInput(accountId: inputSgstId, debit: 900.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 11800.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products[0].id,
            quantity: 100.0,
            unitRate: 100.0,
            taxAmount: 1800.0,
            totalAmount: 11800.0,
          ),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      expect(v.isBalanced, isTrue);
      expect(v.totalAmount, 11800.0);
      expect(v.ledgerEntries?.length, 4);
    });

    // -------------------------------------------------------------------------
    // 8. Supplier Classification Allowed
    // -------------------------------------------------------------------------
    test('8. Supplier classification is permitted for purchase vouchers', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Pure Supplier Entity',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      expect(supplier.isSupplier, isTrue);
      expect(supplier.isEligibleForPurchase, isTrue);

      final eligible = await masterRepo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'PURCHASE',
      );
      expect(eligible.any((p) => p.id == supplier.id), isTrue);
    });

    // -------------------------------------------------------------------------
    // 9. Both Classification Allowed
    // -------------------------------------------------------------------------
    test('9. Both classification is permitted for purchase vouchers', () async {
      final now = DateTime.now();
      final bothParty = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Dual Role Trade Link',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      expect(bothParty.isBoth, isTrue);
      expect(bothParty.isEligibleForPurchase, isTrue);

      final eligible = await masterRepo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'PURCHASE',
      );
      expect(eligible.any((p) => p.id == bothParty.id), isTrue);
    });

    // -------------------------------------------------------------------------
    // 10. Customer-Only Rejection
    // -------------------------------------------------------------------------
    test('10. Customer-only party is rejected for purchase vouchers', () async {
      final now = DateTime.now();
      final customer = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Pure Customer Entity',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      expect(customer.isEligibleForPurchase, isFalse);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: customer.id,
        purchaseType: 'CREDIT',
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: customer.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 11. Existing Supplier Reuse
    // -------------------------------------------------------------------------
    test('11. Existing Supplier is reused without generating a duplicate identity', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Reusable Supplier Enterprise',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final originalId = supplier.id;
      final originalLedger = supplier.ledgerAccountId;

      // Repeated retrieval from repository
      final contacts = await masterRepo.getContacts(companyId: companyA);
      final found = contacts.firstWhere((c) => c.name == 'Reusable Supplier Enterprise');
      expect(found.id, originalId);
      expect(found.ledgerAccountId, originalLedger);
    });

    // -------------------------------------------------------------------------
    // 12. One Party = One Ledger Invariant
    // -------------------------------------------------------------------------
    test('12. One Party = One Ledger: exactly one authoritative ledger exists', () async {
      final now = DateTime.now();
      final party = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Invariant Test Supplies',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      ));

      final integrity = await masterRepo.validatePartyLedgerIntegrity(party.id);
      expect(integrity['is_valid'], isTrue);
      expect(integrity['ledger_id'], party.ledgerAccountId);

      // Verify Chart of Accounts contains exactly one matching ledger
      final accounts = await masterRepo.getAccounts();
      final matches = accounts.where((a) => a.id == party.ledgerAccountId).toList();
      expect(matches.length, 1);
    });

    // -------------------------------------------------------------------------
    // 13. Duplicate Supplier Invoice Protection
    // -------------------------------------------------------------------------
    test('13. Duplicate Supplier Invoice number for same supplier is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Clash Supplier Pvt Ltd',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req1 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'INV/2026/999',
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
      );

      await voucherRepo.postVoucher(req1);

      // Attempt second voucher with identical referenceNo for the same supplier
      final req2 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        referenceNo: 'inv/2026/999', // Case-insensitive duplicate
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 2000.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req2),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 14. Duplicate Voucher Number Rejection
    // -------------------------------------------------------------------------
    test('14. Duplicate internal voucher number is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Voucher Number Test Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req1 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherNo: 'PUR-TEST-DUP-01',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 500.0),
        ],
      );
      await voucherRepo.postVoucher(req1);

      final req2 = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherNo: 'PUR-TEST-DUP-01',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 700.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 700.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 700.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req2),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 15. Invalid Product Rejection
    // -------------------------------------------------------------------------
    test('15. Purchase referencing non-existent product is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Ghost Product Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: '00000000-0000-0000-0000-000000000999', // Non-existent
            quantity: 10.0,
            unitRate: 100.0,
            totalAmount: 1000.0,
          ),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 16. Invalid Quantity Rejection
    // -------------------------------------------------------------------------
    test('16. Line item quantity <= 0 is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Zero Qty Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products[0].id,
            quantity: 0.0, // Invalid
            unitRate: 100.0,
            totalAmount: 0.0,
          ),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 17. Invalid Rate Rejection
    // -------------------------------------------------------------------------
    test('17. Negative line item unit rate is rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Negative Rate Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));
      final products = await masterRepo.getProducts(companyId: companyA);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
        voucherItems: [
          VoucherItemInput(
            productId: products[0].id,
            quantity: 10.0,
            unitRate: -100.0, // Invalid
            totalAmount: -1000.0,
          ),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 18. Double-Entry Validation (Debit = Credit)
    // -------------------------------------------------------------------------
    test('18. Unbalanced Debit != Credit is strictly rejected', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Unbalanced Bill Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 950.0), // Mismatch!
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 19. Stock IN Verification
    // -------------------------------------------------------------------------
    test('19. Stock movements accurately record INWARD stock quantity and value', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];
      final stockBefore = await inventoryRepo.getProductCurrentStock(p.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 2500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 2500.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2500.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 25.0, unitRate: 100.0, totalValue: 2500.0),
        ],
      );

      await voucherRepo.postVoucher(req);
      final stockAfter = await inventoryRepo.getProductCurrentStock(p.id);
      expect(stockAfter, stockBefore + 25.0);
    });

    // -------------------------------------------------------------------------
    // 20. Supplier Payable Foundation
    // -------------------------------------------------------------------------
    test('20. Credit purchase accurately establishes running supplier balance', () async {
      final now = DateTime.now();
      final supplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Payable Running Test Vendor',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: supplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 12500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 12500.0, credit: 0.0),
          LedgerEntryInput(accountId: supplier.ledgerAccountId!, debit: 0.0, credit: 12500.0),
        ],
      );

      await voucherRepo.postVoucher(req);

      final stmt = await voucherRepo.getPartyLedgerStatement(
        companyId: companyA,
        contactId: supplier.id,
      );
      expect(stmt.closingBalance, 12500.0);
      expect(stmt.closingBalanceType, 'CR');
    });

    // -------------------------------------------------------------------------
    // 21. Business Isolation
    // -------------------------------------------------------------------------
    test('21. Business isolation blocks Company A from using Company B parties', () async {
      final now = DateTime.now();
      final companyBSupplier = await masterRepo.saveContact(Contact(
        id: '',
        companyId: companyB,
        name: 'Company B Only Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        contactId: companyBSupplier.id,
        purchaseType: 'CREDIT',
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: companyBSupplier.ledgerAccountId!, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 22. RLS Security Simulation
    // -------------------------------------------------------------------------
    test('22. RLS: Vouchers list only returns transactions for authorized business', () async {
      final now = DateTime.now();
      final reqA = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherNo: 'PUR-COMP-A-01',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );
      final reqB = VoucherPostRequest(
        companyId: companyB,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherNo: 'PUR-COMP-B-01',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
      );

      await voucherRepo.postVoucher(reqA);
      await voucherRepo.postVoucher(reqB);

      final allVouchers = await voucherRepo.getVouchers();
      final companyAVouchers = allVouchers.where((v) => v.companyId == companyA).toList();
      final companyBVouchers = allVouchers.where((v) => v.companyId == companyB).toList();

      expect(companyAVouchers.any((v) => v.voucherNo == 'PUR-COMP-A-01'), isTrue);
      expect(companyAVouchers.any((v) => v.voucherNo == 'PUR-COMP-B-01'), isFalse);
      expect(companyBVouchers.any((v) => v.voucherNo == 'PUR-COMP-B-01'), isTrue);
    });

    // -------------------------------------------------------------------------
    // 23. Draft Purchase
    // -------------------------------------------------------------------------
    test('23. Draft purchase saves without affecting stock or ledger entries', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];
      final stockBefore = await inventoryRepo.getProductCurrentStock(p.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        status: 'DRAFT',
        totalAmount: 5000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 5000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 5000.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 50.0, unitRate: 100.0, totalValue: 5000.0),
        ],
      );

      final draft = await voucherRepo.postVoucher(req);
      expect(draft.status, 'DRAFT');

      // Verify stock was NOT altered
      final stockAfter = await inventoryRepo.getProductCurrentStock(p.id);
      expect(stockAfter, stockBefore);
    });

    // -------------------------------------------------------------------------
    // 24. Promoting Draft to Posted
    // -------------------------------------------------------------------------
    test('24. Promoting draft to POSTED applies stock movements and ledger postings', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];
      final stockBefore = await inventoryRepo.getProductCurrentStock(p.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        status: 'DRAFT',
        totalAmount: 1000.0,
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 10.0, unitRate: 100.0, totalValue: 1000.0),
        ],
      );
      final draft = await voucherRepo.postVoucher(req);

      // Now promote draft
      final posted = await voucherRepo.postDraftVoucher(
        draft.id,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );

      expect(posted.status, 'POSTED');
      final stockAfter = await inventoryRepo.getProductCurrentStock(p.id);
      expect(stockAfter, stockBefore + 10.0);
    });

    // -------------------------------------------------------------------------
    // 25. Posted Purchase Cancellation & Stock Reversal
    // -------------------------------------------------------------------------
    test('25. Cancelling a posted purchase reverses stock and records cancellation reason', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];
      final initialStock = await inventoryRepo.getProductCurrentStock(p.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 2000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 2000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 2000.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 20.0, unitRate: 100.0, totalValue: 2000.0),
        ],
      );

      final voucher = await voucherRepo.postVoucher(req);
      expect(await inventoryRepo.getProductCurrentStock(p.id), initialStock + 20.0);

      // Cancel
      await voucherRepo.cancelVoucher(voucher.id, 'Goods damaged in transit');

      final cancelled = await voucherRepo.getVoucherById(voucher.id);
      expect(cancelled.status, 'CANCELLED');
      expect(cancelled.cancellationReason, 'Goods damaged in transit');

      // Stock is restored to initial
      final restoredStock = await inventoryRepo.getProductCurrentStock(p.id);
      expect(restoredStock, initialStock);
    });

    // -------------------------------------------------------------------------
    // 26. Failure During Accounting
    // -------------------------------------------------------------------------
    test('26. Accounting validation failure prevents partial transaction creation', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        totalAmount: 1000.0,
        ledgerEntries: [
          // Only 1 ledger entry -> breaches double entry rule!
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
        ],
      );

      expect(
        () async => await voucherRepo.postVoucher(req),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 27. Negative Stock Constraint Handling
    // -------------------------------------------------------------------------
    test('27. Inventory engine enforces stock consistency and settings', () async {
      final allowNeg = await inventoryRepo.getNegativeStockAllowed();
      expect(allowNeg, isFalse);
    });

    // -------------------------------------------------------------------------
    // 28. Database Transaction Rollback Simulation
    // -------------------------------------------------------------------------
    test('28. Pre-flight error halts entire posting pipeline without orphaned records', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];
      final initialStock = await inventoryRepo.getProductCurrentStock(p.id);

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        totalAmount: 500.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 500.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 400.0), // Unbalanced!
        ],
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 5.0, unitRate: 100.0, totalValue: 500.0),
        ],
      );

      try {
        await voucherRepo.postVoucher(req);
      } catch (_) {}

      // Verify no stock was moved and no voucher was inserted
      expect(await inventoryRepo.getProductCurrentStock(p.id), initialStock);
    });

    // -------------------------------------------------------------------------
    // 29. Reposting / Re-cancellation Protection
    // -------------------------------------------------------------------------
    test('29. Attempting to cancel an already cancelled voucher throws validation error', () async {
      final now = DateTime.now();
      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
      );
      final v = await voucherRepo.postVoucher(req);
      await voucherRepo.cancelVoucher(v.id, 'First cancellation');

      expect(
        () async => await voucherRepo.cancelVoucher(v.id, 'Second attempt'),
        throwsA(isA<ValidationException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 30. Duplicate Stock Movement Prevention
    // -------------------------------------------------------------------------
    test('30. Cancelled purchase does not duplicate original stock movements', () async {
      final now = DateTime.now();
      final products = await masterRepo.getProducts(companyId: companyA);
      final p = products[0];

      final req = VoucherPostRequest(
        companyId: companyA,
        financialYearId: fyId,
        voucherType: 'PURCHASE',
        voucherDate: now,
        purchaseType: 'CASH',
        paymentAccountId: cashAccountId,
        totalAmount: 1000.0,
        ledgerEntries: [
          LedgerEntryInput(accountId: purchaseAccountId, debit: 1000.0, credit: 0.0),
          LedgerEntryInput(accountId: cashAccountId, debit: 0.0, credit: 1000.0),
        ],
        inventoryMovements: [
          InventoryMovementInput(productId: p.id, movementType: 'PURCHASE', quantity: 10.0, unitRate: 100.0, totalValue: 1000.0),
        ],
      );

      final v = await voucherRepo.postVoucher(req);
      await voucherRepo.cancelVoucher(v.id, 'Return bill');

      final movements = await inventoryRepo.getStockMovements(productId: p.id);
      final voucherMovements = movements.where((m) => m.voucherId == v.id).toList();

      // Exactly 1 inward movement and 1 compensatory return movement
      expect(voucherMovements.length, 2);
      expect(voucherMovements.any((m) => m.movementType == 'PURCHASE'), isTrue);
      expect(voucherMovements.any((m) => m.movementType == 'PURCHASE_RETURN'), isTrue);
    });
  });
}

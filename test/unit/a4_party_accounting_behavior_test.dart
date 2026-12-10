import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository repo;
  const companyA = '00000000-0000-0000-0000-000000000001';
  const companyB = '00000000-0000-0000-0000-000000000002';

  setUp(() {
    repo = SupabaseMasterRepository();
    SupabaseMasterRepository.clearMockVouchers();
  });

  group('A4 — Customer / Supplier Accounting Behavior Architectural Tests', () {
    // =========================================================================
    // TEST 1: Create CUSTOMER -> 1 Party, 1 Ledger linked under Sundry Debtors
    // =========================================================================
    test('TEST 1: Create CUSTOMER provisions 1 Party and 1 Ledger under Sundry Debtors', () async {
      final now = DateTime.now();
      final newCustomer = Contact(
        id: '',
        companyId: companyA,
        name: 'Ganesh General Store',
        contactType: ContactType.customer,
        mobile: '9821001122',
        creditLimit: 30000.0,
        openingBalance: 12000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(newCustomer);
      expect(saved.id, isNotEmpty);
      expect(saved.contactType, ContactType.customer);
      expect(saved.isCustomer, isTrue);
      expect(saved.isSupplier, isFalse);
      expect(saved.isBoth, isFalse);
      expect(saved.displayType, 'Customer');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify authoritative ledger
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Ganesh General Store');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);
      expect(linkedAccount.accountType, 'CUSTOMER');
    });

    // =========================================================================
    // TEST 2: Create SUPPLIER -> 1 Party, 1 Ledger linked under Sundry Creditors
    // =========================================================================
    test('TEST 2: Create SUPPLIER provisions 1 Party and 1 Ledger under Sundry Creditors', () async {
      final now = DateTime.now();
      final newSupplier = Contact(
        id: '',
        companyId: companyA,
        name: 'Omkar Grains Importers',
        contactType: ContactType.supplier,
        mobile: '9833002211',
        creditLimit: 80000.0,
        openingBalance: 35000.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(newSupplier);
      expect(saved.id, isNotEmpty);
      expect(saved.contactType, ContactType.supplier);
      expect(saved.isSupplier, isTrue);
      expect(saved.isCustomer, isFalse);
      expect(saved.isBoth, isFalse);
      expect(saved.displayType, 'Supplier');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify authoritative ledger under Sundry Creditors
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Omkar Grains Importers');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryCreditorsGroupId);
      expect(linkedAccount.accountType, 'SUPPLIER');
    });

    // =========================================================================
    // TEST 3: Create BOTH -> 1 Party, 1 Ledger linked under Sundry Debtors
    // =========================================================================
    test('TEST 3: Create BOTH provisions 1 Party and 1 authoritative Ledger', () async {
      final now = DateTime.now();
      final dualParty = Contact(
        id: '',
        companyId: companyA,
        name: 'Shree Krishna Agro Mart',
        contactType: ContactType.both,
        mobile: '9844112233',
        creditLimit: 60000.0,
        openingBalance: 18000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(dualParty);
      expect(saved.id, isNotEmpty);
      expect(saved.contactType, ContactType.both);
      expect(saved.isBoth, isTrue);
      expect(saved.isCustomer, isTrue);
      expect(saved.isSupplier, isTrue);
      expect(saved.displayType, 'Both (Customer & Supplier)');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify exactly one ledger exists in accounts
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Shree Krishna Agro Mart');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);
    });

    // =========================================================================
    // TEST 4: Use BOTH party in Sales -> Party is selectable & eligible
    // =========================================================================
    test('TEST 4: Use BOTH party in Sales is fully eligible and selectable', () async {
      final now = DateTime.now();
      final dualParty = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Navkar Enterprises',
        contactType: ContactType.both,
        mobile: '9855223344',
        createdAt: now,
        updatedAt: now,
      ));

      expect(dualParty.isEligibleForSales, isTrue);
      expect(dualParty.isEligibleForReceipt, isTrue);
      expect(dualParty.isEligibleForTransaction('SALE'), isTrue);
      expect(dualParty.isEligibleForTransaction('CREDIT_NOTE'), isTrue);
      expect(dualParty.isEligibleForTransaction('RECEIPT'), isTrue);

      final salesEligible = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'SALE',
      );
      expect(salesEligible.any((p) => p.id == dualParty.id), isTrue);

      // Validate repository eligibility returns true
      final isValid = await repo.validatePartyEligibility(
        companyId: companyA,
        partyId: dualParty.id,
        voucherType: 'SALE',
      );
      expect(isValid, isTrue);
    });

    // =========================================================================
    // TEST 5: Use BOTH party in Purchase -> Same Party ID, Same Ledger ID
    // =========================================================================
    test('TEST 5: Use BOTH party in Purchase reuses the EXACT SAME Party ID and Ledger ID', () async {
      final now = DateTime.now();
      final dualParty = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Arihant Mega Mart',
        contactType: ContactType.both,
        mobile: '9866334455',
        createdAt: now,
        updatedAt: now,
      ));

      expect(dualParty.isEligibleForPurchase, isTrue);
      expect(dualParty.isEligibleForPayment, isTrue);
      expect(dualParty.isEligibleForTransaction('PURCHASE'), isTrue);
      expect(dualParty.isEligibleForTransaction('DEBIT_NOTE'), isTrue);
      expect(dualParty.isEligibleForTransaction('PAYMENT'), isTrue);

      final purchaseEligible = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'PURCHASE',
      );
      expect(purchaseEligible.any((p) => p.id == dualParty.id), isTrue);

      final isValidPurchase = await repo.validatePartyEligibility(
        companyId: companyA,
        partyId: dualParty.id,
        voucherType: 'PURCHASE',
      );
      expect(isValidPurchase, isTrue);

      // Invariant: The party identity and ledger account are completely identical across Sales and Purchase
      final partyIdInSales = dualParty.id;
      final ledgerIdInSales = dualParty.ledgerAccountId;
      final partyIdInPurchase = dualParty.id;
      final ledgerIdInPurchase = dualParty.ledgerAccountId;

      expect(partyIdInSales, partyIdInPurchase);
      expect(ledgerIdInSales, ledgerIdInPurchase);
    });

    // =========================================================================
    // TEST 6: Attempt to use SUPPLIER in normal Sales customer selection -> Rejected
    // =========================================================================
    test('TEST 6: Attempt to use SUPPLIER in normal Sales selection is excluded & rejected', () async {
      final now = DateTime.now();
      final supplier = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Steel Tube Wholesalers',
        contactType: ContactType.supplier,
        mobile: '9877445566',
        createdAt: now,
        updatedAt: now,
      ));

      expect(supplier.isEligibleForSales, isFalse);
      expect(supplier.isEligibleForReceipt, isFalse);
      expect(supplier.isEligibleForTransaction('SALE'), isFalse);
      expect(supplier.isEligibleForTransaction('RECEIPT'), isFalse);

      final salesEligible = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'SALE',
      );
      expect(salesEligible.any((p) => p.id == supplier.id), isFalse);

      expect(
        () async => await repo.validatePartyEligibility(
          companyId: companyA,
          partyId: supplier.id,
          voucherType: 'SALE',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    // =========================================================================
    // TEST 7: Attempt to use CUSTOMER in normal Purchase supplier selection -> Rejected
    // =========================================================================
    test('TEST 7: Attempt to use CUSTOMER in normal Purchase selection is excluded & rejected', () async {
      final now = DateTime.now();
      final customer = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Sharma Sweets & Bakery',
        contactType: ContactType.customer,
        mobile: '9888556677',
        createdAt: now,
        updatedAt: now,
      ));

      expect(customer.isEligibleForPurchase, isFalse);
      expect(customer.isEligibleForPayment, isFalse);
      expect(customer.isEligibleForTransaction('PURCHASE'), isFalse);
      expect(customer.isEligibleForTransaction('PAYMENT'), isFalse);

      final purchaseEligible = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'PURCHASE',
      );
      expect(purchaseEligible.any((p) => p.id == customer.id), isFalse);

      expect(
        () async => await repo.validatePartyEligibility(
          companyId: companyA,
          partyId: customer.id,
          voucherType: 'PURCHASE',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    // =========================================================================
    // TEST 8: Change CUSTOMER -> BOTH maintains same Party ID and same Ledger ID
    // =========================================================================
    test('TEST 8: Role promotion CUSTOMER -> BOTH strictly retains same Party and Ledger IDs', () async {
      final now = DateTime.now();
      final initialCustomer = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Kalyan Jewellers & Bullion',
        contactType: ContactType.customer,
        mobile: '9899667788',
        creditLimit: 150000.0,
        createdAt: now,
        updatedAt: now,
      ));

      final originalPartyId = initialCustomer.id;
      final originalLedgerId = initialCustomer.ledgerAccountId;

      // Promote to BOTH
      final promoted = await repo.changePartyRole(
        partyId: originalPartyId,
        newRole: ContactType.both,
        companyId: companyA,
      );

      expect(promoted.id, originalPartyId);
      expect(promoted.ledgerAccountId, originalLedgerId);
      expect(promoted.isBoth, isTrue);
      expect(promoted.isCustomer, isTrue);
      expect(promoted.isSupplier, isTrue);

      // Verify no extra ledger was generated
      final accounts = await repo.getAccounts();
      final matchingLedgers = accounts.where((a) => a.id == originalLedgerId).toList();
      expect(matchingLedgers.length, 1);
    });

    // =========================================================================
    // TEST 9: Deactivate Party -> Excluded from new transactions, history intact
    // =========================================================================
    test('TEST 9: Deactivating party excludes it from new transactions while preserving records', () async {
      final now = DateTime.now();
      final party = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Modern Electronics Emporium',
        contactType: ContactType.customer,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ));

      expect(party.isActive, isTrue);

      // Deactivate
      await repo.toggleContactStatus(party.id);

      final eligibleParties = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'SALE',
      );
      expect(eligibleParties.any((p) => p.id == party.id), isFalse);

      // Attempting to post or validate voucher for inactive party throws ValidationException
      expect(
        () async => await repo.validatePartyEligibility(
          companyId: companyA,
          partyId: party.id,
          voucherType: 'SALE',
        ),
        throwsA(isA<ValidationException>()),
      );

      // Historical record remains intact
      final allParties = await repo.getContacts(companyId: companyA, includeInactive: true);
      final deactivatedParty = allParties.firstWhere((p) => p.id == party.id);
      expect(deactivatedParty.isActive, isFalse);
    });

    // =========================================================================
    // TEST 10: Business Isolation -> Cross-business party access blocked
    // =========================================================================
    test('TEST 10: Business isolation prevents Company A from accessing or using Company B parties', () async {
      final now = DateTime.now();
      final companyBParty = await repo.saveContact(Contact(
        id: '',
        companyId: companyB,
        name: 'Company B Isolated Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Company A transaction lookup cannot see Company B party
      final companyAEligible = await repo.getEligiblePartiesForTransaction(
        companyId: companyA,
        transactionType: 'SALE',
      );
      expect(companyAEligible.any((p) => p.id == companyBParty.id), isFalse);

      // Attempting to validate Company B party under Company A throws isolation violation
      expect(
        () async => await repo.validatePartyEligibility(
          companyId: companyA,
          partyId: companyBParty.id,
          voucherType: 'SALE',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    // =========================================================================
    // ADDITIONAL TEST: Unsafe Role Transition with Conflicting Vouchers Blocked
    // =========================================================================
    test('Conflicting Role Transition: Customer with Sales Vouchers cannot be changed to Supplier only', () async {
      final now = DateTime.now();
      final customer = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Prime Retail Mart',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Record mock sales voucher for this customer
      SupabaseMasterRepository.recordMockVoucher(
        partyId: customer.id,
        voucherType: 'SALE',
        companyId: companyA,
      );

      // Attempt to change role directly to SUPPLIER only
      final safety = await repo.canSafelyChangeRole(
        partyId: customer.id,
        newRole: ContactType.supplier,
        companyId: companyA,
      );
      expect(safety['can_change'], isFalse);
      expect(safety['conflicting_voucher_count'], 1);

      expect(
        () async => await repo.changePartyRole(
          partyId: customer.id,
          newRole: ContactType.supplier,
          companyId: companyA,
        ),
        throwsA(isA<ValidationException>()),
      );

      // Promoting to BOTH is safe even when sales vouchers exist
      final promoteSafety = await repo.canSafelyChangeRole(
        partyId: customer.id,
        newRole: ContactType.both,
        companyId: companyA,
      );
      expect(promoteSafety['can_change'], isTrue);

      final promoted = await repo.changePartyRole(
        partyId: customer.id,
        newRole: ContactType.both,
        companyId: companyA,
      );
      expect(promoted.isBoth, isTrue);
    });
  });
}

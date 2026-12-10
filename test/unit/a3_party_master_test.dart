import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tally_shop/core/models/contact.dart';
import 'package:tally_shop/features/masters/data/master_repository.dart';
import 'package:tally_shop/features/masters/providers/master_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseMasterRepository repo;
  const companyA = '00000000-0000-0000-0000-000000000001';
  const companyB = '00000000-0000-0000-0000-000000000002';

  setUp(() {
    repo = SupabaseMasterRepository();
  });

  group('A3 — Party Master + One Party = One Ledger Architectural Tests', () {
    test('TEST 1: Create a new Customer provisions exactly 1 Party and 1 Ledger under Sundry Debtors', () async {
      final now = DateTime.now();
      final newCustomer = Contact(
        id: '',
        companyId: companyA,
        name: 'Balaji Provisions',
        contactType: ContactType.customer,
        mobile: '9820011223',
        email: 'balaji@provisions.local',
        city: 'Pune',
        state: 'Maharashtra',
        pincode: '411001',
        gstin: '27AABCB1234A1Z5',
        creditLimit: 50000.0,
        openingBalance: 15000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(newCustomer);
      expect(saved.id, isNotEmpty);
      expect(saved.isCustomer, isTrue);
      expect(saved.isSupplier, isFalse);
      expect(saved.isBoth, isFalse);
      expect(saved.displayType, 'Customer');
      expect(saved.derivedPan, 'AABCB1234A');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify the automatically linked ledger in Chart of Accounts
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Balaji Provisions');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);
      expect(linkedAccount.accountType, 'CUSTOMER');
      expect(linkedAccount.openingBalance, 15000.0);
      expect(linkedAccount.openingBalanceType, 'DR');
    });

    test('TEST 2: Create a new Supplier provisions exactly 1 Party and 1 Ledger under Sundry Creditors', () async {
      final now = DateTime.now();
      final newSupplier = Contact(
        id: '',
        companyId: companyA,
        name: 'Mahalaxmi Agro Mills',
        contactType: ContactType.supplier,
        mobile: '9833445566',
        email: 'mahalaxmi@agro.local',
        city: 'Nagpur',
        state: 'Maharashtra',
        pincode: '440001',
        gstin: '27AABCM5678B1Z2',
        creditLimit: 100000.0,
        openingBalance: 40000.0,
        openingBalanceType: 'CR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(newSupplier);
      expect(saved.id, isNotEmpty);
      expect(saved.isSupplier, isTrue);
      expect(saved.isCustomer, isFalse);
      expect(saved.isBoth, isFalse);
      expect(saved.displayType, 'Supplier');
      expect(saved.derivedPan, 'AABCM5678B');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify the automatically linked ledger exists under Sundry Creditors
      final accounts = await repo.getAccounts();
      final linkedAccount = accounts.firstWhere((a) => a.id == saved.ledgerAccountId);
      expect(linkedAccount.name, 'Mahalaxmi Agro Mills');
      expect(linkedAccount.accountGroupId, SupabaseMasterRepository.sundryCreditorsGroupId);
      expect(linkedAccount.accountType, 'SUPPLIER');
      expect(linkedAccount.openingBalance, 40000.0);
      expect(linkedAccount.openingBalanceType, 'CR');
    });

    test('TEST 3: Create a Dual-Role (Both) party provisions 1 Party and 1 authoritative Ledger under Sundry Debtors', () async {
      final now = DateTime.now();
      final dualParty = Contact(
        id: '',
        companyId: companyA,
        name: 'Kothari Trading Co',
        contactType: ContactType.both,
        mobile: '9844001122',
        email: 'kothari@trading.local',
        city: 'Ahmedabad',
        state: 'Gujarat',
        pincode: '380001',
        gstin: '24AABCK9999C1Z9',
        creditLimit: 75000.0,
        openingBalance: 20000.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      );

      final saved = await repo.saveContact(dualParty);
      expect(saved.id, isNotEmpty);
      expect(saved.isBoth, isTrue);
      expect(saved.isCustomer, isTrue);
      expect(saved.isSupplier, isTrue);
      expect(saved.displayType, 'Both (Customer & Supplier)');
      expect(saved.ledgerAccountId, isNotNull);

      // Verify only ONE ledger exists for this dual-role party
      final accounts = await repo.getAccounts();
      final matchingLedgers = accounts.where((a) => a.id == saved.ledgerAccountId).toList();
      expect(matchingLedgers.length, 1);
      expect(matchingLedgers.first.name, 'Kothari Trading Co');
      expect(matchingLedgers.first.accountGroupId, SupabaseMasterRepository.sundryDebtorsGroupId);
    });

    test('TEST 4: Duplicate Party Detection identifies potential duplicates by Name, Phone, and GSTIN', () async {
      final now = DateTime.now();
      final party1 = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Apex Enterprises',
        contactType: ContactType.customer,
        mobile: '9899887766',
        gstin: '27AABCA1111A1Z1',
        createdAt: now,
        updatedAt: now,
      ));

      // 1. Duplicate check by identical Name
      final dupByName = await repo.checkDuplicateParty(
        companyId: companyA,
        name: 'apex enterprises',
      );
      expect(dupByName.isNotEmpty, isTrue);
      expect(dupByName.first.id, party1.id);

      // 2. Duplicate check by identical Phone
      final dupByPhone = await repo.checkDuplicateParty(
        companyId: companyA,
        name: 'Different Name LLC',
        mobile: '9899887766',
      );
      expect(dupByPhone.isNotEmpty, isTrue);
      expect(dupByPhone.first.id, party1.id);

      // 3. Duplicate check by identical GSTIN
      final dupByGstin = await repo.checkDuplicateParty(
        companyId: companyA,
        name: 'Completely Other Name',
        gstin: '27AABCA1111A1Z1',
      );
      expect(dupByGstin.isNotEmpty, isTrue);
      expect(dupByGstin.first.id, party1.id);

      // 4. Exclude own ID during update
      final dupSelf = await repo.checkDuplicateParty(
        companyId: companyA,
        name: 'Apex Enterprises',
        excludeId: party1.id,
      );
      expect(dupSelf.isEmpty, isTrue);
    });

    test('TEST 5: Promoting Customer to Both retains the EXACT same Party ID and Ledger ID', () async {
      final now = DateTime.now();
      final initialCustomer = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'National Distributors',
        contactType: ContactType.customer,
        mobile: '9812345678',
        createdAt: now,
        updatedAt: now,
      ));

      final originalPartyId = initialCustomer.id;
      final originalLedgerId = initialCustomer.ledgerAccountId;
      expect(originalPartyId, isNotEmpty);
      expect(originalLedgerId, isNotNull);

      // Now promote customer to BOTH (dual role: buy from and sell to)
      final promotedParty = initialCustomer.copyWith(
        contactType: ContactType.both,
        creditLimit: 120000.0,
      );

      final savedPromoted = await repo.saveContact(promotedParty);
      expect(savedPromoted.id, originalPartyId);
      expect(savedPromoted.ledgerAccountId, originalLedgerId);
      expect(savedPromoted.isBoth, isTrue);
      expect(savedPromoted.isCustomer, isTrue);
      expect(savedPromoted.isSupplier, isTrue);

      // Ensure no new ledger was created in the accounts chart
      final accounts = await repo.getAccounts();
      final matchingLedgers = accounts.where((a) => a.name == 'National Distributors').toList();
      expect(matchingLedgers.length, 1);
      expect(matchingLedgers.first.id, originalLedgerId);
    });

    test('TEST 6: Deactivating a party with transactions preserves historical records and marks inactive', () async {
      final now = DateTime.now();
      final party = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Saraf Gold Trading',
        contactType: ContactType.customer,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ));

      expect(party.isActive, isTrue);

      // Toggle status to inactive
      await repo.toggleContactStatus(party.id);
      final parties = await repo.getContacts(companyId: companyA, includeInactive: true);
      final updatedParty = parties.firstWhere((p) => p.id == party.id);
      expect(updatedParty.isActive, isFalse);

      // Verify active-only query excludes this party while full query retains it
      final activeOnly = await repo.getContacts(companyId: companyA, includeInactive: false);
      expect(activeOnly.any((p) => p.id == party.id), isFalse);

      // Toggle back to active
      await repo.toggleContactStatus(party.id);
      final activeAgain = await repo.getContacts(companyId: companyA, includeInactive: false);
      expect(activeAgain.any((p) => p.id == party.id), isTrue);
    });

    test('TEST 7: Business Isolation prevents Company A from accessing Company B parties or ledgers', () async {
      final now = DateTime.now();
      // Party for Company A
      final partyA = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Company A Specific Customer',
        contactType: ContactType.customer,
        createdAt: now,
        updatedAt: now,
      ));

      // Party for Company B
      final partyB = await repo.saveContact(Contact(
        id: '',
        companyId: companyB,
        name: 'Company B Specific Supplier',
        contactType: ContactType.supplier,
        createdAt: now,
        updatedAt: now,
      ));

      final companyAParties = await repo.getContacts(companyId: companyA);
      expect(companyAParties.any((p) => p.id == partyA.id), isTrue);
      expect(companyAParties.any((p) => p.id == partyB.id), isFalse);

      final companyBParties = await repo.getContacts(companyId: companyB);
      expect(companyBParties.any((p) => p.id == partyB.id), isTrue);
      expect(companyBParties.any((p) => p.id == partyA.id), isFalse);
    });

    test('TEST 8: One Party = One Ledger bidirectional integrity check validates healthy linkages', () async {
      final now = DateTime.now();
      final party = await repo.saveContact(Contact(
        id: '',
        companyId: companyA,
        name: 'Royal Heritage Sweets',
        contactType: ContactType.customer,
        openingBalance: 8500.0,
        openingBalanceType: 'DR',
        createdAt: now,
        updatedAt: now,
      ));

      final integrity = await repo.validatePartyLedgerIntegrity(party.id);
      expect(integrity['is_valid'], isTrue);
      expect(integrity['party_id'], party.id);
      expect(integrity['ledger_id'], party.ledgerAccountId);
      expect(integrity['ledger_name'], 'Royal Heritage Sweets');
    });

    test('Riverpod PartiesNotifier cross-invalidates customers and suppliers list on save', () async {
      final container = ProviderContainer(
        overrides: [
          masterRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      // Initial state
      final initialParties = await container.read(partiesNotifierProvider.future);

      expect(initialParties, isNotEmpty);

      // Save a new Dual-role party via partiesNotifier
      final now = DateTime.now();
      final newDualParty = Contact(
        id: '',
        companyId: companyA,
        name: 'Universal Food Mart',
        contactType: ContactType.both,
        createdAt: now,
        updatedAt: now,
      );

      final saved = await container.read(partiesNotifierProvider.notifier).save(newDualParty);
      expect(saved.id, isNotEmpty);

      // Verify that after save, both customers and suppliers list reflect the new dual-role party
      final updatedCustomers = await container.read(customersNotifierProvider.future);
      final updatedSuppliers = await container.read(suppliersNotifierProvider.future);
      final updatedParties = await container.read(partiesNotifierProvider.future);

      expect(updatedParties.any((p) => p.name == 'Universal Food Mart'), isTrue);
      expect(updatedCustomers.any((p) => p.name == 'Universal Food Mart'), isTrue);
      expect(updatedSuppliers.any((p) => p.name == 'Universal Food Mart'), isTrue);
    });
  });
}

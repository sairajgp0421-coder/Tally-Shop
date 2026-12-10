import 'package:flutter_test/flutter_test.dart';
import 'package:tally_shop/core/database/database_exception.dart';
import 'package:tally_shop/features/auth/data/auth_repository.dart';
import 'package:tally_shop/features/auth/domain/user_profile.dart';
import 'package:tally_shop/features/auth/providers/auth_provider.dart';

void main() {
  group('UserProfile & UserRole RBAC Unit Tests', () {
    test('UserRole parsing from string handles case and unknown fallback', () {
      expect(UserRole.fromString('OWNER'), UserRole.owner);
      expect(UserRole.fromString('owner'), UserRole.owner);
      expect(UserRole.fromString('ADMIN'), UserRole.admin);
      expect(UserRole.fromString('STAFF'), UserRole.staff);
      expect(UserRole.fromString('ACCOUNTANT'), UserRole.accountant);
      expect(UserRole.fromString('MANAGER'), UserRole.manager);
      expect(UserRole.fromString('nonexistent'), UserRole.staff);
    });

    test('UserProfile serialization roundtrip', () {
      final now = DateTime.now();
      final profile = UserProfile(
        id: 'usr-101',
        companyId: 'comp-101',
        fullName: 'Ramesh Sharma',
        email: 'ramesh@shop.local',
        role: UserRole.owner,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );

      final json = profile.toJson();
      final parsed = UserProfile.fromJson(json);

      expect(parsed.id, 'usr-101');
      expect(parsed.companyId, 'comp-101');
      expect(parsed.fullName, 'Ramesh Sharma');
      expect(parsed.email, 'ramesh@shop.local');
      expect(parsed.role, UserRole.owner);
      expect(parsed.isActive, isTrue);
      expect(parsed.isOwnerOrAdmin, isTrue);
    });

    test('OWNER role has access to all operational, accounting, and admin routes', () {
      final owner = UserProfile(
        id: 'owner-1',
        companyId: 'comp-1',
        fullName: 'Shop Owner',
        email: 'owner@shop.local',
        role: UserRole.owner,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(owner.canAccessRoute('/dashboard'), isTrue);
      expect(owner.canAccessRoute('/transactions'), isTrue);
      expect(owner.canAccessRoute('/transactions/sales'), isTrue);
      expect(owner.canAccessRoute('/transactions/purchase'), isTrue);
      expect(owner.canAccessRoute('/transactions/payment'), isTrue);
      expect(owner.canAccessRoute('/transactions/receipt'), isTrue);
      expect(owner.canAccessRoute('/transactions/contra'), isTrue);
      expect(owner.canAccessRoute('/transactions/journal'), isTrue);
      expect(owner.canAccessRoute('/masters'), isTrue);
      expect(owner.canAccessRoute('/masters/products'), isTrue);
      expect(owner.canAccessRoute('/masters/accounts'), isTrue);
      expect(owner.canAccessRoute('/inventory'), isTrue);
      expect(owner.canAccessRoute('/accounting'), isTrue);
      expect(owner.canAccessRoute('/accounting/ledger'), isTrue);
      expect(owner.canAccessRoute('/accounting/trial-balance'), isTrue);
      expect(owner.canAccessRoute('/accounting/profit-loss'), isTrue);
      expect(owner.canAccessRoute('/accounting/balance-sheet'), isTrue);
      expect(owner.canAccessRoute('/gst'), isTrue);
      expect(owner.canAccessRoute('/reports'), isTrue);
      expect(owner.canAccessRoute('/settings'), isTrue);
      expect(owner.canAccessRoute('/users'), isTrue);
    });

    test('STAFF role has operational access but is strictly blocked from accounting and settings', () {
      final staff = UserProfile(
        id: 'staff-1',
        companyId: 'comp-1',
        fullName: 'Counter Staff',
        email: 'staff@shop.local',
        role: UserRole.staff,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Operational routes allowed
      expect(staff.canAccessRoute('/dashboard'), isTrue);
      expect(staff.canAccessRoute('/transactions'), isTrue);
      expect(staff.canAccessRoute('/transactions/sales'), isTrue);
      expect(staff.canAccessRoute('/transactions/purchase'), isTrue);
      expect(staff.canAccessRoute('/transactions/receipt'), isTrue);
      expect(staff.canAccessRoute('/transactions/payment'), isTrue);
      expect(staff.canAccessRoute('/transactions/expense'), isTrue);
      expect(staff.canAccessRoute('/inventory'), isTrue);
      expect(staff.canAccessRoute('/masters/products'), isTrue);
      expect(staff.canAccessRoute('/masters/customers'), isTrue);
      expect(staff.canAccessRoute('/masters/suppliers'), isTrue);

      // Restricted routes denied
      expect(staff.canAccessRoute('/accounting'), isFalse);
      expect(staff.canAccessRoute('/accounting/day-book'), isFalse);
      expect(staff.canAccessRoute('/accounting/ledger'), isFalse);
      expect(staff.canAccessRoute('/accounting/trial-balance'), isFalse);
      expect(staff.canAccessRoute('/accounting/balance-sheet'), isFalse);
      expect(staff.canAccessRoute('/gst'), isFalse);
      expect(staff.canAccessRoute('/settings'), isFalse);
      expect(staff.canAccessRoute('/users'), isFalse);
    });

    test('Inactive user is denied access to all routes', () {
      final inactiveOwner = UserProfile(
        id: 'owner-inactive',
        companyId: 'comp-1',
        fullName: 'Suspended Owner',
        email: 'suspended@shop.local',
        role: UserRole.owner,
        isActive: false, // Suspended
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(inactiveOwner.canAccessRoute('/dashboard'), isFalse);
      expect(inactiveOwner.canAccessRoute('/transactions/sales'), isFalse);
      expect(inactiveOwner.canAccessRoute('/settings'), isFalse);
    });
  });

  group('AuthRepository Offline & Error Handling Tests', () {
    late SupabaseAuthRepository repo;

    setUp(() {
      repo = SupabaseAuthRepository();
    });

    test('Successful sign in returns valid UserProfile', () async {
      final profile = await repo.signIn(
        email: 'admin@shop.local',
        password: 'Admin@123',
      );

      expect(profile.email, 'admin@shop.local');
      expect(profile.role, UserRole.owner);
      expect(profile.isActive, isTrue);
    });

    test('Sign in with staff email returns STAFF UserProfile', () async {
      final profile = await repo.signIn(
        email: 'staff@shop.local',
        password: 'Staff@123',
      );

      expect(profile.email, 'staff@shop.local');
      expect(profile.role, UserRole.staff);
      expect(profile.isActive, isTrue);
    });

    test('Sign in with wrong password throws AuthenticationException', () async {
      expect(
        () => repo.signIn(email: 'admin@shop.local', password: 'wrongpassword'),
        throwsA(isA<AuthenticationException>()),
      );
    });

    test('Sign in with inactive account throws AuthenticationException', () async {
      expect(
        () => repo.signIn(email: 'inactive@shop.local', password: 'Password@123'),
        throwsA(isA<AuthenticationException>()),
      );
    });
  });

  group('AuthNotifier State Lifecycle Tests', () {
    late SupabaseAuthRepository repo;
    late AuthNotifier notifier;

    setUp(() {
      repo = SupabaseAuthRepository();
      notifier = AuthNotifier(repo);
    });

    test('Initial checkSession in offline mode starts as unauthenticated', () async {
      await notifier.checkSession();
      expect(notifier.state.isAuthenticated, isFalse);
      expect(notifier.state.user, isNull);
    });

    test('Successful login transitions state to authenticated', () async {
      final success = await notifier.login('admin@shop.local', 'Admin@123');
      expect(success, isTrue);
      expect(notifier.state.isAuthenticated, isTrue);
      expect(notifier.state.user?.role, UserRole.owner);
      expect(notifier.state.errorMessage, isNull);
    });

    test('Failed login transitions state to unauthenticated with error message', () async {
      final success = await notifier.login('admin@shop.local', 'wrongpassword');
      expect(success, isFalse);
      expect(notifier.state.isAuthenticated, isFalse);
      expect(notifier.state.errorMessage, isNotNull);
    });

    test('Logout clears authenticated state', () async {
      await notifier.login('admin@shop.local', 'Admin@123');
      expect(notifier.state.isAuthenticated, isTrue);

      await notifier.logout();
      expect(notifier.state.isAuthenticated, isFalse);
      expect(notifier.state.user, isNull);
    });
  });
}

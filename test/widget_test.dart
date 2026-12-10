import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tally_shop/core/widgets/app_button.dart';
import 'package:tally_shop/core/widgets/app_text_field.dart';
import 'package:tally_shop/core/widgets/stat_card.dart';
import 'package:tally_shop/features/auth/presentation/access_denied_page.dart';
import 'package:tally_shop/main.dart';

void main() {
  testWidgets('Unauthenticated user is presented with LoginPage on app start', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: PrivateTallyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Login Screen elements
    expect(find.text('PRIVATE TALLY'), findsOneWidget);
    expect(find.text('Secure Sign In'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign In to Private Tally'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
  });

  testWidgets('Successful login navigates to Dashboard and displays Topbar and Sidebar', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: PrivateTallyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap "Sign In to Private Tally" with prefilled admin credentials
    await tester.tap(find.text('Sign In to Private Tally'));
    await tester.pumpAndSettle();

    // Verify TopBar & Shop Header
    expect(find.text('Vijayrath Store'), findsOneWidget);
    expect(find.text('FY 2026-27 (Active)'), findsOneWidget);
    expect(find.text('Owner (Full Access)'), findsOneWidget);

    // Verify Sidebar modules
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Masters'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Accounting'), findsOneWidget);
    expect(find.text('GST Compliance'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Verify Dashboard metrics (Phase 7 Live Dashboard)
    expect(find.text('BUSINESS PERFORMANCE DASHBOARD'), findsWidgets);
    expect(find.text("TODAY'S OPERATIONS SNAPSHOT"), findsOneWidget);

    // Navigate to Inventory module (Phase 6 Real Inventory Engine)
    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();

    expect(find.text('INVENTORY ENGINE'), findsWidgets);

    // Logout via Topbar logout button
    await tester.tap(find.byTooltip('Sign Out').first);
    await tester.pumpAndSettle();

    // Verify user is returned to Login Page
    expect(find.text('Secure Sign In'), findsOneWidget);
    expect(find.text('Sign In to Private Tally'), findsOneWidget);
  });

  testWidgets('AccessDeniedPage renders attempted route and role information', (WidgetTester tester) async {
    bool returnedToDashboard = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccessDeniedPage(
            attemptedRoute: '/accounting/balance-sheet',
            userRole: 'Staff Member',
            onReturnToDashboard: () => returnedToDashboard = true,
          ),
        ),
      ),
    );

    expect(find.text('ACCESS RESTRICTED'), findsOneWidget);
    expect(find.text('Access Denied — Insufficient Permissions'), findsOneWidget);
    expect(find.text('/accounting/balance-sheet'), findsOneWidget);
    expect(find.textContaining('Your role (Staff Member) does not have authorization'), findsOneWidget);

    // Tap return button
    await tester.tap(find.text('Return to Operational Dashboard'));
    expect(returnedToDashboard, isTrue);
  });

  testWidgets('Reusable UI components render cleanly without error', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PrimaryButton(label: 'Save Voucher', onPressed: () {}),
              const AppTextField(label: 'Customer Name', hint: 'Enter name'),
              const StatCard(title: 'Cash In Hand', value: '₹ 10,000.00'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Save Voucher'), findsOneWidget);
    expect(find.text('Customer Name'), findsOneWidget);
    expect(find.text('Cash In Hand'), findsOneWidget);
    expect(find.text('₹ 10,000.00'), findsOneWidget);
  });

  testWidgets('Master Data screens load correctly and display real records', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: PrivateTallyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Login
    await tester.tap(find.text('Sign In to Private Tally'));
    await tester.pumpAndSettle();

    // Navigate to Masters Hub
    await tester.tap(find.text('Masters'));
    await tester.pumpAndSettle();

    expect(find.text('MASTERS DIRECTORY'), findsOneWidget);
    expect(find.text('Active Products'), findsOneWidget);
    expect(find.text('Customer Directory'), findsOneWidget);

    // Navigate to Products
    await tester.tap(find.text('Products & Items'));
    await tester.pumpAndSettle();

    expect(find.text('PRODUCTS & ITEMS'), findsOneWidget);
    expect(find.text('Special Ratlami Sev'), findsOneWidget);
    expect(find.text('Butter Toast (400g)'), findsOneWidget);

    // Tap "Add Product"
    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(find.text('Add New Product Item'), findsOneWidget);
    expect(find.text('Product Name *'), findsOneWidget);

    // Cancel modal
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Add New Product Item'), findsNothing);
  });
}

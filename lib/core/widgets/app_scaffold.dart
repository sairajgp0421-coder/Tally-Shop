import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../routing/app_router.dart';
import 'app_sidebar.dart';
import 'app_topbar.dart';

/// Main Application Shell
/// Desktop-first, keyboard-friendly frame connecting AppTopbar, AppSidebar, and AppRouter.
class AppScaffold extends ConsumerStatefulWidget {
  final String initialRoute;

  const AppScaffold({super.key, this.initialRoute = AppRouter.initialRoute});

  @override
  ConsumerState<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends ConsumerState<AppScaffold> {
  late String _currentRoute;
  final FocusNode _keyboardFocusNode = FocusNode();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _currentRoute = widget.initialRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keyboardFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _navigateTo(String route) {
    setState(() {
      _currentRoute = route;
    });
    // If drawer is open on mobile/tablet, close it
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.f1) {
        _navigateTo('/dashboard');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f4) {
        _navigateTo('/transactions/contra');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f5) {
        _navigateTo('/transactions/payment');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f6) {
        _navigateTo('/transactions/receipt');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f7) {
        _navigateTo('/transactions/journal');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f8) {
        _navigateTo('/transactions/sales');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f9) {
        _navigateTo('/transactions/purchase');
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.f10) {
        _navigateTo('/transactions/expense');
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    // 1. Loading Session Indicator
    if (authState.status == AuthStatus.loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // 2. Unauthenticated State -> Dedicated Fullscreen Login Page
    if (!authState.isAuthenticated) {
      return Scaffold(
        body: LoginPage(
          onLoginSuccess: () {
            _navigateTo('/dashboard');
          },
        ),
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= AppConstants.desktopBreakpoint;
    final currentUser = authState.user;

    return Focus(
      focusNode: _keyboardFocusNode,
      onKeyEvent: _handleKeyEvent,
      autofocus: true,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: !isDesktop
            ? Drawer(
                child: AppSidebar(
                  currentRoute: _currentRoute,
                  onNavigate: _navigateTo,
                  currentUser: currentUser,
                  onLogout: () => ref.read(authNotifierProvider.notifier).logout(),
                ),
              )
            : null,
        body: Column(
          children: [
            // Top Bar
            AppTopbar(
              onToggleSidebar: () => _scaffoldKey.currentState?.openDrawer(),
              onSettingsPressed: () => _navigateTo('/settings'),
              onLogoutPressed: () => ref.read(authNotifierProvider.notifier).logout(),
              currentUser: currentUser,
            ),

            // Tally Workflow Keyboard Shortcut Indicator Strip
            _buildShortcutStrip(),

            // Main View Area: Sidebar + Active Route Content
            Expanded(
              child: Row(
                children: [
                  if (isDesktop) ...[
                    AppSidebar(
                      currentRoute: _currentRoute,
                      onNavigate: _navigateTo,
                      currentUser: currentUser,
                      onLogout: () => ref.read(authNotifierProvider.notifier).logout(),
                    ),
                    const VerticalDivider(width: 1, thickness: 1, color: AppColors.borderLight),
                  ],
                  Expanded(
                    child: AppRouter.getPageForRoute(
                      _currentRoute,
                      currentUser: currentUser,
                      onNavigate: _navigateTo,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutStrip() {
    final shortcuts = [
      {'key': 'F1', 'label': 'Dashboard', 'route': '/dashboard'},
      {'key': 'F4', 'label': 'Contra', 'route': '/transactions/contra'},
      {'key': 'F5', 'label': 'Payment', 'route': '/transactions/payment'},
      {'key': 'F6', 'label': 'Receipt', 'route': '/transactions/receipt'},
      {'key': 'F7', 'label': 'Journal', 'route': '/transactions/journal'},
      {'key': 'F8', 'label': 'Sales', 'route': '/transactions/sales'},
      {'key': 'F9', 'label': 'Purchase', 'route': '/transactions/purchase'},
      {'key': 'F10', 'label': 'Expense', 'route': '/transactions/expense'},
    ];

    return Container(
      height: AppConstants.shortcutStripHeight,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: const Color(0xFF0F172A),
      child: Row(
        children: [
          const Text(
            'Shortcuts:',
            style: TextStyle(color: AppColors.textMutedDark, fontSize: 11, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: shortcuts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final s = shortcuts[index];
                return InkWell(
                  onTap: () => _navigateTo(s['route']!),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF334155),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          s['key']!,
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s['label']!,
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

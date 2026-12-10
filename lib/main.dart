import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/database/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_scaffold.dart';
import 'core/widgets/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Load environment configuration (.env) safely
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Fallback gracefully if .env is not present (e.g. initial clone or test runner)
  }

  // 2. Prepare Supabase configuration layer (will connect when credentials exist in Phase 2)
  await SupabaseConfig.initialize();

  // 3. Launch application wrapped in Riverpod ProviderScope
  runApp(
    const ProviderScope(
      child: PrivateTallyApp(),
    ),
  );
}

class PrivateTallyApp extends StatefulWidget {
  final bool showSplash;

  const PrivateTallyApp({super.key, this.showSplash = true});

  @override
  State<PrivateTallyApp> createState() => _PrivateTallyAppState();
}

class _PrivateTallyAppState extends State<PrivateTallyApp> {
  late bool _displaySplash;

  @override
  void initState() {
    super.initState();
    _displaySplash = widget.showSplash;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PRIVATE TALLY — Shop Accounting & Business Management',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: _displaySplash
          ? SplashScreen(
              onFinish: () {
                if (mounted) {
                  setState(() => _displaySplash = false);
                }
              },
            )
          : const AppScaffold(),
    );
  }
}


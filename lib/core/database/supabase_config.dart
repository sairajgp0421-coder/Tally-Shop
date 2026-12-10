import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized Supabase configuration layer prepared for Phase 2
class SupabaseConfig {
  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;

  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  /// Safe initialization check.
  /// Phase 1 prepares the client structure without requiring live credentials.
  static Future<void> initialize() async {
    final url = supabaseUrl;
    final anonKey = supabaseAnonKey;

    // Check if real credentials exist (not placeholder)
    if (url.isNotEmpty &&
        anonKey.isNotEmpty &&
        !url.contains('placeholder') &&
        !anonKey.contains('placeholder')) {
      try {
        await Supabase.initialize(
          url: url,
          // ignore: deprecated_member_use
          anonKey: anonKey,
        );
        _isInitialized = true;
      } catch (_) {
        _isInitialized = false;
      }
    } else {
      // Phase 1 offline/prepared mode
      _isInitialized = false;
    }
  }

  /// Direct accessor for the SupabaseClient (available in Phase 2)
  static SupabaseClient? get client {
    if (_isInitialized) {
      return Supabase.instance.client;
    }
    return null;
  }
}

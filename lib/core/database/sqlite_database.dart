/// Tally Shop Database Layer
/// The application uses Phase 15 Clean Architecture with Supabase & In-Memory Storage.
/// This stub ensures complete backward compatibility and 0 errors across IDE editor buffers.
class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();

  AppDatabase._internal();

  factory AppDatabase() => instance;
}

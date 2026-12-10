import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../domain/user_profile.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
}

class AppAuthState {
  final AuthStatus status;
  final UserProfile? user;
  final String? errorMessage;

  const AppAuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;

  AppAuthState copyWith({
    AuthStatus? status,
    UserProfile? user,
    String? errorMessage,
  }) {
    return AppAuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AppAuthState> {
  final IAuthRepository _authRepository;

  AuthNotifier(this._authRepository)
      : super(const AppAuthState(status: AuthStatus.initial)) {
    checkSession();
  }

  /// Initial Session Check
  Future<void> checkSession() async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final profile = await _authRepository.getCurrentUserProfile();
      if (profile != null && profile.isActive) {
        state = AppAuthState(
          status: AuthStatus.authenticated,
          user: profile,
        );
      } else {
        state = const AppAuthState(status: AuthStatus.unauthenticated);
      }
    } catch (_) {
      state = const AppAuthState(status: AuthStatus.unauthenticated);
    }
  }

  /// Login with Email & Password
  Future<bool> login(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final profile = await _authRepository.signIn(email: email, password: password);
      state = AppAuthState(
        status: AuthStatus.authenticated,
        user: profile,
      );
      return true;
    } catch (e) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  /// Logout
  Future<void> logout() async {
    state = state.copyWith(status: AuthStatus.loading);
    await _authRepository.signOut();
    state = const AppAuthState(status: AuthStatus.unauthenticated);
  }

  /// Forgot Password
  Future<bool> sendPasswordReset(String email) async {
    try {
      await _authRepository.resetPassword(email);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  /// Direct session set (useful for unit/widget testing)
  void setMockAuthenticated(UserProfile profile) {
    state = AppAuthState(status: AuthStatus.authenticated, user: profile);
  }
}

// Global Providers
final authRepositoryProvider = Provider<IAuthRepository>((ref) {
  return SupabaseAuthRepository();
});

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AppAuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthNotifier(repository);
});

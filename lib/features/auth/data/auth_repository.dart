import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../../../core/database/database_exception.dart';
import '../../../core/database/supabase_config.dart';
import '../domain/user_profile.dart';

abstract class IAuthRepository {
  Future<UserProfile> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<UserProfile?> getCurrentUserProfile();
  Stream<sb.AuthState>? get authStateChanges;
}

class SupabaseAuthRepository implements IAuthRepository {
  sb.SupabaseClient? get _client => SupabaseConfig.client;

  @override
  Stream<sb.AuthState>? get authStateChanges {
    return _client?.auth.onAuthStateChange;
  }

  @override
  Future<UserProfile> signIn({required String email, required String password}) async {
    final client = _client;

    // Offline / Development Mock Fallback if Supabase credentials are placeholders
    if (client == null) {
      if (password == 'wrongpassword') {
        throw const AuthenticationException('Invalid email or password. Please try again.');
      }
      if (email == 'inactive@shop.local') {
        throw const AuthenticationException('This user account is inactive. Please contact your administrator.');
      }
      if (email.contains('staff')) {
        return UserProfile(
          id: 'mock-staff-id',
          companyId: '00000000-0000-0000-0000-000000000001',
          fullName: 'Staff Member',
          email: email,
          role: UserRole.staff,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
      }
      return UserProfile(
        id: 'mock-owner-id',
        companyId: '00000000-0000-0000-0000-000000000001',
        fullName: 'Admin Owner',
        email: email,
        role: UserRole.owner,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthenticationException('Login failed: User identity not returned.');
      }

      // Fetch Profile from 'profiles' table
      final profile = await _fetchProfile(user.id);
      if (!profile.isActive) {
        await client.auth.signOut();
        throw const AuthenticationException('This user account is inactive. Please contact the shop owner.');
      }

      return profile;
    } on sb.AuthException catch (e) {
      throw AuthenticationException(e.message);
    } catch (e) {
      if (e is AppException) rethrow;
      throw UnknownException('Unexpected login error: $e');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {}
  }

  @override
  Future<void> resetPassword(String email) async {
    final client = _client;
    if (client == null) {
      // Mock success for offline mode
      return;
    }
    try {
      await client.auth.resetPasswordForEmail(email.trim());
    } on sb.AuthException catch (e) {
      throw AuthenticationException(e.message);
    } catch (e) {
      throw UnknownException('Password reset failed: $e');
    }
  }

  @override
  Future<UserProfile?> getCurrentUserProfile() async {
    final client = _client;
    if (client == null) {
      // Default to null in offline mode until explicit login
      return null;
    }
    final user = client.auth.currentUser;
    if (user == null) return null;

    try {
      return await _fetchProfile(user.id);
    } catch (_) {
      return null;
    }
  }

  Future<UserProfile> _fetchProfile(String userId) async {
    final client = _client!;
    final data = await client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    return UserProfile.fromJson(data);
  }
}

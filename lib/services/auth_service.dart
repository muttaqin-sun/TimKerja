import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';

class AuthService {
  /// Sign Up User Baru
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String name,
    required String role,
  }) async {
    return await supabase.auth.signUp(
      email: email,
      password: password,
      data: {'name': name, 'role': role},
    );
  }

  /// Sign In Email & Password
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  static Future<bool> signInWithGoogle() async {
    return await Supabase.instance.client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'io.supabase.timkerja://login-callback',
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// Kirim email berisi tautan reset kata sandi.
  static Future<void> resetPassword(String email) async {
    await supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: 'io.supabase.timkerja://login-callback',
    );
  }

  /// Log Out
  static Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  /// Ambil User yang sedang login
  static User? get currentUser => supabase.auth.currentUser;

  /// Cek apakah ada sesi aktif
  static bool get isAuthenticated => supabase.auth.currentSession != null;
}

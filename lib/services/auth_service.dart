import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _client = Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;

  Session? get currentSession => _client.auth.currentSession;

  /// Dispara a cada mudança de estado do login (signed in, signed out, etc).
  /// É o que o main.dart escuta para decidir AuthScreen x FeedScreen.
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// O username vai no `data` do signUp; o trigger `handle_new_user` (SQL)
  /// lê esse metadata e já cria a linha correspondente em public.profiles.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
  }) {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
  }

  Future<void> signOut() {
    return _client.auth.signOut();
  }
}

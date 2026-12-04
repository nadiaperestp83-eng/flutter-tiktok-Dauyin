/// Dados do seu projeto Supabase.
///
/// Pegue os dois valores em: Supabase Dashboard > Settings > API.
/// O "anon public key" é seguro para embutir no app — ele só tem acesso
/// ao que as policies de RLS liberarem (veja sql/supabase_setup.sql).
class SupabaseConfig {
  static const String url = 'https://SEU-PROJETO.supabase.co';
  static const String anonKey = 'SUA_ANON_KEY_PUBLICA_AQUI';
}

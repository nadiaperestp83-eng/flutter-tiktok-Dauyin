/// Dados do projeto Supabase, injetados em tempo de compilação — nunca
/// ficam escritos no código-fonte nem no repositório.
///
/// Vêm de `--dart-define=SUPABASE_URL=...` e `--dart-define=SUPABASE_ANON_KEY=...`,
/// que o workflow do GitHub Actions preenche a partir dos Secrets do repositório
/// (veja .github/workflows/android-build.yml).
///
/// Rodando local (flutter run), passe os mesmos defines na linha de comando:
///   flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=sua_anon_key
class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Falha cedo e com mensagem clara se alguém esquecer de passar os defines,
  /// em vez de deixar o Supabase.initialize() quebrar com um erro genérico.
  static void assertConfigured() {
    if (url.isEmpty || anonKey.isEmpty) {
      throw StateError(
        'SUPABASE_URL / SUPABASE_ANON_KEY não foram definidos. '
        'Rode com --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... '
        'ou confira os Secrets do GitHub Actions.',
      );
    }
  }
}

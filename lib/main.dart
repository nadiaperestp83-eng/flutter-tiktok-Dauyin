import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiktok_flutter/data/videos_supabase.dart' show feedCacheBoxName;
import 'package:tiktok_flutter/screens/auth_screen.dart';
import 'package:tiktok_flutter/screens/feed_screen.dart';
import 'package:tiktok_flutter/service_locator.dart';
import 'package:tiktok_flutter/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Cache local do feed (lib/data/videos_supabase.dart): mostra o que já
  // tinha na tela instantaneamente, sem esperar a rede, e atualiza depois.
  await Hive.initFlutter();
  await Hive.openBox(feedCacheBoxName);

  // Conexão com Supabase: login/cadastro, feed de vídeos e upload.
  SupabaseConfig.assertConfigured();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  setup();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<AuthState>(
        // Reage a login, cadastro e logout automaticamente.
        stream: supabase.auth.onAuthStateChange,
        builder: (context, snapshot) {
          final session = supabase.auth.currentSession;
          if (session != null) {
            return FeedScreen();
          }
          return const AuthScreen();
        },
      ),
    );
  }
}

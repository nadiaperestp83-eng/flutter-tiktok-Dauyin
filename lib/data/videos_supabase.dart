import 'package:hive_ce/hive_ce.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiktok_flutter/data/video.dart';

/// Nome da box do Hive onde o feed fica cacheado — a mesma que main.dart abre
/// com Hive.openBox(feedCacheBoxName) antes do app subir. Declarada aqui (e
/// não importada de main.dart) pra não criar import circular.
const feedCacheBoxName = 'feed_cache';

/// Substitui o antigo lib/data/videos_firebase.dart.
/// Busca o feed direto da tabela `videos` do Supabase (sql/supabase_setup.sql),
/// com o autor de cada vídeo vindo junto via o relacionamento com `profiles`,
/// e mantém uma cópia em cache local (Hive) pra não deixar a tela em branco
/// esperando a rede toda vez que o app abre.
class VideosAPI {
  static const _cacheKey = 'videos_v1';

  List<Video> listVideos = <Video>[];

  final SupabaseClient _client = Supabase.instance.client;

  VideosAPI() {
    // Síncrono: se já existe cache, listVideos já nasce preenchido —
    // é o que elimina a tela em branco/"Loading" infinito.
    listVideos = _readCache();
  }

  /// Busca a lista atual (rede) sem mexer em listVideos nem no cache.
  /// Use isto quando quiser só consultar; para atualizar o feed, use refresh().
  Future<List<Video>> getVideoList({int limit = 20}) async {
    final rows = await _client
        .from('videos')
        .select(
          'id, user_id, caption, video_url, thumbnail_url, likes_count, comments_count, created_at, profiles(username, avatar_url)',
        )
        .order('created_at', ascending: false)
        .limit(limit);

    final rowList = (rows as List)
        .cast<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    _writeCache(rowList);

    return rowList.map((row) => Video.fromSupabaseRow(row)).toList();
  }

  /// Busca do Supabase e substitui listVideos — aguardável, então quem chamar
  /// sabe exatamente quando os dados novos estão prontos (evita a race
  /// condition de tentar tocar um vídeo antes da lista estar populada).
  Future<void> refresh() async {
    listVideos = await getVideoList();
  }

  List<Video> _readCache() {
    try {
      final box = Hive.box(feedCacheBoxName);
      final raw = box.get(_cacheKey) as List?;
      if (raw == null) return <Video>[];
      return raw
          .cast<Map>()
          .map((row) => Video.fromSupabaseRow(Map<String, dynamic>.from(row)))
          .toList();
    } catch (_) {
      // Cache é best-effort: se der qualquer problema lendo, segue sem ele.
      return <Video>[];
    }
  }

  void _writeCache(List<Map<String, dynamic>> rows) {
    try {
      Hive.box(feedCacheBoxName).put(_cacheKey, rows);
    } catch (_) {
      // Idem: falha ao gravar cache não deve quebrar o feed.
    }
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiktok_flutter/data/video.dart';

/// Substitui o antigo lib/data/videos_firebase.dart.
/// Busca o feed direto da tabela `videos` do Supabase (sql/supabase_setup.sql),
/// com o autor de cada vídeo vindo junto via o relacionamento com `profiles`.
class VideosAPI {
  List<Video> listVideos = <Video>[];

  final SupabaseClient _client = Supabase.instance.client;

  VideosAPI() {
    load();
  }

  void load() async {
    listVideos = await getVideoList();
  }

  /// Igual a load(), mas aguardável — usado depois de publicar um vídeo novo
  /// pra recarregar o feed antes de notificar a UI.
  Future<void> refresh() async {
    listVideos = await getVideoList();
  }

  Future<List<Video>> getVideoList({int limit = 20}) async {
    final rows = await _client
        .from('videos')
        .select(
          'id, caption, video_url, thumbnail_url, likes_count, comments_count, created_at, profiles(username, avatar_url)',
        )
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List)
        .map((row) => Video.fromSupabaseRow(row as Map<String, dynamic>))
        .toList();
  }
}

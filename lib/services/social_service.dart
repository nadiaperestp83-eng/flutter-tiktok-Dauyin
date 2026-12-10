import 'package:supabase_flutter/supabase_flutter.dart';

/// Curtidas, seguidores e comentários — tudo que as ações do toolbar
/// e os perfis precisam (sql/supabase_setup_part2.sql).
class SocialService {
  final SupabaseClient _client = Supabase.instance.client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<bool> isLiked(String videoId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    final row = await _client
        .from('likes')
        .select('id')
        .eq('video_id', videoId)
        .eq('user_id', uid)
        .maybeSingle();
    return row != null;
  }

  /// Alterna curtida/descurtida e devolve o novo estado (true = curtiu agora).
  Future<bool> toggleLike(String videoId) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Usuário não autenticado.');

    final existing = await _client
        .from('likes')
        .select('id')
        .eq('video_id', videoId)
        .eq('user_id', uid)
        .maybeSingle();

    if (existing != null) {
      await _client.from('likes').delete().eq('id', existing['id'] as String);
      return false;
    } else {
      await _client.from('likes').insert({'video_id': videoId, 'user_id': uid});
      return true;
    }
  }

  Future<bool> isFollowing(String targetUserId) async {
    final uid = currentUserId;
    if (uid == null || uid == targetUserId) return false;
    final row = await _client
        .from('follows')
        .select()
        .eq('follower_id', uid)
        .eq('following_id', targetUserId)
        .maybeSingle();
    return row != null;
  }

  /// Alterna seguir/deixar de seguir e devolve o novo estado (true = seguindo agora).
  Future<bool> toggleFollow(String targetUserId) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Usuário não autenticado.');
    if (uid == targetUserId) return false; // não dá pra seguir a si mesmo

    final existing = await _client
        .from('follows')
        .select()
        .eq('follower_id', uid)
        .eq('following_id', targetUserId)
        .maybeSingle();

    if (existing != null) {
      await _client
          .from('follows')
          .delete()
          .eq('follower_id', uid)
          .eq('following_id', targetUserId);
      return false;
    } else {
      await _client.from('follows').insert({
        'follower_id': uid,
        'following_id': targetUserId,
      });
      return true;
    }
  }

  /// Busca TODOS os comentários do vídeo (raiz + respostas numa lista só —
  /// quem chama monta a árvore pelo campo parent_comment_id, ver
  /// CommentsSheet._buildTree). Inclui também se o usuário logado já
  /// curtiu cada um, pra não precisar de uma consulta por comentário.
  Future<List<Map<String, dynamic>>> getComments(String videoId) async {
    final rows = await _client
        .from('comments')
        .select(
          'id, content, created_at, parent_comment_id, likes_count, '
          'profiles(username, avatar_url)',
        )
        .eq('video_id', videoId)
        .order('created_at');

    final comments =
        (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();

    final uid = currentUserId;
    if (uid != null && comments.isNotEmpty) {
      final likedRows = await _client
          .from('comment_likes')
          .select('comment_id')
          .eq('user_id', uid)
          .inFilter('comment_id', comments.map((c) => c['id']).toList());
      final likedIds = (likedRows as List).map((r) => r['comment_id']).toSet();
      for (final c in comments) {
        c['liked_by_me'] = likedIds.contains(c['id']);
      }
    } else {
      for (final c in comments) {
        c['liked_by_me'] = false;
      }
    }

    return comments;
  }

  /// [parentCommentId] presente = é uma resposta a outro comentário.
  Future<void> addComment(
    String videoId,
    String content, {
    String? parentCommentId,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Usuário não autenticado.');
    await _client.from('comments').insert({
      'video_id': videoId,
      'user_id': uid,
      'content': content,
      if (parentCommentId != null) 'parent_comment_id': parentCommentId,
    });
  }

  /// Alterna curtida num comentário e devolve o novo estado.
  Future<bool> toggleCommentLike(String commentId) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Usuário não autenticado.');

    final existing = await _client
        .from('comment_likes')
        .select('id')
        .eq('comment_id', commentId)
        .eq('user_id', uid)
        .maybeSingle();

    if (existing != null) {
      await _client.from('comment_likes').delete().eq('id', existing['id'] as String);
      return false;
    } else {
      await _client
          .from('comment_likes')
          .insert({'comment_id': commentId, 'user_id': uid});
      return true;
    }
  }

  /// Seguidores, seguindo e soma de curtidas em todos os vídeos do usuário —
  /// usado tanto no próprio perfil quanto no perfil de outras pessoas.
  Future<({int followers, int following, int likes})> getProfileCounts(
    String userId,
  ) async {
    final followersRes = await _client
        .from('follows')
        .select('follower_id')
        .eq('following_id', userId)
        .count(CountOption.exact);

    final followingRes = await _client
        .from('follows')
        .select('following_id')
        .eq('follower_id', userId)
        .count(CountOption.exact);

    final videoRows =
        await _client.from('videos').select('likes_count').eq('user_id', userId);

    final totalLikes = (videoRows as List).fold<int>(
      0,
      (sum, row) => sum + ((row['likes_count'] as int?) ?? 0),
    );

    return (
      followers: followersRes.count,
      following: followingRes.count,
      likes: totalLikes,
    );
  }

  Future<List<Map<String, dynamic>>> getVideosByUser(String userId) async {
    final rows = await _client
        .from('videos')
        .select('id, thumbnail_url, video_url, caption')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }
}

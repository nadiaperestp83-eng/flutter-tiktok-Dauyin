import 'package:video_player/video_player.dart';

class Video {
  String id;
  String userId;
  String user;
  String userPic;
  String videoTitle;
  String songName;
  String likes;
  String comments;
  String url;

  VideoPlayerController? controller;

  Video({
    required this.id,
    required this.userId,
    required this.user,
    required this.userPic,
    required this.videoTitle,
    required this.songName,
    required this.likes,
    required this.comments,
    required this.url,
  });

  /// Monta um Video a partir de uma linha da tabela `videos` do Supabase,
  /// já com o relacionamento `profiles` (username, avatar_url) embutido
  /// pelo join feito em VideosAPI.getVideoList().
  factory Video.fromSupabaseRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return Video(
      id: row['id'].toString(),
      userId: row['user_id'].toString(),
      user: (profile?['username'] as String?) ?? 'usuário',
      userPic: (profile?['avatar_url'] as String?) ?? '',
      videoTitle: (row['caption'] as String?) ?? '',
      // A tabela `videos` não guarda nome de música; os vídeos aqui são
      // sempre do próprio usuário, então mostramos um rótulo fixo
      // (igual o TikTok faz com "Som original").
      songName: 'Som original',
      likes: (row['likes_count'] ?? 0).toString(),
      comments: (row['comments_count'] ?? 0).toString(),
      url: row['video_url'] as String,
    );
  }

  Future<Null> loadController() async {
    controller = VideoPlayerController.networkUrl(Uri.parse(url));
    await controller?.initialize();
    controller?.setLooping(true);
  }
}

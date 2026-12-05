import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:tiktok_flutter/screens/video_preview_screen.dart';
import 'package:tiktok_flutter/services/social_service.dart';

/// Perfil de QUALQUER usuário visto a partir de um vídeo (toque no avatar).
/// Diferente de ProfileScreen (que é sempre o usuário logado e tem logout),
/// esta tela é somente leitura e mostra um botão de seguir.
class UserProfileScreen extends StatefulWidget {
  final String userId;
  final String username;
  final String avatarUrl;

  const UserProfileScreen({
    Key? key,
    required this.userId,
    required this.username,
    required this.avatarUrl,
  }) : super(key: key);

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _service = SocialService();

  bool _loading = true;
  bool _isFollowing = false;
  bool _togglingFollow = false;
  int _followers = 0;
  int _following = 0;
  int _likes = 0;
  List<Map<String, dynamic>> _videos = [];

  bool get _isMyOwnProfile => widget.userId == _service.currentUserId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait<dynamic>([
      _service.getProfileCounts(widget.userId),
      _service.getVideosByUser(widget.userId),
      _service.isFollowing(widget.userId),
    ]);

    if (!mounted) return;
    final counts = results[0] as ({int followers, int following, int likes});
    setState(() {
      _followers = counts.followers;
      _following = counts.following;
      _likes = counts.likes;
      _videos = results[1] as List<Map<String, dynamic>>;
      _isFollowing = results[2] as bool;
      _loading = false;
    });
  }

  Future<void> _toggleFollow() async {
    setState(() => _togglingFollow = true);
    try {
      final nowFollowing = await _service.toggleFollow(widget.userId);
      if (!mounted) return;
      setState(() {
        _isFollowing = nowFollowing;
        _followers += nowFollowing ? 1 : -1;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao seguir: $e')));
    } finally {
      if (mounted) setState(() => _togglingFollow = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.black12)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.arrow_back_ios),
                  ),
                  Text(
                    '@${widget.username}',
                    style:
                        const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 24),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      child: Column(
                        children: [
                          const SizedBox(height: 15),
                          ClipOval(
                            child: CachedNetworkImage(
                              imageUrl: widget.avatarUrl,
                              height: 100,
                              width: 100,
                              placeholder: (context, url) =>
                                  const CircularProgressIndicator(),
                              errorWidget: (context, url, error) =>
                                  const Icon(Icons.person, size: 60),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '@${widget.username}',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _statColumn(_following.toString(), 'Seguindo'),
                              _divider(),
                              _statColumn(_followers.toString(), 'Seguidores'),
                              _divider(),
                              _statColumn(_likes.toString(), 'Curtidas'),
                            ],
                          ),
                          const SizedBox(height: 15),
                          if (!_isMyOwnProfile)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 40),
                              child: SizedBox(
                                width: double.infinity,
                                height: 44,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isFollowing
                                        ? Colors.grey[300]
                                        : Colors.pink[500],
                                  ),
                                  onPressed:
                                      _togglingFollow ? null : _toggleFollow,
                                  child: Text(
                                    _isFollowing ? 'Seguindo' : 'Seguir',
                                    style: TextStyle(
                                      color: _isFollowing
                                          ? Colors.black87
                                          : Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          _videoGrid(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statColumn(String value, String label) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _divider() => Container(
        color: Colors.black54,
        width: 1,
        height: 15,
        margin: const EdgeInsets.symmetric(horizontal: 15),
      );

  Widget _videoGrid() {
    if (_videos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Text('Nenhum vídeo publicado ainda.'),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
        childAspectRatio: 9 / 16,
      ),
      itemCount: _videos.length,
      itemBuilder: (context, index) {
        final item = _videos[index];
        final thumb = item['thumbnail_url'] as String?;
        final videoUrl = item['video_url'] as String?;
        return GestureDetector(
          onTap: videoUrl == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VideoPreviewScreen(
                        videoUrl: videoUrl,
                        caption: item['caption'] as String?,
                      ),
                    ),
                  ),
          child: Container(
            color: Colors.black12,
            child: (thumb != null && thumb.isNotEmpty)
                ? CachedNetworkImage(imageUrl: thumb, fit: BoxFit.cover)
                : const Icon(Icons.videocam, color: Colors.black26),
          ),
        );
      },
    );
  }
}

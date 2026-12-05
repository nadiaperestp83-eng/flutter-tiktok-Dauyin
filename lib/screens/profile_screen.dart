import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tiktok_flutter/screens/video_preview_screen.dart';
import 'package:tiktok_flutter/services/auth_service.dart';
import 'package:tiktok_flutter/services/social_service.dart';

/// Perfil do usuário LOGADO: dados reais (username/avatar), contagens reais
/// (seguindo/seguidores/curtidas) e os vídeos que ele mesmo publicou, além
/// do botão de logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _social = SocialService();
  final _client = Supabase.instance.client;

  bool _loading = true;
  String _username = '';
  String _avatarUrl = '';
  int _followers = 0;
  int _following = 0;
  int _likes = 0;
  List<Map<String, dynamic>> _videos = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _social.currentUserId;
    if (uid == null) return;

    final results = await Future.wait<dynamic>([
      _client.from('profiles').select('username, avatar_url').eq('id', uid).single(),
      _social.getProfileCounts(uid),
      _social.getVideosByUser(uid),
    ]);

    if (!mounted) return;
    final profile = results[0] as Map<String, dynamic>;
    final counts = results[1] as ({int followers, int following, int likes});
    setState(() {
      _username = (profile['username'] as String?) ?? 'usuário';
      _avatarUrl = (profile['avatar_url'] as String?) ?? '';
      _followers = counts.followers;
      _following = counts.following;
      _likes = counts.likes;
      _videos = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da conta'),
        content: const Text('Tem certeza que deseja sair?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _authService.signOut();
      // O StreamBuilder no main.dart detecta o logout e volta pro AuthScreen
      // sozinho, não precisa navegar manualmente daqui.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: Colors.black12)),
                      ),
                      padding:
                          const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox(width: 24),
                          Text(
                            '@$_username',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          Builder(
                            builder: (context) => IconButton(
                              icon: const Icon(Icons.logout),
                              tooltip: 'Sair da conta',
                              onPressed: () => _confirmSignOut(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),
                    ClipOval(
                      child: CachedNetworkImage(
                        imageUrl: _avatarUrl,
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
                      '@$_username',
                      style:
                          const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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
                    const SizedBox(height: 25),
                    _videoGrid(),
                  ],
                ),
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
        child: Text('Você ainda não publicou nenhum vídeo.'),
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

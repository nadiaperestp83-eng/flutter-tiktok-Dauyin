import 'package:flutter/material.dart';
import 'package:tiktok_flutter/services/social_service.dart';

/// Bottom sheet de comentários de um vídeo, com resposta em thread (um
/// nível) e curtida por comentário. Abra com:
///   showModalBottomSheet(
///     context: context,
///     isScrollControlled: true,
///     backgroundColor: Colors.transparent,
///     builder: (_) => CommentsSheet(videoId: video.id, onCountChanged: ...),
///   );
class CommentsSheet extends StatefulWidget {
  final String videoId;
  final ValueChanged<int>? onCountChanged;

  const CommentsSheet({Key? key, required this.videoId, this.onCountChanged})
      : super(key: key);

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _service = SocialService();
  final _controller = TextEditingController();

  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  String? _replyingToId;
  String? _replyingToUsername;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await _service.getComments(widget.videoId);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _loading = false;
      });
      // Conta só os comentários raiz + respostas, ou seja, todos — igual ao
      // "N comentários" que o Instagram/TikTok mostram.
      widget.onCountChanged?.call(_comments.length);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar os comentários.';
      });
    }
  }

  void _startReply(Map<String, dynamic> comment) {
    final profile = comment['profiles'] as Map<String, dynamic>?;
    setState(() {
      _replyingToId = comment['id'] as String;
      _replyingToUsername = (profile?['username'] as String?) ?? 'usuário';
    });
  }

  void _cancelReply() {
    setState(() {
      _replyingToId = null;
      _replyingToUsername = null;
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await _service.addComment(
        widget.videoId,
        text,
        parentCommentId: _replyingToId,
      );
      _controller.clear();
      _cancelReply();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao comentar: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> comment) async {
    final id = comment['id'] as String;
    final wasLiked = comment['liked_by_me'] as bool? ?? false;
    // Atualização otimista — responde na hora, sem esperar a rede.
    setState(() {
      comment['liked_by_me'] = !wasLiked;
      comment['likes_count'] =
          ((comment['likes_count'] as int? ?? 0) + (wasLiked ? -1 : 1))
              .clamp(0, 1 << 30);
    });
    try {
      final liked = await _service.toggleCommentLike(id);
      if (!mounted) return;
      setState(() => comment['liked_by_me'] = liked);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        comment['liked_by_me'] = wasLiked;
        comment['likes_count'] =
            ((comment['likes_count'] as int? ?? 0) + (wasLiked ? 1 : -1))
                .clamp(0, 1 << 30);
      });
    }
  }

  List<Map<String, dynamic>> get _rootComments =>
      _comments.where((c) => c['parent_comment_id'] == null).toList();

  List<Map<String, dynamic>> _repliesOf(String commentId) => _comments
      .where((c) => c['parent_comment_id'] == commentId)
      .toList();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF121212),
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${_comments.length} comentários',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Divider(color: Colors.white12, height: 20),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white54))
                    : _error != null
                        ? Center(
                            child: Text(_error!,
                                style: const TextStyle(color: Colors.white54)))
                        : _rootComments.isEmpty
                            ? const Center(
                                child: Text('Seja o primeiro a comentar',
                                    style: TextStyle(color: Colors.white54)))
                            : ListView.builder(
                                controller: scrollController,
                                itemCount: _rootComments.length,
                                itemBuilder: (context, index) {
                                  final root = _rootComments[index];
                                  final replies = _repliesOf(root['id'] as String);
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _commentTile(root),
                                      ...replies.map(
                                        (r) => _commentTile(r, isReply: true),
                                      ),
                                    ],
                                  );
                                },
                              ),
              ),
              if (_replyingToId != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: Colors.white10,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Respondendo a @$_replyingToUsername',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ),
                      GestureDetector(
                        onTap: _cancelReply,
                        child: const Icon(Icons.close,
                            color: Colors.white54, size: 16),
                      ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: _replyingToId != null
                                ? 'Escreva uma resposta...'
                                : 'Adicione um comentário...',
                            hintStyle: const TextStyle(color: Colors.white38),
                            filled: true,
                            fillColor: Colors.white10,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: _sending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white70),
                              )
                            : const Icon(Icons.send, color: Colors.pinkAccent),
                        onPressed: _sending ? null : _send,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _commentTile(Map<String, dynamic> comment, {bool isReply = false}) {
    final profile = comment['profiles'] as Map<String, dynamic>?;
    final avatarUrl = profile?['avatar_url'] as String?;
    final liked = comment['liked_by_me'] as bool? ?? false;
    final likes = comment['likes_count'] as int? ?? 0;

    return Padding(
      padding: EdgeInsets.only(left: isReply ? 56 : 16, right: 16, top: 6, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: isReply ? 14 : 18,
            backgroundColor: Colors.white24,
            backgroundImage:
                (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
            child: (avatarUrl == null || avatarUrl.isEmpty)
                ? const Icon(Icons.person, color: Colors.white70, size: 16)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@${profile?['username'] ?? 'usuário'}',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  comment['content'] as String? ?? '',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 4),
                if (!isReply)
                  GestureDetector(
                    onTap: () => _startReply(comment),
                    child: const Text(
                      'Responder',
                      style: TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _toggleLike(comment),
            child: Column(
              children: [
                Icon(
                  liked ? Icons.favorite : Icons.favorite_border,
                  size: 16,
                  color: liked ? Colors.pinkAccent : Colors.white38,
                ),
                const SizedBox(height: 2),
                Text(
                  likes.toString(),
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

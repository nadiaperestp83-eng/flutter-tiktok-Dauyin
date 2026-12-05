import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Tela simples de reprodução de UM vídeo, aberta ao tocar numa miniatura
/// na grade do perfil (próprio ou de outro usuário).
class VideoPreviewScreen extends StatefulWidget {
  final String videoUrl;
  final String? caption;

  const VideoPreviewScreen({Key? key, required this.videoUrl, this.caption})
      : super(key: key);

  @override
  State<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends State<VideoPreviewScreen> {
  late final VideoPlayerController _controller;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.setLooping(true);
      _controller.play();
    }).catchError((e) {
      if (!mounted) return;
      setState(() => _error = 'Não foi possível reproduzir este vídeo.');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: widget.caption != null && widget.caption!.isNotEmpty
            ? Text(widget.caption!, overflow: TextOverflow.ellipsis)
            : null,
      ),
      body: Center(
        child: _error != null
            ? Text(_error!, style: const TextStyle(color: Colors.white54))
            : !_ready
                ? const CircularProgressIndicator(color: Colors.white)
                : GestureDetector(
                    onTap: () {
                      setState(() {
                        _controller.value.isPlaying
                            ? _controller.pause()
                            : _controller.play();
                      });
                    },
                    child: AspectRatio(
                      aspectRatio: _controller.value.aspectRatio,
                      child: VideoPlayer(_controller),
                    ),
                  ),
      ),
    );
  }
}

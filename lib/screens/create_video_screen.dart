import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:tiktok_flutter/screens/feed_viewmodel.dart';
import 'package:tiktok_flutter/services/video_upload_service.dart';

/// Etapa final de publicação: recebe o vídeo já gravado/escolhido pela
/// RecordVideoScreen, pede a legenda e sobe pro Supabase.
class CreateVideoScreen extends StatefulWidget {
  final String videoPath;

  const CreateVideoScreen({Key? key, required this.videoPath}) : super(key: key);

  @override
  State<CreateVideoScreen> createState() => _CreateVideoScreenState();
}

class _CreateVideoScreenState extends State<CreateVideoScreen> {
  final _uploadService = VideoUploadService();
  final _captionController = TextEditingController();

  bool _isUploading = false;
  String _statusText = '';
  double _progress = 0.0;
  String? _errorMessage;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    try {
      await _uploadService.compressAndUpload(
        videoPath: widget.videoPath,
        caption: _captionController.text.trim(),
        onProgress: (step, progress) {
          if (!mounted) return;
          setState(() {
            _statusText = step;
            _progress = progress;
          });
        },
      );

      // Recarrega o feed com o vídeo recém-publicado.
      await GetIt.instance<FeedViewModel>().refreshVideos();

      // Volta direto pro feed, fechando também a tela de câmera.
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Falha ao publicar: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Nova publicação'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.greenAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.videoPath.split('/').last,
                      style: const TextStyle(color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _captionController,
              enabled: !_isUploading,
              style: const TextStyle(color: Colors.white),
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Escreva uma legenda...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: Colors.white10,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_isUploading) ...[
              LinearProgressIndicator(value: _progress == 0 ? null : _progress),
              const SizedBox(height: 8),
              Text(_statusText, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
            ],
            if (_errorMessage != null) ...[
              Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent)),
              const SizedBox(height: 16),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.pink[500]),
              onPressed: _isUploading ? null : _publish,
              child: Text(_isUploading ? 'Publicando...' : 'Publicar'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:tiktok_flutter/screens/create_video_screen.dart';
import 'package:tiktok_flutter/services/video_effects_service.dart';

/// Etapa entre gravar/escolher o vídeo e publicar: aqui dá pra aplicar um
/// filtro de cor e escolher uma música da própria biblioteca do aparelho.
class EditVideoScreen extends StatefulWidget {
  final String videoPath;

  const EditVideoScreen({Key? key, required this.videoPath}) : super(key: key);

  @override
  State<EditVideoScreen> createState() => _EditVideoScreenState();
}

class _EditVideoScreenState extends State<EditVideoScreen> {
  final _effects = VideoEffectsService();
  late final VideoPlayerController _controller;

  bool _ready = false;
  bool _processing = false;
  VideoColorFilter _filter = VideoColorFilter.none;

  String? _musicPath;
  String? _musicName;
  bool _pickingMusic = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.videoPath));
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.setLooping(true);
      _controller.play();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickMusic() async {
    setState(() => _pickingMusic = true);
    try {
      final file = await FilePicker.pickFile(type: FileType.audio);
      if (file?.path != null) {
        setState(() {
          _musicPath = file!.path;
          _musicName = file.name;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir seus áudios: $e')),
      );
    } finally {
      if (mounted) setState(() => _pickingMusic = false);
    }
  }

  void _removeMusic() {
    setState(() {
      _musicPath = null;
      _musicName = null;
    });
  }

  Future<void> _continue() async {
    setState(() => _processing = true);
    try {
      final processedPath = await _effects.applyEffects(
        inputPath: widget.videoPath,
        filter: _filter,
        musicPath: _musicPath,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CreateVideoScreen(videoPath: processedPath),
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Widget _videoPreview() {
    final player = AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: VideoPlayer(_controller),
    );
    final matrix = _filter.previewMatrix;
    if (matrix == null) return player;
    return ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: player);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Editar'),
      ),
      body: _processing
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 12),
                  Text('Aplicando efeitos...',
                      style: TextStyle(color: Colors.white70)),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: !_ready
                        ? const CircularProgressIndicator(color: Colors.white)
                        : _videoPreview(),
                  ),
                ),
                _buildFilterPicker(),
                const Divider(color: Colors.white12, height: 1),
                _buildMusicPicker(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style:
                          ElevatedButton.styleFrom(backgroundColor: Colors.pink[500]),
                      onPressed: _continue,
                      child: const Text('Avançar'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterPicker() {
    return SizedBox(
      height: 90,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: VideoColorFilter.values.map((f) {
          final selected = f == _filter;
          return GestureDetector(
            onTap: () => setState(() => _filter = f),
            child: Container(
              width: 70,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? Colors.pinkAccent : Colors.white24,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.filter_vintage,
                      color: selected ? Colors.pinkAccent : Colors.white70),
                  const SizedBox(height: 4),
                  Text(
                    f.label,
                    style: TextStyle(
                      color: selected ? Colors.pinkAccent : Colors.white70,
                      fontSize: 10,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMusicPicker() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.music_note, color: Colors.white70, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: _musicName == null
                ? const Text(
                    'Nenhuma música escolhida',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  )
                : Text(
                    _musicName!,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          if (_musicName != null)
            TextButton(
              onPressed: _removeMusic,
              child: const Text('Remover'),
            ),
          TextButton.icon(
            onPressed: _pickingMusic ? null : _pickMusic,
            icon: _pickingMusic
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.library_music, size: 18),
            label: Text(_musicName == null ? 'Escolher música' : 'Trocar'),
          ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:tiktok_flutter/screens/create_video_screen.dart';
import 'package:tiktok_flutter/services/video_effects_service.dart';

/// Um texto (ou emoji — o teclado do celular já tem emoji, não precisa de
/// seletor à parte) solto sobre o vídeo, arrastável com o dedo.
class _OverlayTextItem {
  String text;
  Offset position;
  Color color;

  _OverlayTextItem({
    required this.text,
    required this.position,
    this.color = Colors.white,
  });
}

/// Etapa entre gravar/escolher o vídeo e publicar: filtro de cor, texto e
/// emoji soltos sobre o vídeo, e música da própria biblioteca do aparelho.
/// Vale igual pra vídeo gravado na hora ou importado da galeria.
class EditVideoScreen extends StatefulWidget {
  final String videoPath;

  const EditVideoScreen({Key? key, required this.videoPath}) : super(key: key);

  @override
  State<EditVideoScreen> createState() => _EditVideoScreenState();
}

class _EditVideoScreenState extends State<EditVideoScreen> {
  final _effects = VideoEffectsService();
  final _overlayKey = GlobalKey();
  late final VideoPlayerController _controller;

  bool _ready = false;
  bool _processing = false;
  VideoColorFilter _filter = VideoColorFilter.none;

  String? _musicPath;
  String? _musicName;
  bool _pickingMusic = false;

  final List<_OverlayTextItem> _overlays = [];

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

  Future<void> _addTextDialog() async {
    final controller = TextEditingController();
    final result = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Adicionar texto'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            placeholder: 'Escreva algo... 😀 emoji vale também!',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );

    if (result != null && result.trim().isNotEmpty) {
      setState(() {
        _overlays.add(_OverlayTextItem(
          text: result.trim(),
          // Começa mais ou menos no centro do preview.
          position: const Offset(60, 150),
        ));
      });
    }
  }

  void _removeOverlay(_OverlayTextItem item) {
    setState(() => _overlays.remove(item));
  }

  /// Captura só a camada de texto/emoji (sem o vídeo por baixo) como um PNG
  /// transparente do EXATO tamanho em pixels do vídeo, pra o FFmpeg
  /// sobrepor certinho, do jeito que apareceu na tela.
  Future<String?> _renderOverlayPng() async {
    if (_overlays.isEmpty) return null;

    final boundary = _overlayKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final videoSize = _controller.value.size;
    final pixelRatio = videoSize.width / boundary.size.width;

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final tempDir = await getTemporaryDirectory();
    final file = File(
        '${tempDir.path}/overlay_${DateTime.now().microsecondsSinceEpoch}.png');
    await file.writeAsBytes(byteData.buffer.asUint8List());
    return file.path;
  }

  Future<void> _continue() async {
    setState(() => _processing = true);
    try {
      final overlayPath = await _renderOverlayPng();
      final processedPath = await _effects.applyEffects(
        inputPath: widget.videoPath,
        filter: _filter,
        musicPath: _musicPath,
        overlayImagePath: overlayPath,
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

  Widget _videoLayer() {
    final player = AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: VideoPlayer(_controller),
    );
    final matrix = _filter.previewMatrix;
    if (matrix == null) return player;
    return ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: player);
  }

  Widget _overlayLayer() {
    return RepaintBoundary(
      key: _overlayKey,
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          clipBehavior: Clip.none,
          children: _overlays.map((item) {
            return Positioned(
              left: item.position.dx,
              top: item.position.dy,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() => item.position += details.delta);
                },
                onLongPress: () => _removeOverlay(item),
                child: Text(
                  item.text,
                  style: TextStyle(
                    color: item.color,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    shadows: const [
                      Shadow(color: Colors.black87, blurRadius: 6),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Editar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_fields),
            tooltip: 'Adicionar texto/emoji',
            onPressed: _addTextDialog,
          ),
        ],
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
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              _videoLayer(),
                              _overlayLayer(),
                            ],
                          ),
                  ),
                ),
                if (_overlays.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Arraste o texto pra posicionar. Segure e solte pra apagar.',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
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

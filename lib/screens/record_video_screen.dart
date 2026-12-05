import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tiktok_flutter/screens/edit_video_screen.dart';

/// Tela de gravação própria, no estilo da câmera nativa do TikTok:
/// preview ao vivo, virar câmera, flash, botão de gravar com anel de
/// progresso e limite automático de 15 segundos, e atalho pra galeria.
class RecordVideoScreen extends StatefulWidget {
  const RecordVideoScreen({Key? key}) : super(key: key);

  @override
  State<RecordVideoScreen> createState() => _RecordVideoScreenState();
}

class _RecordVideoScreenState extends State<RecordVideoScreen> {
  static const maxDuration = Duration(seconds: 15);

  List<CameraDescription> _cameras = [];
  CameraController? _controller;
  int _cameraIndex = 0;
  bool _isRecording = false;
  bool _flashOn = false;
  Duration _elapsed = Duration.zero;
  Timer? _timer;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _setupCamera();
  }

  Future<void> _setupCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() => _errorMessage = 'Nenhuma câmera encontrada neste aparelho.');
        return;
      }
      // Prefere a câmera traseira pra começar, igual ao TikTok.
      final backIndex = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      await _openCamera(backIndex >= 0 ? backIndex : 0);
    } catch (e) {
      setState(() => _errorMessage = 'Não foi possível abrir a câmera: $e');
    }
  }

  Future<void> _openCamera(int index) async {
    final previous = _controller;
    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: true,
    );
    try {
      await controller.initialize();
      await previous?.dispose();
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _cameraIndex = index;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() => _errorMessage =
          'Sem permissão de câmera/microfone. Autorize nas configurações do app. ($e)');
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _isRecording) return;
    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    await _openCamera(nextIndex);
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || _isRecording) return;
    _flashOn = !_flashOn;
    await controller.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
    setState(() {});
  }

  Future<void> _startRecording() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isRecording) {
      return;
    }
    try {
      await controller.prepareForVideoRecording();
      await controller.startVideoRecording();
      setState(() {
        _isRecording = true;
        _elapsed = Duration.zero;
      });
      _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        setState(() => _elapsed += const Duration(milliseconds: 100));
        if (_elapsed >= maxDuration) {
          _stopRecording();
        }
      });
    } catch (e) {
      setState(() => _errorMessage = 'Não foi possível gravar: $e');
    }
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    final controller = _controller;
    if (controller == null || !_isRecording) return;
    try {
      final file = await controller.stopVideoRecording();
      if (!mounted) return;
      setState(() => _isRecording = false);
      _goToCaptionStep(file.path);
    } catch (e) {
      setState(() {
        _isRecording = false;
        _errorMessage = 'Falha ao finalizar a gravação: $e';
      });
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isRecording) return;
    final file = await ImagePicker().pickVideo(
      source: ImageSource.gallery,
      maxDuration: maxDuration,
    );
    if (file != null) {
      _goToCaptionStep(file.path);
    }
  }

  void _goToCaptionStep(String path) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => EditVideoScreen(videoPath: path)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final progress = _elapsed.inMilliseconds / maxDuration.inMilliseconds;
    final remainingSeconds = (maxDuration - _elapsed).inMilliseconds / 1000;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: controller != null && controller.value.isInitialized
                  ? Center(child: CameraPreview(controller))
                  : Center(
                      child: _errorMessage != null
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : const CircularProgressIndicator(color: Colors.white),
                    ),
            ),
            // Topo: fechar + contagem regressiva enquanto grava.
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  if (_isRecording)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${remainingSeconds.ceil()}s',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            // Lado direito: virar câmera / flash — igual ao layout do TikTok.
            Positioned(
              right: 12,
              top: 70,
              child: Column(
                children: [
                  _sideButton(Icons.flip_camera_ios, 'Virar', _flipCamera),
                  const SizedBox(height: 28),
                  _sideButton(
                    _flashOn ? Icons.flash_on : Icons.flash_off,
                    _flashOn ? 'Ativado' : 'Desativado',
                    _toggleFlash,
                  ),
                ],
              ),
            ),
            // Rodapé: galeria ("Carregar") | botão de gravar (anel até 15s).
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _galleryButton(),
                  GestureDetector(
                    onTap: _isRecording ? _stopRecording : _startRecording,
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 84,
                            height: 84,
                            child: CircularProgressIndicator(
                              value: _isRecording ? progress.clamp(0.0, 1.0) : 0,
                              strokeWidth: 4,
                              backgroundColor: Colors.white24,
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.redAccent),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape:
                                  _isRecording ? BoxShape.rectangle : BoxShape.circle,
                              borderRadius:
                                  _isRecording ? BorderRadius.circular(14) : null,
                              color: Colors.redAccent,
                              border: Border.all(color: Colors.white, width: 4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 56),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sideButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 26),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _galleryButton() {
    return GestureDetector(
      onTap: _isRecording ? null : _pickFromGallery,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.image, color: Colors.white),
          ),
          const SizedBox(height: 4),
          const Text('Carregar', style: TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}

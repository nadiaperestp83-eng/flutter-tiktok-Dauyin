import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// Import de compatibilidade: mesma API do video_compress original,
// só que mantida (video_compress_next).
import 'package:video_compress_next/video_compress.dart';

class VideoUploadService {
  final SupabaseClient _client = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  static const _maxDuration = Duration(seconds: 60);

  Future<XFile?> pickFromGallery() {
    return _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: _maxDuration,
    );
  }

  Future<XFile?> recordWithCamera() {
    return _picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: _maxDuration,
    );
  }

  /// Comprime o vídeo, gera a capa, sobe os dois arquivos pro Storage
  /// (buckets `videos` e `thumbnails`) e grava a linha na tabela `videos`.
  /// [onProgress] recebe uma mensagem de etapa e um valor de 0.0 a 1.0.
  Future<void> compressAndUpload({
    required String videoPath,
    required String caption,
    void Function(String step, double progress)? onProgress,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Usuário não autenticado.');
    }

    final originalSizeBytes = await File(videoPath).length();
    final originalSizeMB = originalSizeBytes / (1024 * 1024);

    String compressedPath;
    if (originalSizeMB < 3) {
      // Já é pequeno (vídeo curto de 15s, bitrate baixo) — recomprimir só
      // gastaria tempo/bateria à toa pra economizar quase nada. Sobe como
      // está.
      compressedPath = videoPath;
      onProgress?.call(
        'Vídeo já é leve (${originalSizeMB.toStringAsFixed(1)}MB) — pulando compressão...',
        0.3,
      );
    } else {
      // Quanto mais pesado o arquivo original, mais agressiva a compressão —
      // um vídeo de celular em 4K/60fps ganha muito mais com uma qualidade
      // mais baixa do que um que já veio razoável.
      final quality = originalSizeMB > 25
          ? VideoQuality.LowQuality
          : VideoQuality.MediumQuality;

      onProgress?.call('Comprimindo vídeo...', 0.0);
      final subscription = VideoCompress.compressProgress$.subscribe((progress) {
        onProgress?.call('Comprimindo vídeo...', (progress / 100).clamp(0.0, 1.0));
      });

      MediaInfo? info;
      try {
        info = await VideoCompress.compressVideo(
          videoPath,
          quality: quality,
          deleteOrigin: false,
          includeAudio: true,
        );
      } finally {
        subscription.unsubscribe();
      }

      compressedPath = info?.path ?? videoPath;

      final compressedSizeBytes = info?.filesize ?? await File(compressedPath).length();
      final compressedSizeMB = compressedSizeBytes / (1024 * 1024);
      final reductionPct = originalSizeMB > 0
          ? (100 - (compressedSizeMB / originalSizeMB * 100)).clamp(0, 100)
          : 0;
      onProgress?.call(
        '${originalSizeMB.toStringAsFixed(1)}MB → ${compressedSizeMB.toStringAsFixed(1)}MB '
        '(-${reductionPct.toStringAsFixed(0)}%)',
        0.3,
      );
    }

    onProgress?.call('Gerando capa...', 0.3);
    final thumbnailFile = await VideoCompress.getFileThumbnail(
      compressedPath,
      quality: 60,
    );

    // Caminho "<uid>/<arquivo>" é o que a policy de Storage espera
    // (storage.foldername(name)[1] = uid do dono) — veja sql/supabase_setup.sql.
    final fileId = DateTime.now().microsecondsSinceEpoch.toString();
    final videoStoragePath = '$userId/$fileId.mp4';
    final thumbStoragePath = '$userId/$fileId.jpg';

    onProgress?.call('Enviando vídeo...', 0.5);
    await _client.storage.from('videos').upload(
          videoStoragePath,
          File(compressedPath),
          fileOptions: const FileOptions(contentType: 'video/mp4'),
        );

    onProgress?.call('Enviando capa...', 0.8);
    await _client.storage.from('thumbnails').upload(
          thumbStoragePath,
          thumbnailFile,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );

    final videoUrl = _client.storage.from('videos').getPublicUrl(videoStoragePath);
    final thumbnailUrl =
        _client.storage.from('thumbnails').getPublicUrl(thumbStoragePath);

    onProgress?.call('Publicando...', 0.95);
    await _client.from('videos').insert({
      'user_id': userId,
      'video_url': videoUrl,
      'thumbnail_url': thumbnailUrl,
      'caption': caption,
    });

    await VideoCompress.deleteAllCache();
    onProgress?.call('Pronto!', 1.0);
  }
}

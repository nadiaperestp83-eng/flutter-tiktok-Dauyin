import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Cache local dos arquivos de vídeo do feed. O objetivo é só um: quando o
/// usuário chegar no próximo vídeo, ele já estar baixado no aparelho, pra
/// tocar na hora mesmo com 4G/5G instável — em vez de começar a bufferizar
/// (ou falhar) na hora do swipe.
class VideoCacheService {
  VideoCacheService._();
  static final VideoCacheService instance = VideoCacheService._();

  final CacheManager _cacheManager = CacheManager(
    Config(
      'tiktokFlutterVideoCache',
      // Vídeo é pesado — não guarda mais que uns poucos de cada vez nem por
      // muito tempo, só o suficiente pra cobrir o scroll do feed.
      stalePeriod: const Duration(hours: 6),
      maxNrOfCacheObjects: 15,
    ),
  );

  /// Verifica se o vídeo já está em cache local, SEM baixar nada. Use isso
  /// na hora de montar o VideoPlayerController: se vier um File, toca
  /// direto do disco; se vier null, cai pro streaming normal da URL.
  Future<File?> getCachedFileIfExists(String url) async {
    try {
      final info = await _cacheManager.getFileFromCache(url);
      return info?.file;
    } catch (_) {
      return null;
    }
  }

  /// Baixa e guarda em cache em segundo plano — "fire and forget": não
  /// bloqueia a reprodução do vídeo atual. Se falhar (sem rede, etc.), o
  /// próximo vídeo simplesmente volta a tocar direto da rede, sem erro
  /// visível pro usuário.
  void prefetch(String url) {
    _cacheManager.downloadFile(url).catchError((_) {
      return null;
    });
  }
}

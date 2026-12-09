import 'package:flutter/services.dart';
import 'package:tiktok_flutter/data/videos_supabase.dart';
import 'package:tiktok_flutter/services/video_cache_service.dart';
import 'package:stacked/stacked.dart';
import 'package:video_player/video_player.dart';

class FeedViewModel extends BaseViewModel {
  VideoPlayerController? controller;
  VideosAPI? videoSource;

  int prevVideo = 0;

  int actualScreen = 0;

  /// true enquanto a primeira busca do feed está em andamento (sem nada em
  /// cache ainda pra mostrar). A UI usa isso pra diferenciar "carregando" de
  /// "deu erro" de "está vazio mesmo".
  bool isLoadingFeed = true;

  /// Mensagem de erro da última tentativa de carregar o feed, se houver.
  /// Fica null quando carrega com sucesso.
  String? feedError;

  FeedViewModel() {
    // Síncrono: se havia cache do Hive, videoSource.listVideos já nasce
    // preenchido aqui, então _bootstrap() já consegue carregar o vídeo 0/1
    // na hora, sem esperar a rede.
    videoSource = VideosAPI();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (videoSource!.listVideos.isEmpty) {
      // Primeira vez (sem cache ainda): não tem o que mostrar, então espera
      // a resposta do Supabase antes de tentar carregar qualquer vídeo.
      await ensureFeedLoaded();
    } else {
      isLoadingFeed = false;
      // Já tem cache pra mostrar: atualiza em paralelo, sem travar a tela,
      // e notifica quando a versão fresca chegar.
      refreshVideos();
    }
    await loadVideo(0);
    await loadVideo(1);
    notifyListeners();
  }

  /// Busca o feed do Supabase se ainda não tiver nada carregado — com
  /// tratamento de erro de verdade. Antes, uma falha na primeira tentativa
  /// (ex.: sem internet no instante exato em que o app abriu) deixava a
  /// tela presa em preto pra sempre, porque só havia UMA tentativa, feita
  /// uma única vez no construtor. Chame isto de novo (ex.: ao reabrir o
  /// app, ou um botão de "tentar de novo") pra repetir a tentativa.
  Future<void> ensureFeedLoaded() async {
    if (videoSource!.listVideos.isNotEmpty) {
      isLoadingFeed = false;
      return;
    }
    isLoadingFeed = true;
    feedError = null;
    notifyListeners();
    try {
      await videoSource!.refresh();
      feedError = null;
    } catch (e) {
      feedError = 'Não foi possível carregar o feed. Toque para tentar de novo.';
    } finally {
      isLoadingFeed = false;
      notifyListeners();
    }
  }

  changeVideo(index) async {
    if (videoSource!.listVideos[index].controller == null) {
      await videoSource!.listVideos[index].loadController();
    }
    videoSource!.listVideos[index].controller!.play();
    //videoSource.listVideos[prevVideo].controller.removeListener(() {});

    if (videoSource!.listVideos[prevVideo].controller != null)
      videoSource!.listVideos[prevVideo].controller!.pause();

    prevVideo = index;
    notifyListeners();

    // Pré-carrega só o PRÓXIMO vídeo (não baixa a lista toda) — é o que foi
    // pedido: deixar ele pronto no cache antes do usuário chegar nele.
    _prefetchNext(index);

    print(index);
  }

  Future<void> loadVideo(int index) async {
    if (videoSource!.listVideos.length > index) {
      final video = videoSource!.listVideos[index];
      // Evita recriar o controller se ele já foi carregado (ex.: _bootstrap
      // chamando de novo depois de um refresh em paralelo).
      if (video.controller == null) {
        await video.loadController();
      }
      video.controller?.play();
      notifyListeners();
      _prefetchNext(index);
    }
  }

  /// Dispara o download em segundo plano do vídeo seguinte ao [index], pra
  /// ele já estar em cache local quando o usuário chegar lá (ver
  /// VideoCacheService e Video.loadController). Não baixa mais que um de
  /// cada vez, de propósito — vídeo é pesado, e cachear vários ao mesmo
  /// tempo gastaria dados à toa num 4G instável.
  void _prefetchNext(int index) {
    final nextIndex = index + 1;
    if (videoSource!.listVideos.length > nextIndex) {
      VideoCacheService.instance.prefetch(videoSource!.listVideos[nextIndex].url);
    }
  }

  /// Chamado pela CreateVideoScreen depois de publicar com sucesso, e
  /// internamente pelo _bootstrap() pra atualizar o feed em segundo plano.
  Future<void> refreshVideos() async {
    try {
      await videoSource?.refresh();
      feedError = null;
    } catch (e) {
      // Se já havia vídeos na tela, mantém eles visíveis mesmo se essa
      // atualização específica falhar — só avisa se o feed estiver vazio.
      if (videoSource?.listVideos.isEmpty ?? true) {
        feedError = 'Não foi possível atualizar o feed. Toque para tentar de novo.';
      }
    }
    notifyListeners();
  }

  void setActualScreen(index) {
    actualScreen = index;
    if (index == 0) {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
      // Toda vez que volta pra Home, confere se o feed não ficou vazio por
      // causa de alguma falha anterior — se estiver, tenta de novo sozinho.
      if (videoSource!.listVideos.isEmpty) {
        ensureFeedLoaded().then((_) {
          loadVideo(0);
          loadVideo(1);
        });
      }
    } else {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    }
    notifyListeners();
  }
}

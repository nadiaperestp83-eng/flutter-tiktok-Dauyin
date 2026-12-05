import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';

enum VideoColorFilter {
  none,
  blackAndWhite,
  vivid,
  vintage,
  warm,
  cool,
}

extension VideoColorFilterX on VideoColorFilter {
  String get label {
    switch (this) {
      case VideoColorFilter.none:
        return 'Nenhum';
      case VideoColorFilter.blackAndWhite:
        return 'Preto e branco';
      case VideoColorFilter.vivid:
        return 'Vívido';
      case VideoColorFilter.vintage:
        return 'Vintage';
      case VideoColorFilter.warm:
        return 'Quente';
      case VideoColorFilter.cool:
        return 'Frio';
    }
  }

  /// Expressão do filtro de vídeo do FFmpeg (-vf) correspondente.
  String? get ffmpegExpression {
    switch (this) {
      case VideoColorFilter.none:
        return null;
      case VideoColorFilter.blackAndWhite:
        return 'hue=s=0';
      case VideoColorFilter.vivid:
        return 'eq=saturation=1.6:contrast=1.1';
      case VideoColorFilter.vintage:
        // "vintage" é um preset pronto do próprio filtro `curves` do FFmpeg.
        return 'curves=vintage';
      case VideoColorFilter.warm:
        return 'colorbalance=rs=0.15:gs=0.05:bs=-0.15:rm=0.1:bm=-0.1';
      case VideoColorFilter.cool:
        return 'colorbalance=rs=-0.15:bs=0.2:rm=-0.1:bm=0.15';
    }
  }

  /// Matriz aproximada só pra pré-visualização AO VIVO na tela de edição
  /// (ColorFiltered). O resultado real, gravado no arquivo, é feito pelo
  /// FFmpeg (ffmpegExpression) — os dois não são matematicamente idênticos,
  /// a prévia é só uma aproximação visual.
  List<double>? get previewMatrix {
    switch (this) {
      case VideoColorFilter.none:
        return null;
      case VideoColorFilter.blackAndWhite:
        return [
          0.33, 0.59, 0.11, 0, 0, //
          0.33, 0.59, 0.11, 0, 0, //
          0.33, 0.59, 0.11, 0, 0, //
          0, 0, 0, 1, 0,
        ];
      case VideoColorFilter.vivid:
        return [
          1.3, -0.15, -0.15, 0, 0, //
          -0.15, 1.3, -0.15, 0, 0, //
          -0.15, -0.15, 1.3, 0, 0, //
          0, 0, 0, 1, 0,
        ];
      case VideoColorFilter.vintage:
        return [
          0.9, 0.2, 0.1, 0, 10, //
          0.1, 0.8, 0.1, 0, 10, //
          0.1, 0.15, 0.6, 0, 10, //
          0, 0, 0, 1, 0,
        ];
      case VideoColorFilter.warm:
        return [
          1.1, 0, 0, 0, 15, //
          0, 1.0, 0, 0, 5, //
          0, 0, 0.85, 0, 0, //
          0, 0, 0, 1, 0,
        ];
      case VideoColorFilter.cool:
        return [
          0.85, 0, 0, 0, 0, //
          0, 1.0, 0, 0, 5, //
          0, 0, 1.15, 0, 15, //
          0, 0, 0, 1, 0,
        ];
    }
  }
}

class VideoEffectsService {
  /// Aplica filtro de cor, sobreposição de texto/emoji e/ou mistura a
  /// música escolhida — nessa ordem, numa única passagem de FFmpeg — e
  /// devolve o caminho do vídeo processado. Se nada foi escolhido, devolve
  /// o path original sem chamar o FFmpeg (zero custo extra sem efeitos).
  ///
  /// [musicPath] é um caminho de arquivo de verdade no disco (o file_picker
  /// pode devolver uma URI de conteúdo em vez de um path direto no Android
  /// 13+, então quem chama precisa já ter resolvido isso antes).
  ///
  /// [overlayImagePath] é um PNG com fundo transparente, do EXATO tamanho em
  /// pixels do vídeo, com o texto/emoji já desenhados nele (ver
  /// EditVideoScreen._buildOverlayPng). Isso é mais confiável que o filtro
  /// `drawtext` do FFmpeg porque o Flutter já sabe renderizar emoji
  /// colorido — a maioria das fontes do `drawtext` não sabe.
  Future<String> applyEffects({
    required String inputPath,
    required VideoColorFilter filter,
    String? musicPath,
    String? overlayImagePath,
  }) async {
    if (filter == VideoColorFilter.none &&
        musicPath == null &&
        overlayImagePath == null) {
      return inputPath;
    }

    final tempDir = await getTemporaryDirectory();
    final outputPath =
        '${tempDir.path}/edited_${DateTime.now().microsecondsSinceEpoch}.mp4';

    final inputs = <String>['-i', '"$inputPath"'];
    var nextInputIndex = 1;
    final filterChains = <String>[];
    var videoLabel = '0:v';

    final colorExpr = filter.ffmpegExpression;
    if (colorExpr != null) {
      filterChains.add('[$videoLabel]$colorExpr[vcolor]');
      videoLabel = 'vcolor';
    }

    if (overlayImagePath != null) {
      inputs.addAll(['-i', '"$overlayImagePath"']);
      filterChains.add('[$videoLabel][$nextInputIndex:v]overlay=0:0[vover]');
      videoLabel = 'vover';
      nextInputIndex++;
    }

    var audioLabel = '0:a';
    if (musicPath != null) {
      inputs.addAll(['-i', '"$musicPath"']);
      // Mixa o áudio original (se houver) com a música escolhida, cortando
      // ela em 15s (mesmo limite do vídeo) e deixando mais baixa (volume
      // 0.4) pra não abafar o áudio original.
      filterChains.add('[0:a]volume=1.0[a0]');
      filterChains.add('[$nextInputIndex:a]volume=0.4,atrim=0:15[a1]');
      filterChains.add(
          '[a0][a1]amix=inputs=2:duration=first:dropout_transition=2[aout]');
      audioLabel = 'aout';
      nextInputIndex++;
    }

    final videoChanged = videoLabel != '0:v';
    final audioChanged = audioLabel != '0:a';

    final mapArgs = <String>[
      '-map', videoChanged ? '"[$videoLabel]"' : '0:v',
      '-map', audioChanged ? '"[$audioLabel]"' : '0:a',
    ];

    final command = [
      '-y',
      ...inputs,
      if (filterChains.isNotEmpty) ...['-filter_complex', '"${filterChains.join(';')}"'],
      ...mapArgs,
      '-c:v', 'mpeg4',
      '-c:a', audioChanged ? 'aac' : 'copy',
      '-shortest',
      '"$outputPath"',
    ].join(' ');

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode)) {
      return outputPath;
    }
    // Falhou (ex.: vídeo sem trilha de áudio pra mixar) — segue com o
    // vídeo original em vez de travar a publicação.
    return inputPath;
  }
}

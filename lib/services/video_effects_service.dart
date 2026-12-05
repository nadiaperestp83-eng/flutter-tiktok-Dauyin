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
  /// Aplica o filtro de cor e/ou mixa a música escolhida pelo usuário no
  /// vídeo, devolvendo o caminho do novo arquivo processado. Se nada foi
  /// escolhido (filtro "Nenhum" e sem música), devolve o path original sem
  /// chamar o FFmpeg — zero custo extra pra quem não usa efeitos.
  ///
  /// [musicPath] é um caminho de arquivo de verdade no disco (já copiado do
  /// resultado do file_picker, que pode devolver uma URI de conteúdo em vez
  /// de um path direto em Android 13+).
  Future<String> applyEffects({
    required String inputPath,
    required VideoColorFilter filter,
    String? musicPath,
  }) async {
    if (filter == VideoColorFilter.none && musicPath == null) {
      return inputPath;
    }

    final tempDir = await getTemporaryDirectory();
    final outputPath =
        '${tempDir.path}/edited_${DateTime.now().microsecondsSinceEpoch}.mp4';
    final filterExpr = filter.ffmpegExpression;

    final String command;
    if (musicPath != null) {
      final vf = filterExpr != null ? ' -vf "$filterExpr"' : '';
      // Mixa o áudio original do vídeo (se houver) com a música escolhida,
      // cortando a música em 15s (mesmo limite de duração do vídeo) e
      // deixando ela mais baixa (volume 0.4) pra não abafar o áudio original.
      command = '-y -i "$inputPath" -i "$musicPath" -filter_complex '
          '"[0:a]volume=1.0[a0];[1:a]volume=0.4,atrim=0:15[a1];'
          '[a0][a1]amix=inputs=2:duration=first:dropout_transition=2[aout]" '
          '-map 0:v -map "[aout]"$vf -c:v mpeg4 -c:a aac -shortest "$outputPath"';
    } else {
      command = '-y -i "$inputPath" -vf "$filterExpr" -c:v mpeg4 -c:a copy '
          '"$outputPath"';
    }

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode)) {
      return outputPath;
    }
    // Falhou (ex.: vídeo sem trilha de áudio pra mixar, ou formato
    // inesperado do áudio escolhido) — segue com o vídeo original em vez
    // de travar a publicação.
    return inputPath;
  }
}

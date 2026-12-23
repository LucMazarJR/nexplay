import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';

/// Par de cores (fundo e texto) usado nas capas geradas.
typedef CoverColors = ({Color background, Color foreground});

const List<CoverColors> _palette = [
  (background: Color(0xFF2B3A55), foreground: Color(0xFF8FA7D6)),
  (background: Color(0xFF5B2A4E), foreground: Color(0xFFE59AC8)),
  (background: Color(0xFF2F4A2A), foreground: Color(0xFFA6D68B)),
  (background: Color(0xFF5A2320), foreground: Color(0xFFF08A6E)),
  (background: Color(0xFF4A3A1E), foreground: Color(0xFFE8C27A)),
  (background: Color(0xFF1F4547), foreground: Color(0xFF7FD4CF)),
  (background: Color(0xFF3A3328), foreground: Color(0xFFD9C29A)),
  (background: Color(0xFF3B2C55), foreground: Color(0xFFB9A3F0)),
  (background: Color(0xFF21434F), foreground: Color(0xFF8CCFE0)),
  (background: Color(0xFF2E4A3C), foreground: Color(0xFF9FDDB8)),
  (background: Color(0xFF1E3556), foreground: Color(0xFF8DB6F0)),
  (background: Color(0xFF4A3348), foreground: Color(0xFFE3A9D5)),
];

const Set<String> _ignoredWords = {
  'a',
  'o',
  'as',
  'os',
  'the',
  'of',
  'de',
  'da',
  'do',
  'das',
  'dos',
  'e',
  'and',
};

/// Gera as iniciais da capa: "Hollow Knight" vira "HK", "Celeste" vira "Ce".
String monogramFor(String title) {
  final words = title
      .split(RegExp(r'[^A-Za-zÀ-ÿ0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';

  final meaningful = words
      .where((w) => !_ignoredWords.contains(w.toLowerCase()))
      .toList();
  final source = meaningful.isEmpty ? words : meaningful;

  if (source.length == 1) {
    final word = source.first;
    if (word.length == 1) return word.toUpperCase();
    return word[0].toUpperCase() + word[1].toLowerCase();
  }
  return (source[0][0] + source[1][0]).toUpperCase();
}

/// Escolhe sempre a mesma cor para o mesmo nome.
CoverColors coverColorsFor(String title) {
  var hash = 0;
  for (final unit in title.toLowerCase().codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return _palette[hash % _palette.length];
}

/// Capa de um jogo: mostra a imagem (local ou da internet) quando existe;
/// senão desenha uma capa com as iniciais e uma cor.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.title,
    this.imageUrl,
    this.imagePath,
    this.radius = 16,
    this.monoSize,
    this.monoOnTop = false,
  });

  final String title;
  final String? imageUrl;
  final String? imagePath;
  final double radius;

  /// Tamanho da fonte das iniciais. Se nulo, é calculado pela largura.
  final double? monoSize;

  /// Coloca as iniciais no topo (usado no card grande do Descobrir).
  final bool monoOnTop;

  @override
  Widget build(BuildContext context) {
    final generated = _GeneratedCover(
      title: title,
      monoSize: monoSize,
      monoOnTop: monoOnTop,
    );

    final path = imagePath;
    final url = imageUrl;
    ImageProvider? small;
    ImageProvider? large;
    if (path != null && path.isNotEmpty) {
      small = large = FileImage(File(path));
    } else if (url != null && url.isNotEmpty) {
      small = NetworkImage(rawgCoverUrl(url, small: true));
      large = NetworkImage(rawgCoverUrl(url, small: false));
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.expand(
        child: small == null || large == null
            ? generated
            : _CoverImage(small: small, large: large, placeholder: generated),
      ),
    );
  }
}

/// Lado máximo, em dp, de uma capa pequena (grade, listas, miniaturas).
const double _smallCoverSide = 180;

/// Endereço da capa no tamanho certo. O RAWG guarda a imagem em até 1920x1080
/// (uns 500 KB) e entrega versões menores pela própria URL. Qualquer outro
/// endereço volta como veio.
String rawgCoverUrl(String url, {required bool small}) =>
    url.replaceFirstMapped(
      RegExp(r'^(https://media\.rawg\.io/media/)((games|screenshots)/)'),
      (m) => '${m[1]}${small ? 'crop/600/400' : 'resize/1280/-'}/${m[2]}',
    );

/// Imagem da capa. As capas pequenas usam uma versão reduzida: decodificar a
/// imagem inteira (1920x1080 no RAWG) gastaria uns 8 MB para cada uma.
class _CoverImage extends StatelessWidget {
  const _CoverImage({
    required this.small,
    required this.large,
    required this.placeholder,
  });

  final ImageProvider small;
  final ImageProvider large;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) {
    // Com o dobro do lado, a imagem cobre a capa sem perder nitidez mesmo sendo
    // bem mais larga (ou mais alta) que ela, até 2:1. O tamanho é o mesmo para
    // toda capa pequena, então elas dividem a imagem em memória.
    final side = (_smallCoverSide * 2 * MediaQuery.devicePixelRatioOf(context))
        .round();
    final reduced = ResizeImage(
      small,
      width: side,
      height: side,
      policy: ResizeImagePolicy.fit,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.biggest.longestSide <= _smallCoverSide;
        return Image(
          image: isSmall ? reduced : large,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) return child;
            // Ao abrir um jogo, a capa da grade aparece até a grande carregar.
            if (!isSmall && _isLoaded(reduced)) {
              return Image(image: reduced, fit: BoxFit.cover);
            }
            return placeholder;
          },
        );
      },
    );
  }

  /// A imagem já está pronta na memória?
  static bool _isLoaded(ImageProvider image) {
    var loaded = false;
    // Para arquivo e rede a chave sai na hora, sem esperar o Future.
    image.obtainKey(ImageConfiguration.empty).then((key) {
      loaded = PaintingBinding.instance.imageCache.statusForKey(key).keepAlive;
    });
    return loaded;
  }
}

class _GeneratedCover extends StatelessWidget {
  const _GeneratedCover({
    required this.title,
    this.monoSize,
    required this.monoOnTop,
  });

  final String title;
  final double? monoSize;
  final bool monoOnTop;

  @override
  Widget build(BuildContext context) {
    final colors = coverColorsFor(title);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 168.0;
        final h = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : w * 4 / 3;
        final fontSize = monoSize ?? w * 0.345;
        final circle = w * 0.9;
        final diamond = w * 0.5;

        return ColoredBox(
          color: colors.background,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                right: -w * 0.26,
                top: -w * 0.21,
                child: Container(
                  width: circle,
                  height: circle,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x12FFFFFF),
                  ),
                ),
              ),
              Positioned(
                left: -w * 0.15,
                bottom: h * 0.24,
                child: Transform.rotate(
                  angle: 0.785398,
                  child: Container(
                    width: diamond,
                    height: diamond,
                    color: const Color(0x24000000),
                  ),
                ),
              ),
              Positioned(
                left: w * 0.075,
                top: monoOnTop ? w * 0.07 : null,
                bottom: monoOnTop ? null : w * 0.05,
                child: ExcludeSemantics(
                  child: Text(
                    monogramFor(title),
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: fontSize,
                      height: 1,
                      letterSpacing: -fontSize * 0.04,
                      color: colors.foreground,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

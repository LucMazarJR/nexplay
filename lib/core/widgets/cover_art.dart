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

    Widget child = generated;
    final path = imagePath;
    final url = imageUrl;
    if (path != null && path.isNotEmpty) {
      child = Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => generated,
      );
    } else if (url != null && url.isNotEmpty) {
      child = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => generated,
        frameBuilder: (context, image, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return image;
          return generated;
        },
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.expand(child: child),
    );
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

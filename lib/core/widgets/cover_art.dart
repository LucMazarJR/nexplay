import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';

/// Par de cores (fundo e texto) usado nas capas geradas.
typedef CoverColors = ({Color background, Color foreground});

const List<CoverColors> _palette = [
  (background: Color(0xFFB9402C), foreground: Color(0xFFFFE3D6)),
  (background: Color(0xFF1F5A7A), foreground: Color(0xFFCFE9F5)),
  (background: Color(0xFF2E6B4F), foreground: Color(0xFFD3F0DF)),
  (background: Color(0xFFD9A12B), foreground: Color(0xFF2B1D02)),
  (background: Color(0xFF5A3E85), foreground: Color(0xFFE4D8F7)),
  (background: Color(0xFF8C2F4B), foreground: Color(0xFFFBD5E0)),
  (background: Color(0xFF3D4A57), foreground: Color(0xFFDCE4EB)),
  (background: Color(0xFFA85424), foreground: Color(0xFFFFE6D2)),
  (background: Color(0xFF206B6B), foreground: Color(0xFFCFF1EE)),
  (background: Color(0xFF6B6A2B), foreground: Color(0xFFF2F0C4)),
  (background: Color(0xFF2C3E8C), foreground: Color(0xFFD6DDFB)),
  (background: Color(0xFF7A4A32), foreground: Color(0xFFF5DDCF)),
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
    this.radius = 6,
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
        final fontSize = monoSize ?? w * 0.5;

        return ColoredBox(
          color: colors.background,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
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

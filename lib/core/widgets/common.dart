import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';

/// Título das seções ("Status", "Tags"...).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = Semantics(
      header: true,
      child: Text(text, style: AppText.sectionLabel),
    );
    if (trailing == null) return label;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: label),
        trailing!,
      ],
    );
  }
}

/// Abas de texto com um traço embaixo da escolhida.
class TextTabs<T> extends StatelessWidget {
  const TextTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// Valor, nome e quantidade (opcional) de cada aba.
  final List<(T, String, int?)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final (index, (option, label, count)) in options.indexed) ...[
            if (index > 0) const SizedBox(width: 20),
            _tab(option, label, count),
          ],
        ],
      ),
    );
  }

  Widget _tab(T option, String label, int? count) {
    final selected = option == value;
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : '$label, $count',
      onTap: () => onChanged(option),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onChanged(option),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: selected ? AppColors.accent : Colors.transparent,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.text : AppColors.textMuted,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta arredondada só de leitura (tags do jogo).
class TagPill extends StatelessWidget {
  const TagPill(
    this.label, {
    super.key,
    this.height = 32,
    this.fontSize = 13.5,
  });

  final String label;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: fontSize, color: AppColors.textSoft),
          ),
        ],
      ),
    );
  }
}

/// Bolinha colorida (status).
class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// "dados via RAWG", exigido pelos termos da API.
class RawgCredit extends StatelessWidget {
  const RawgCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'dados via RAWG',
      style: TextStyle(fontSize: 12, color: AppColors.textFaint),
    );
  }
}

/// Mensagem centralizada para listas vazias ou erros.
class EmptyMessage extends StatelessWidget {
  const EmptyMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.textFaint, size: 40),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.displayFont,
              fontWeight: FontWeight.w700,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: AppColors.textMuted,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// Botão redondo de ícone (voltar, editar, mais opções...).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.background = const Color(0x990F1014),
    this.size = 44,
    this.iconSize = 20,
    this.radius,
    this.borderColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color background;
  final double size;
  final double iconSize;
  final double? radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius ?? size / 2),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!),
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: background,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                size: iconSize,
                color: onPressed == null ? AppColors.textFaint : AppColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pinta uma borda tracejada arredondada (usada no seletor de capa e em "Nova tag").
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({
    this.color = AppColors.borderDashed,
    this.radius = 16,
    this.strokeWidth = 1.5,
    this.dash = 5,
    this.gap = 4,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

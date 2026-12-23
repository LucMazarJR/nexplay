import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Escolha do status, em duas linhas para os nomes caberem inteiros.
class StatusSelector extends StatelessWidget {
  const StatusSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.background = AppColors.surface,
    this.idleColor = AppColors.textMuted,
  });

  final GameStatus? value;
  final ValueChanged<GameStatus> onChanged;
  final Color background;
  final Color idleColor;

  static const _rows = [
    [GameStatus.novo, GameStatus.jogando, GameStatus.continuar],
    [GameStatus.finalizado, GameStatus.larguei],
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Status do jogo',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          spacing: 4,
          children: [
            for (final row in _rows)
              Row(
                spacing: 4,
                children: [
                  for (final status in row)
                    Expanded(
                      child: _Segment(
                        status: status,
                        selected: status == value,
                        idleColor: idleColor,
                        onTap: () => onChanged(status),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.status,
    required this.selected,
    required this.idleColor,
    required this.onTap,
  });

  final GameStatus status;
  final bool selected;
  final Color idleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? status.tint : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Dot(status.color),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    status.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected ? status.color : idleColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

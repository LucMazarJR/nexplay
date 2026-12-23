import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';

/// Liga a marca "Sem fim" de um jogo finalizado.
class EndlessSwitch extends StatelessWidget {
  const EndlessSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: const Text('Sem fim', style: TextStyle(fontSize: 15)),
      subtitle: const Text(
        'O jogo não tem final. Ele volta a aparecer no Descobrir.',
        style: TextStyle(fontSize: 13.5, color: AppColors.textMuted),
      ),
    );
  }
}

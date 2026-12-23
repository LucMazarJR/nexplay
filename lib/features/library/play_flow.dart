import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Antes de um jogo ir para Jogando, pergunta o que houve com o que já estava
/// lá. Devolve falso se a pessoa desistir da troca.
///
/// Sem [startingId] o jogo que vai começar ainda não está na biblioteca.
Future<bool> settleCurrentGame(
  BuildContext context, {
  String? startingId,
}) async {
  final library = LibraryScope.read(context);
  final current = library.playing.where((g) => g.id != startingId).toList();
  if (current.isEmpty) return true;

  final several = current.length > 1;
  // O valor é o novo status; continuar jogando não muda nada.
  final choice = await showModalBottomSheet<GameStatus>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: SectionLabel('E ${_names(current)}?'),
            ),
            _Choice(
              icon: Icons.check_circle_outline_rounded,
              title: several ? 'Finalizei todos' : 'Finalizei',
              status: GameStatus.finalizado,
            ),
            const _Choice(
              icon: Icons.replay_rounded,
              title: 'Volto depois',
              subtitle: 'Vai para Rejogar',
              status: GameStatus.rejogar,
            ),
            _Choice(
              icon: Icons.sports_esports_outlined,
              title: several
                  ? 'Continuo jogando todos'
                  : 'Continuo jogando os dois',
              status: GameStatus.jogando,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (choice == null) return false;
  for (final game in current) {
    await library.setStatus(game.id, choice);
  }
  return true;
}

/// "Hades", "Hades e Celeste", "Hades, Celeste e Tunic".
String _names(List<Game> games) {
  final names = [for (final game in games) game.name];
  if (names.length == 1) return names.single;
  return '${names.take(names.length - 1).join(', ')} e ${names.last}';
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.status,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final GameStatus status;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontSize: 15.5)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      onTap: () => Navigator.of(context).pop(status),
    );
  }
}

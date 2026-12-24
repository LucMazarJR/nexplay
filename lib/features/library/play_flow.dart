import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Começa a jogar [game]. Se ele veio de Próximos, pergunta o que fazer com os
/// outros de lá. Devolve falso se a pessoa desistir antes de começar.
Future<bool> startPlaying(BuildContext context, Game game) async {
  final library = LibraryScope.read(context);
  if (!await settleCurrentGame(context, startingId: game.id)) return false;
  await library.setStatus(game.id, GameStatus.jogando);

  final others = library.upNext;
  if (game.upNextAt == null || others.isEmpty || !context.mounted) return true;
  final several = others.length > 1;
  final clear = await _ask<bool>(
    context,
    title: several
        ? 'E os outros ${others.length} de Próximos?'
        : 'E ${others.single.name}, em Próximos?',
    choices: [
      _Choice(
        icon: Icons.playlist_remove_rounded,
        title: 'Limpar a lista',
        subtitle: several ? 'Voltam para o Escolher' : 'Volta para o Escolher',
        value: true,
      ),
      _Choice(
        icon: Icons.playlist_add_check_rounded,
        title: several ? 'Deixar na lista' : 'Deixar lá',
        value: false,
      ),
    ],
  );
  // Fechar sem responder deixa tudo como está.
  if (clear == true) await library.clearUpNext();
  return true;
}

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
  final choice = await _ask<GameStatus>(
    context,
    title: 'E ${joinNames([for (final game in current) game.name])}?',
    choices: [
      _Choice(
        icon: Icons.check_circle_outline_rounded,
        title: several ? 'Finalizei todos' : 'Finalizei',
        value: GameStatus.finalizado,
      ),
      const _Choice(
        icon: Icons.replay_rounded,
        title: 'Volto depois',
        subtitle: 'Vai para Continuar',
        value: GameStatus.continuar,
      ),
      _Choice(
        icon: Icons.sports_esports_outlined,
        title: several ? 'Sigo com todos' : 'Sigo com os dois',
        value: GameStatus.jogando,
      ),
    ],
  );
  if (choice == null) return false;
  for (final game in current) {
    await library.setStatus(game.id, choice);
  }
  return true;
}

/// Uma pergunta na parte de baixo da tela. Nulo se a pessoa fechar.
Future<T?> _ask<T>(
  BuildContext context, {
  required String title,
  required List<_Choice<T>> choices,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  builder: (_) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: SectionLabel(title),
          ),
          ...choices,
          const SizedBox(height: 8),
        ],
      ),
    ),
  ),
);

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.value,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final T value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontSize: 15.5)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      onTap: () => Navigator.of(context).pop(value),
    );
  }
}

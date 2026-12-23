import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

import 'helpers.dart';

/// O que muda sozinho quando o status de um jogo muda.
void main() {
  Future<LibraryController> libraryWith(List<Game> games) async {
    final library = LibraryController(MemoryGameStore(games));
    await library.load();
    return library;
  }

  test('parar de jogar conta como ter jogado hoje', () async {
    for (final status in [
      GameStatus.finalizado,
      GameStatus.continuar,
      GameStatus.larguei,
    ]) {
      final library = await libraryWith([
        testGame('Hades', status: GameStatus.jogando),
      ]);
      await library.setStatus('hades', status);
      expect(library.games.single.daysSincePlayed(), 0, reason: status.label);
      expect(library.games.single.statusAt, isNotNull);
    }
  });

  test('voltar de Jogando para Novo só desfaz um engano', () async {
    final library = await libraryWith([
      testGame('Hades', status: GameStatus.jogando),
    ]);
    await library.setStatus('hades', GameStatus.novo);
    expect(library.games.single.lastPlayedAt, isNull);
  });

  test('mudar o status tira o jogo de Próximos', () async {
    final library = await libraryWith([
      testGame('Hades'),
      testGame('Tunic').copyWith(upNextAt: DateTime(2026)),
    ]);
    await library.setUpNext('hades', true);
    expect(library.upNext.map((g) => g.name), ['Tunic', 'Hades']);

    await library.setStatus('tunic', GameStatus.jogando);
    expect(library.upNext.map((g) => g.name), ['Hades']);
    expect(library.playing.map((g) => g.name), ['Tunic']);

    // Outras mudanças não mexem na lista.
    await library.setNotes('hades', 'começar pelo modo fácil');
    expect(library.upNext, hasLength(1));
  });

  testWidgets('a biblioteca abre com o que mudou por último na frente', (
    tester,
  ) async {
    final library = await pumpApp(
      tester,
      games: [
        testGame('Balatro', addedAt: DateTime(2026, 5)),
        testGame('Celeste', addedAt: DateTime(2026, 7)),
        testGame('Hades', addedAt: DateTime(2026, 6)),
      ],
    );
    List<String> shown() {
      final names = ['Balatro', 'Celeste', 'Hades'];
      double place(String name) {
        final corner = tester.getTopLeft(find.text(name));
        return corner.dy * 1000 + corner.dx;
      }

      return names..sort((a, b) => place(a).compareTo(place(b)));
    }

    expect(shown(), ['Celeste', 'Hades', 'Balatro']);

    await library.setStatus('balatro', GameStatus.finalizado);
    await tester.pumpAndSettle();
    expect(shown(), ['Balatro', 'Celeste', 'Hades']);
  });

  testWidgets('sem fim aparece no lugar de Finalizado', (tester) async {
    await pumpApp(
      tester,
      games: [
        testGame('Balatro', status: GameStatus.finalizado, endless: true),
      ],
    );
    expect(find.text('Sem fim'), findsOneWidget);
  });
}

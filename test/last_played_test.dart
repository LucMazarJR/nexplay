import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/data/library_seed.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

import 'helpers.dart';

void main() {
  test('última vez vai e volta pelo JSON, e dado antigo continua valendo', () {
    final game = testGame('Hades').copyWith(lastPlayedAt: DateTime(2026, 3, 9));
    expect(Game.fromJson(game.toJson()).lastPlayedAt, DateTime(2026, 3, 9));

    final old = testGame('Hades').toJson()..remove('lastPlayedAt');
    expect(Game.fromJson(old).lastPlayedAt, isNull);
  });

  test('conta dias de calendário', () {
    final game = testGame('Hades')
        .copyWith(lastPlayedAt: DateTime(2026, 12, 22, 23, 30));
    expect(game.daysSincePlayed(now: DateTime(2026, 12, 22, 23, 50)), 0);
    expect(game.daysSincePlayed(now: DateTime(2026, 12, 23, 0, 10)), 1);
    expect(testGame('Celeste').daysSincePlayed(), isNull);
  });

  test('mudar para Jogando marca o dia; outras mudanças não', () async {
    final library = LibraryController(MemoryGameStore([testGame('Hades')]));
    await library.load();

    await library.setNotes('hades', 'quero jogar');
    await library.setStatus('hades', GameStatus.finalizado);
    expect(library.byId('hades')!.lastPlayedAt, isNull);

    await library.setStatus('hades', GameStatus.jogando);
    expect(library.byId('hades')!.daysSincePlayed(), 0);
  });

  test('completar com o RAWG mantém a última vez', () async {
    const seed = '[{"id":"a","name":"Hades","status":"novo","platforms":[]}]';
    const linked =
        '[{"id":"a","name":"Hades","status":"novo","platforms":[],'
        '"rawg":{"id":1,"name":"Hades"}}]';
    final store = MemoryGameStore();
    await applySeed(store, seed);
    store.games = [
      store.games.single.copyWith(lastPlayedAt: DateTime(2026, 3, 9)),
    ];
    await applySeed(store, linked);
    expect(store.games.single.rawgId, 1);
    expect(store.games.single.lastPlayedAt, DateTime(2026, 3, 9));
  });

  testWidgets('detalhe: "Joguei hoje" registra o dia', (tester) async {
    final library = await pumpApp(
      tester,
      games: [testGame('Hades', status: GameStatus.jogando)],
    );
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();
    expect(find.text('Sem registro'), findsOneWidget);

    await tester.ensureVisible(find.text('Joguei hoje'));
    await tester.tap(find.text('Joguei hoje'));
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('Joguei hoje'), findsNothing);
    expect(library.byId('hades')!.daysSincePlayed(), 0);
    expect(library.byId('hades')!.status, GameStatus.jogando);
  });

  testWidgets('detalhe: jogo na fila e sem registro não mostra a linha', (
    tester,
  ) async {
    await pumpApp(tester, games: [testGame('Hades')]);
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();
    expect(find.text('Última vez'), findsNothing);
  });

  testWidgets('editar o jogo mantém a última vez', (tester) async {
    final library = await pumpApp(
      tester,
      games: [
        testGame(
          'Hades',
          status: GameStatus.jogando,
        ).copyWith(lastPlayedAt: DateTime(2025, 3, 9)),
      ],
    );
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();
    expect(find.text('9 mar. 2025'), findsOneWidget);

    await tester.tap(find.byTooltip('Editar jogo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Hades II');
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(library.games.single.name, 'Hades II');
    expect(library.games.single.lastPlayedAt, DateTime(2025, 3, 9));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';

import 'helpers.dart';

void main() {
  final games = [
    testGame('Halo 2', releaseYear: 2004),
    testGame('Halo', releaseYear: 2001, status: GameStatus.finalizado),
    testGame('Halo 3', releaseYear: 2007),
    testGame('Bloodborne', releaseYear: 2015),
    testGame('Dark Souls', releaseYear: 2011),
  ];

  /// Os jogos das linhas, de cima para baixo.
  List<String> listed(WidgetTester tester) => [
    for (final tile in tester.widgetList<GameTile>(find.byType(GameTile)))
      tile.game.name,
  ];

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  testWidgets('lista, busca e abre uma franquia', (tester) async {
    await pumpApp(tester, games: games);
    await openMenu(tester, 'Franquias');
    expect(find.text('Halo'), findsOneWidget);
    expect(find.text('3 jogos, a seguir Halo 2'), findsOneWidget);
    expect(find.text('Dark Souls'), findsNothing, reason: 'é um jogo só');

    await tester.enterText(find.byType(TextField), 'zelda');
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma franquia com esse nome.'), findsOneWidget);
    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Halo'));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Halo', 'Halo 2', 'Halo 3']);

    await tester.tap(find.text('Halo 3'));
    await tester.pumpAndSettle();
    expect(find.text('Status'), findsOneWidget);
    await tester.tap(find.text('Ver jogos'));
    await tester.pumpAndSettle();
    expect(find.text('3 jogos, a seguir Halo 2'), findsOneWidget);
  });

  testWidgets('tira um jogo e desfaz', (tester) async {
    final library = await pumpApp(tester, games: games);
    await openMenu(tester, 'Franquias');
    await tester.tap(find.text('Halo'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tirar Halo 2 da franquia'));
    await tester.pumpAndSettle();
    expect(find.text('2 jogos, a seguir Halo 3'), findsOneWidget);
    expect(library.byId('halo-2')!.franchise, '');

    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('3 jogos, a seguir Halo 2'), findsOneWidget);
    expect(library.byId('halo-2')!.franchise, isNull);
  });

  testWidgets('troca o nome e adiciona um jogo', (tester) async {
    final library = await pumpApp(tester, games: games);
    await openMenu(tester, 'Franquias');
    await tester.tap(find.text('Halo'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Trocar o nome'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Master Chief');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('3 jogos, a seguir Halo 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Adicionar jogos'));
    await tester.pumpAndSettle();
    expect(find.text('Halo 2'), findsNothing, reason: 'já está nela');
    await tester.tap(find.text('Bloodborne'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar 1 jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Master Chief'), findsOneWidget);
    expect(find.text('4 jogos, a seguir Halo 2'), findsOneWidget);
    expect(library.franchises.all.single.games, hasLength(4));
  });

  testWidgets('cria uma franquia com jogos de nomes diferentes', (
    tester,
  ) async {
    final library = await pumpApp(tester, games: games);
    await openMenu(tester, 'Franquias');
    await tester.tap(find.text('Nova'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Souls');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // A busca já vem com o nome da franquia, e dá para trocar.
    expect(find.text('Bloodborne'), findsNothing);
    await tester.tap(find.text('Dark Souls'));
    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloodborne'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar 2 jogos'));
    await tester.pumpAndSettle();
    expect(find.text('Souls'), findsOneWidget);
    expect(find.text('2 jogos, a seguir Dark Souls'), findsOneWidget);
    expect(library.franchises.all.map((f) => f.name), ['Halo', 'Souls']);
  });

  testWidgets('desistir de escolher os jogos não cria nada', (tester) async {
    final library = await pumpApp(tester, games: games);
    await openMenu(tester, 'Franquias');
    await tester.tap(find.text('Nova'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Souls');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    await goBack(tester);
    expect(find.text('Franquias'), findsOneWidget);
    expect(library.franchises.all.map((f) => f.name), ['Halo']);
  });

  testWidgets('tirar todos os jogos deixa a tela vazia, sem erro', (
    tester,
  ) async {
    await pumpApp(tester, games: games.take(2).toList());
    await openMenu(tester, 'Franquias');
    await tester.tap(find.text('Halo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tirar Halo 2 da franquia'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tirar Halo da franquia'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum jogo aqui'), findsOneWidget);
    await goBack(tester);
    expect(find.text('Nenhuma franquia ainda'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/widgets/game_card.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';

import 'helpers.dart';

void main() {
  Game done(String name, {double? rating, String? genre}) => testGame(
    name,
    status: GameStatus.finalizado,
    rating: rating,
    genre: genre,
  );

  List<String> listed(WidgetTester tester) => [
    for (final tile in tester.widgetList<GameTile>(find.byType(GameTile)))
      tile.game.name,
  ];

  testWidgets('começa pelas maiores notas e junta com os filtros', (
    tester,
  ) async {
    await pumpApp(
      tester,
      games: [
        testGame('Tunic', genre: 'RPG'),
        done('Celeste', rating: 3.9, genre: 'Plataforma'),
        done('Hades', rating: 4.1, genre: 'RPG'),
        done('Persona', rating: 4, genre: 'RPG'),
      ],
    );
    await openMenu(tester, 'Ver em lista');
    expect(listed(tester), ['Hades', 'Persona', 'Celeste', 'Tunic']);
    expect(find.text('Sem nota'), findsOneWidget);

    await tester.tap(find.byTooltip('Filtrar'));
    await tester.pumpAndSettle();
    await openFilterGroups(tester);
    final rpg = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('RPG'),
    );
    await tester.ensureVisible(rpg);
    await tester.tap(rpg);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver 3 jogos'));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Hades', 'Persona', 'Tunic']);

    await tester.tap(find.byTooltip('Ordenar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome (A a Z)'));
    await tester.pumpAndSettle();
    expect(listed(tester), ['Hades', 'Persona', 'Tunic']);
    expect(find.text('Sem nota'), findsNothing, reason: 'só na ordem de nota');

    // A aba Biblioteca continua como estava.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(GameCard), findsNWidgets(4));
    expect(find.byTooltip('Filtrar'), findsOneWidget);
  });

  testWidgets('sem nenhuma nota, explica como dar', (tester) async {
    await pumpApp(tester, games: [testGame('Tunic')]);
    await openMenu(tester, 'Ver em lista');
    expect(find.textContaining('Dê uma nota'), findsOneWidget);
    await tester.tap(find.text('Tunic'));
    await tester.pumpAndSettle();
    expect(find.text('Status'), findsOneWidget);
  });

  testWidgets('fonte grande em tela pequena não estoura', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      games: [
        done('Um jogo de nome bem comprido mesmo', rating: 5, genre: 'RPG'),
        done('Um jogo de nome bem comprido 2', rating: 4, genre: 'RPG'),
      ],
    );
    tester.view.physicalSize = const Size(360 * 3, 700 * 3);
    await tester.pumpAndSettle();
    await openMenu(tester, 'Ver em lista');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await openMenu(tester, 'Franquias');
    await tester.tap(find.textContaining('2 jogos'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Adicionar jogos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

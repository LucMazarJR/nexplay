import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_library.dart';

import 'helpers.dart';

/// Sessenta jogos, do "Jogo 00" (o mais recente) ao "Jogo 59".
List<Game> _games({int rated = 0}) => [
  for (var i = 0; i < 60; i++)
    testGame(
      _name(i),
      addedAt: DateTime(2026, 9, 12).subtract(Duration(days: i)),
      status: i < rated ? GameStatus.finalizado : GameStatus.novo,
      rating: i < rated ? 5 - i / 10 : null,
    ),
];

String _name(int i) => 'Jogo ${'$i'.padLeft(2, '0')}';

/// O nome na biblioteca, só se estiver à vista.
Finder _seen(int i) => find
    .descendant(of: find.byType(GameLibrary), matching: find.text(_name(i)))
    .hitTestable();

/// Passa os jogos para o lado até o de número [i].
Future<void> _swipeTo(WidgetTester tester, int i) async {
  tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(i);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Voltar'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('voltar deixa a grade no último jogo visto', (tester) async {
    await pumpApp(tester, games: _games());
    await tester.tap(_seen(0));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 40);
    await _back(tester);
    expect(_seen(40), findsOneWidget);
    expect(_seen(0), findsNothing);

    // O vizinho já está à vista: a grade não se mexe.
    final before = tester.getTopLeft(_seen(40));
    await tester.tap(_seen(40));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 41);
    await _back(tester);
    expect(tester.getTopLeft(_seen(40)), before);

    // E o caminho de volta, até o começo e até o fim.
    await tester.tap(_seen(40));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 0);
    await _back(tester);
    expect(_seen(0), findsOneWidget);
    await tester.tap(_seen(0));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 59);
    await _back(tester);
    expect(_seen(59), findsOneWidget);
  });

  testWidgets('excluir deixa a grade onde o jogo estava', (tester) async {
    await pumpApp(tester, games: _games());
    await tester.tap(_seen(0));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 30);
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover da biblioteca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
    expect(_seen(30), findsNothing);
    expect(_seen(29), findsOneWidget);
    expect(_seen(31), findsOneWidget);
  });

  testWidgets('mudar o status do último visto não leva para o topo', (
    tester,
  ) async {
    await pumpApp(tester, games: _games());
    await tester.tap(_seen(0));
    await tester.pumpAndSettle();
    await _swipeTo(tester, 30);
    // Na ordem dos recentes, ele vira o primeiro.
    await tester.tap(find.text('Larguei'));
    await tester.pumpAndSettle();
    await _back(tester);
    expect(_seen(31), findsOneWidget);
    expect(_seen(0), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('a lista também acompanha, com fonte $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, games: _games(rated: 20));
      await openMenu(tester, 'Ver em lista');
      final tile = _seen(0).last;
      await tester.tap(tile);
      await tester.pumpAndSettle();

      // Entre os que têm nota, e depois entre os sem nota.
      await _swipeTo(tester, 15);
      await _back(tester);
      expect(_seen(15), findsOneWidget);
      expect(_seen(0), findsNothing);

      await tester.tap(_seen(15));
      await tester.pumpAndSettle();
      await _swipeTo(tester, 45);
      await _back(tester);
      expect(_seen(45), findsOneWidget);
      expect(_seen(15), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}

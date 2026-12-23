import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';

import 'helpers.dart';

void main() {
  testWidgets('anotar e voltar rápido salva sem erro', (tester) async {
    final library = await pumpApp(tester, games: [testGame('Hades')]);
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField).last);
    await tester.enterText(find.byType(TextField).last, 'parei no chefe');
    await tester.pump(const Duration(milliseconds: 50));
    Navigator.of(tester.element(find.byType(TextField).last)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(library.games.single.notes, 'parei no chefe');
  });

  testWidgets('anotar e editar logo em seguida mantém a anotação', (
    tester,
  ) async {
    final library = await pumpApp(tester, games: [testGame('Hades')]);
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField).last);
    await tester.enterText(find.byType(TextField).last, 'parei no chefe');
    await tester.ensureVisible(find.byTooltip('Editar jogo'));
    await tester.tap(find.byTooltip('Editar jogo'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(library.games.single.notes, 'parei no chefe');
  });

  testWidgets('nova tag aparece na lista', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Adicionar primeiro jogo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Nova tag'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Afasta do rodapé fixo, onde fica o botão de salvar.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova tag'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Coop local');
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Coop local'), findsOneWidget);
  });

  testWidgets('biblioteca aguenta fonte grande do sistema', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      games: [
        testGame('Hades', genre: 'Ação', platform: 'PC'),
        testGame('Celeste', status: GameStatus.finalizado, rating: 5),
      ],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('busca na biblioteca ignora acento', (tester) async {
    await pumpApp(
      tester,
      games: [testGame('A Lenda do Herói'), testGame('Hades')],
    );
    await tester.enterText(find.byType(TextField).first, 'heroi');
    await tester.pumpAndSettle();
    expect(find.text('A Lenda do Herói'), findsOneWidget);
    expect(find.text('Hades'), findsNothing);
  });

  testWidgets('leitor de tela consegue trocar de aba', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(
      tester,
      games: [
        testGame('Hades'),
        testGame('Celeste', status: GameStatus.finalizado),
      ],
    );
    tester.semantics.tap(find.semantics.byLabel('Finalizado, 1'));
    await tester.pumpAndSettle();
    expect(find.text('Celeste'), findsOneWidget);
    expect(find.text('Hades'), findsNothing);
    semantics.dispose();
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/franchises.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';
import 'package:nexplay/features/pick/pick_filter.dart';

import 'helpers.dart';

void main() {
  final release = DateTime(2027, 2, 18);
  final dated = testGame('Metro 2039').copyWith(releaseDate: release);
  final undated = testGame('Fallout 5').copyWith(comingSoon: true);

  Game fromRawg(Map<String, dynamic> json) =>
      RawgClient.parseGame({'id': 1, 'name': 'Jogo', ...json})
          .toGame(status: GameStatus.novo);

  test('fica fora do Escolher até o dia do lançamento', () {
    const filter = PickFilter();
    expect(filter.matches(dated, now: DateTime(2027, 2, 17, 23, 59)), isFalse);
    expect(filter.matches(dated, now: release), isTrue);
    expect(filter.matches(undated, now: DateTime(2040)), isFalse);
    expect(filter.matches(testGame('Hades')), isTrue);
  });

  test('quem já começou no acesso antecipado continua no Escolher', () {
    final started = undated.copyWith(status: GameStatus.continuar);
    expect(started.isUpcoming(), isFalse);
    expect(started.isPlayable, isTrue);
    expect(undated.isPlayable, isFalse);
  });

  test('a vez da franquia não vai para um jogo que não saiu', () {
    final out = testGame('Metro Exodus', releaseYear: 2019);
    final games = [
      undated.copyWith(name: 'Metro', franchise: () => 'Metro'),
      out.copyWith(franchise: () => 'Metro'),
    ];
    expect(Franchises(games).all.single.next!.name, 'Metro Exodus');
  });

  test('o RAWG diz a data, ou que ainda não tem', () {
    expect(fromRawg({'released': '2027-02-18'}).releaseDate, release);
    expect(fromRawg({'released': '2027-02-18'}).releaseYear, 2027);
    expect(fromRawg({'released': null, 'tba': true}).comingSoon, isTrue);
    // Sem data e sem aviso, pode ser um jogo antigo com a ficha incompleta.
    expect(fromRawg({'released': null, 'tba': false}).isUpcoming(), isFalse);
  });

  test('vai e volta pelo JSON, e dado antigo conta como lançado', () {
    expect(Game.fromJson(dated.toJson()).releaseDate, release);
    expect(Game.fromJson(undated.toJson()).comingSoon, isTrue);

    final old = undated.toJson()
      ..remove('releaseDate')
      ..remove('comingSoon');
    expect(Game.fromJson(old).isUpcoming(), isFalse);
  });

  test('texto da data', () {
    expect(formatRelease(release), '18 fev. 2027');
    expect(formatRelease(DateTime(2027, 12, 31)), 'Em 2027');
    expect(formatRelease(null), 'Ainda sem data');
  });

  testWidgets('detalhe: "Já saiu" libera o jogo', (tester) async {
    final library = await pumpApp(tester, games: [undated]);
    await tester.tap(find.text('Fallout 5'));
    await tester.pumpAndSettle();
    expect(find.text('Ainda sem data'), findsOneWidget);
    expect(find.text('Pôr em Próximos'), findsNothing);

    await tester.ensureVisible(find.text('Já saiu'));
    await tester.tap(find.text('Já saiu'));
    await tester.pumpAndSettle();
    expect(find.text('Ainda sem data'), findsNothing);
    expect(find.text('Pôr em Próximos'), findsOneWidget);
    expect(library.byId('fallout-5')!.isUpcoming(), isFalse);
  });

  testWidgets('menu: por data, com busca, e some quando sai', (tester) async {
    // Datas longe de hoje: a tela usa o relógio de verdade.
    final soon = testGame('Zelda').copyWith(releaseDate: DateTime(2096, 5));
    final later = testGame('Fable')
        .copyWith(releaseDate: DateTime(2097, 12, 31));
    await pumpApp(tester, games: [undated, later, testGame('Hades'), soon]);
    await openMenu(tester, 'Ainda não lançaram');

    List<String> listed() => [
      for (final tile in tester.widgetList<GameTile>(find.byType(GameTile)))
        tile.game.name,
    ];
    expect(listed(), ['Zelda', 'Fable', 'Fallout 5']);
    expect(find.text('2096'), findsOneWidget);
    expect(find.text('Sem data'), findsOneWidget);
    expect(find.text('Novo · Em 2097'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'fall');
    await tester.pumpAndSettle();
    expect(listed(), ['Fallout 5']);

    await tester.tap(find.text('Fallout 5'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Já saiu'));
    await tester.tap(find.text('Já saiu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum jogo com esse nome.'), findsOneWidget);
  });

  testWidgets('menu sem nada para esperar', (tester) async {
    await pumpApp(tester, games: [testGame('Hades')]);
    await openMenu(tester, 'Ainda não lançaram');
    expect(find.text('Nada para esperar'), findsOneWidget);
  });

  testWidgets('editar o jogo mantém a data de lançamento', (tester) async {
    final library = await pumpApp(tester, games: [undated]);
    await tester.tap(find.text('Fallout 5'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(library.byId('fallout-5')!.comingSoon, isTrue);
  });
}

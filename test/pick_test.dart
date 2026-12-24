import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/pick/pick_filter.dart';
import 'package:nexplay/features/pick/widgets/swipe_card.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/game_options.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

import 'helpers.dart';

/// Um jogo no formato da resposta do RAWG.
Map<String, dynamic> rawgGame(int id, String name, {String genre = 'action'}) =>
    {
      'id': id,
      'name': name,
      'background_image': 'https://exemplo.com/$id.jpg',
      'genres': [
        {'slug': genre},
      ],
    };

http.Response rawgResponse(
  List<Map<String, dynamic>> games, {
  bool more = false,
}) => http.Response(
  jsonEncode({'results': games, 'next': more ? 'https://rawg/2' : null}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> openPick(WidgetTester tester) async {
  await tester.tap(find.text('Escolher'));
  await tester.pumpAndSettle();
}

/// O jogo do card da frente.
String topCard(LibraryController library) => library.games
    .map((game) => game.name)
    .singleWhere((name) => onFrontCard(name).evaluate().isNotEmpty);

/// Um texto só no card da frente: os de trás mostram os próximos jogos.
Finder onFrontCard(String text) =>
    find.descendant(of: find.byType(SwipeCard), matching: find.text(text));

Future<void> openUpNext(WidgetTester tester) async {
  final tab = find.bySemanticsLabel(RegExp('^Próximos'));
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Future<void> like(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Quero jogar'));
  await tester.pumpAndSettle();
}

Future<void> skip(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Pular'));
  await tester.pumpAndSettle();
}

Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Voltar ao card anterior'));
  await tester.pumpAndSettle();
}

/// Um jogo para continuar; sem [daysAgo], não há registro da última vez.
Game startedGame(String name, {int? daysAgo}) {
  final game = testGame(name, status: GameStatus.continuar);
  if (daysAgo == null) return game;
  return game.copyWith(
    lastPlayedAt: DateTime.now().subtract(Duration(days: daysAgo)),
  );
}

/// Escolhe as opções na folha de filtros e aplica.
Future<void> chooseFilters(WidgetTester tester, List<String> options) async {
  await tester.tap(find.byTooltip(RegExp('^Filtros')));
  await tester.pumpAndSettle();
  await openFilterGroups(tester);
  for (final option in options) {
    final target = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(option),
    );
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Aplicar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o próximo jogo aparece atrás enquanto o card é arrastado', (
    tester,
  ) async {
    final library = await pumpApp(
      tester,
      games: [testGame('Celeste'), testGame('Hades')],
    );
    await openPick(tester);
    final front = topCard(library);
    final next = library.games
        .map((g) => g.name)
        .singleWhere((n) => n != front);
    final cards = find.text(next);
    final atRest = tester.getRect(cards);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SwipeCard)),
    );
    await gesture.moveBy(const Offset(120, 0));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    // Ainda com o dedo na tela, ele já está maior, chegando no lugar.
    expect(onFrontCard(front), findsOneWidget);
    expect(tester.getRect(cards).height, greaterThan(atRest.height));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  group('sortear', () {
    testWidgets('troca o card da frente e respeita os filtros', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          for (var i = 0; i < 3; i++) testGame('$i masmorra', genre: 'RPG'),
          for (var i = 0; i < 20; i++) testGame('$i jogo'),
        ],
      );
      await openPick(tester);
      await chooseFilters(tester, ['RPG']);

      for (var i = 0; i < 15; i++) {
        final before = topCard(library);
        await tester.tap(find.byTooltip('Sortear um jogo'));
        await tester.pumpAndSettle();
        expect(topCard(library), isNot(before));
        expect(topCard(library), endsWith('masmorra'));
      }
      expect(library.signals, isEmpty, reason: 'sortear não é um gesto');

      // O sorteado fica na frente mesmo se a biblioteca mudar.
      final drawn = topCard(library);
      await library.add(testGame('9 masmorra', genre: 'RPG'));
      await tester.pumpAndSettle();
      expect(topCard(library), drawn);
    });

    testWidgets('também sorteia quem já foi pulado', (tester) async {
      final library = await pumpApp(
        tester,
        games: [testGame('Celeste'), testGame('Hades')],
      );
      await openPick(tester);
      final first = topCard(library);
      await skip(tester);
      await tester.tap(find.byTooltip('Sortear um jogo'));
      await tester.pumpAndSettle();
      expect(topCard(library), first);
      await skip(tester);
      expect(topCard(library), isNot(first));
    });

    testWidgets('com um jogo só não há o que sortear', (tester) async {
      await pumpApp(tester, games: [testGame('Celeste')]);
      await openPick(tester);
      await tester.tap(find.byTooltip('Sortear um jogo'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Celeste'), findsOneWidget);
    });
  });

  group('filtro', () {
    test('só os para continuar, pelo tempo sem jogar', () {
      final now = DateTime(2026, 12, 23);
      bool matches(LastPlayed lastPlayed, DateTime? played) {
        final game = testGame('Hades', status: GameStatus.continuar);
        return PickFilter(
          groups: const {DeckGroup.continuar},
          lastPlayed: lastPlayed,
        ).matches(
          played == null ? game : game.copyWith(lastPlayedAt: played),
          now: now,
        );
      }

      expect(matches(LastPlayed.umMes, DateTime(2026, 11, 10)), isTrue);
      expect(matches(LastPlayed.umMes, DateTime(2026, 12, 10)), isFalse);
      expect(matches(LastPlayed.seisMeses, DateTime(2026, 11, 10)), isFalse);
      expect(matches(LastPlayed.umAno, DateTime(2025, 11, 10)), isTrue);
      // Sem registro, só entra quando o tempo não importa.
      expect(matches(LastPlayed.qualquer, null), isTrue);
      expect(matches(LastPlayed.umMes, null), isFalse);
      // Quem jogou hoje não precisa retomar.
      expect(matches(LastPlayed.qualquer, DateTime(2026, 12, 23, 9)), isFalse);
      expect(matches(LastPlayed.qualquer, DateTime(2026, 12, 22)), isTrue);
    });

    test('todo gênero do formulário existe no RAWG', () {
      for (final genre in GameOptions.categories) {
        expect(RawgMappings.genreSlugFor(genre), isNotNull, reason: genre);
      }
    });

    testWidgets('por gênero, com aviso na tela e botão de limpar', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Masmorra', genre: 'RPG'),
          testGame('Blocos', genre: 'Puzzle'),
          testGame('Sem dados'),
        ],
      );
      await openPick(tester);
      expect(find.text('O que jogar agora?'), findsOneWidget);

      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Corrida'), findsNothing, reason: 'não há na coleção');
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();

      await chooseFilters(tester, ['Puzzle']);
      expect(topCard(library), 'Blocos');
      expect(find.byTooltip('Filtros, 1 em uso'), findsOneWidget);
      expect(find.text('O que jogar agora?'), findsNothing);

      await chooseFilters(tester, ['Switch']);
      expect(find.text('Puzzle · Switch'), findsNothing);
      expect(find.text('Switch · Puzzle'), findsOneWidget);
      expect(find.text('Nada com esses filtros'), findsOneWidget);

      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('O que jogar agora?'), findsOneWidget);
      expect(find.byTooltip('Pular'), findsOneWidget);
    });

    testWidgets('limpar pela folha', (tester) async {
      await pumpApp(tester, games: [testGame('Masmorra', genre: 'RPG')]);
      await openPick(tester);
      await chooseFilters(tester, ['PC']);
      expect(find.text('Nada com esses filtros'), findsOneWidget);
      await chooseFilters(tester, ['Limpar']);
      expect(find.text('Masmorra'), findsOneWidget);
    });

    testWidgets('só os para continuar, parados há um tempo', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Na Fila'),
          startedGame('Parado', daysAgo: 100),
          startedGame('Recente', daysAgo: 3),
          startedGame('Sem Registro'),
        ],
      );
      await openPick(tester);
      await chooseFilters(tester, ['Novos', 'Sem fim']);
      await chooseFilters(tester, ['Mais de 1 mês']);
      expect(topCard(library), 'Parado');
      expect(
        onFrontCard('Continuar, você não joga há 3 meses'),
        findsOneWidget,
      );

      await like(tester);
      expect(library.byId('parado')!.upNextAt, isNotNull);
      expect(find.text('Nada com esses filtros'), findsOneWidget);
      expect(
        find.textContaining('1 jogo não tem registro da última vez'),
        findsOneWidget,
      );
    });

    testWidgets('sem registro não inventa um tempo', (tester) async {
      await pumpApp(tester, games: [startedGame('Sem Registro')]);
      await openPick(tester);
      expect(
        find.text('Continuar, sem registro de quando você jogou'),
        findsOneWidget,
      );
    });

    testWidgets('já tenho ou não tenho', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Portal', stores: ['Steam']),
          testGame('Uncharted', stores: ['PlayStation']),
        ],
      );
      await openPick(tester);
      await chooseFilters(tester, ['Já tenho']);
      expect(topCard(library), 'Portal');
      await chooseFilters(tester, ['Não tenho']);
      expect(topCard(library), 'Uncharted');
    });

    testWidgets('jogos novos: gênero vai para o RAWG, o resto não aparece', (
      tester,
    ) async {
      final calls = <Uri>[];
      await pumpApp(
        tester,
        games: [testGame('Blocos', genre: 'Puzzle')],
        catalog: RawgClient(
          apiKey: 'teste',
          httpClient: MockClient((request) async {
            calls.add(request.url);
            return rawgResponse([rawgGame(1, 'Pista', genre: 'racing')]);
          }),
        ),
      );
      await openPick(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      expect(find.text('O que entra'), findsNothing);
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1), reason: 'nada mudou');

      await chooseFilters(tester, ['Puzzle', 'PC']);
      expect(calls, hasLength(2));
      expect(calls.last.queryParameters['genres'], 'puzzle');
      expect(calls.last.queryParameters['parent_platforms'], '1');
    });
  });

  testWidgets('tela pequena com fonte grande não estoura', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      games: [
        for (final genre in GameOptions.categories)
          testGame(
            'Um jogo de nome bem comprido de $genre',
            genre: genre,
            platform: 'PlayStation',
            tags: ['História forte', 'Difícil', 'Relaxante'],
            status: GameStatus.continuar,
          ),
      ],
    );
    tester.view.physicalSize = const Size(360 * 3, 700 * 3);
    await tester.pumpAndSettle();
    await openPick(tester);
    await chooseFilters(tester, ['Já tenho', 'PlayStation', 'Estratégia']);
    expect(find.textContaining('Estratégia'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  group('o que entra no baralho', () {
    test('novos, para continuar e sem fim', () {
      DeckGroup? groupOf(GameStatus status, {bool endless = false}) =>
          DeckGroup.of(testGame('X', status: status, endless: endless));
      expect(groupOf(GameStatus.novo), DeckGroup.novos);
      expect(groupOf(GameStatus.continuar), DeckGroup.continuar);
      expect(groupOf(GameStatus.finalizado), isNull);
      expect(groupOf(GameStatus.finalizado, endless: true), DeckGroup.semFim);
      expect(groupOf(GameStatus.jogando), isNull);
      expect(groupOf(GameStatus.larguei), isNull);
    });

    testWidgets('o card de continuar mostra a anotação', (tester) async {
      await pumpApp(
        tester,
        games: [
          testGame(
            'Persona 4',
            status: GameStatus.continuar,
          ).copyWith(notes: 'Fazer o final verdadeiro'),
        ],
      );
      await openPick(tester);
      expect(find.text('Falta: Fazer o final verdadeiro'), findsOneWidget);
    });

    testWidgets('uma franquia ocupa um card só, e pular vale para ela', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame("Assassin's Creed II", releaseYear: 2009),
          testGame("Assassin's Creed", releaseYear: 2007),
          testGame("Assassin's Creed: Unity", releaseYear: 2014),
          testGame('Celeste'),
        ],
      );
      await openPick(tester);
      final seen = {topCard(library)};
      await skip(tester);
      seen.add(topCard(library));
      expect(seen, {"Assassin's Creed", 'Celeste'});
      await skip(tester);
      expect(seen, contains(topCard(library)));
    });
  });

  group('próximos', () {
    testWidgets('curtir separa o jogo; jogar pergunta do que estava jogando', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Celeste'),
          testGame('Hades', status: GameStatus.jogando),
        ],
      );
      await openPick(tester);
      await like(tester);
      expect(library.byId('celeste')!.status, GameStatus.novo);
      expect(library.upNext.single.name, 'Celeste');

      await openUpNext(tester);
      await tester.tap(find.byTooltip('Jogar Celeste'));
      await tester.pumpAndSettle();
      expect(find.text('E Hades?'), findsOneWidget);

      await tester.tap(find.text('Volto depois'));
      await tester.pumpAndSettle();
      expect(find.text('Bora jogar!'), findsOneWidget);
      expect(library.byId('hades')!.status, GameStatus.continuar);
      expect(library.byId('celeste')!.status, GameStatus.jogando);
      expect(library.byId('celeste')!.daysSincePlayed(), 0);
      expect(library.upNext, isEmpty);
    });

    testWidgets('desistir da pergunta não muda nada', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Celeste').copyWith(upNextAt: DateTime(2026, 12, 1)),
          testGame('Hades', status: GameStatus.jogando),
        ],
      );
      await openPick(tester);
      await openUpNext(tester);
      await tester.tap(find.byTooltip('Jogar Celeste'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 30));
      await tester.pumpAndSettle();
      expect(library.byId('hades')!.status, GameStatus.jogando);
      expect(library.byId('celeste')!.status, GameStatus.novo);
      expect(library.upNext, hasLength(1));
    });

    group('ao começar um deles', () {
      Game waiting(String name, int day) =>
          testGame(name).copyWith(upNextAt: DateTime(2026, 12, day));

      Future<LibraryController> playCeleste(
        WidgetTester tester, {
        List<Game> others = const [],
      }) async {
        final library = await pumpApp(
          tester,
          games: [waiting('Celeste', 1), ...others],
        );
        await openPick(tester);
        await openUpNext(tester);
        await tester.tap(find.byTooltip('Jogar Celeste'));
        await tester.pumpAndSettle();
        return library;
      }

      testWidgets('dá para limpar os outros', (tester) async {
        final library = await playCeleste(
          tester,
          others: [waiting('Hades', 2), waiting('Tunic', 3)],
        );
        expect(library.byId('celeste')!.status, GameStatus.jogando);
        expect(find.text('E os outros 2 de Próximos?'), findsOneWidget);

        await tester.tap(find.text('Limpar a lista'));
        await tester.pumpAndSettle();
        expect(library.upNext, isEmpty);
        expect(library.byId('hades')!.status, GameStatus.novo);
        expect(find.text('Bora jogar!'), findsOneWidget);
      });

      testWidgets('dá para deixar os outros, também sem responder', (
        tester,
      ) async {
        final library = await playCeleste(
          tester,
          others: [waiting('Hades', 2)],
        );
        expect(find.text('E Hades, em Próximos?'), findsOneWidget);
        await tester.tapAt(const Offset(195, 30));
        await tester.pumpAndSettle();
        expect(library.byId('celeste')!.status, GameStatus.jogando);
        expect(library.upNext.single.name, 'Hades');
        expect(find.text('Bora jogar!'), findsOneWidget);
      });

      testWidgets('não pergunta se ele era o único', (tester) async {
        await playCeleste(tester);
        expect(find.text('Limpar a lista'), findsNothing);
        expect(find.text('Bora jogar!'), findsOneWidget);
      });

      testWidgets('pergunta também na tela do jogo', (tester) async {
        final library = await pumpApp(
          tester,
          games: [waiting('Celeste', 1), waiting('Hades', 2)],
        );
        await openPick(tester);
        await openUpNext(tester);
        await tester.tap(find.text('Celeste'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jogando').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Limpar a lista'));
        await tester.pumpAndSettle();
        expect(library.playing.single.name, 'Celeste');
        expect(library.upNext, isEmpty);
      });

      testWidgets('não pergunta se o jogo não estava na lista', (tester) async {
        final library = await pumpApp(
          tester,
          games: [testGame('Celeste'), waiting('Hades', 2)],
        );
        await tester.tap(find.text('Celeste').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jogando').last);
        await tester.pumpAndSettle();
        expect(library.playing.single.name, 'Celeste');
        expect(find.text('Limpar a lista'), findsNothing);
        expect(library.upNext.single.name, 'Hades');
      });

      testWidgets('os limpos voltam para o fim da fila', (tester) async {
        final library = await pumpApp(
          tester,
          games: [for (var i = 0; i < 8; i++) testGame('$i jogo')],
        );
        await openPick(tester);
        final liked = topCard(library);
        await like(tester);
        await library.clearUpNext();
        await tester.pumpAndSettle();
        for (var i = 0; i < 7; i++) {
          expect(topCard(library), isNot(liked));
          await skip(tester);
        }
        expect(topCard(library), liked);
      });
    });

    testWidgets('dá para tirar da lista', (tester) async {
      final library = await pumpApp(
        tester,
        games: [testGame('Celeste').copyWith(upNextAt: DateTime(2026, 12, 1))],
      );
      await openPick(tester);
      expect(find.text('Nada para escolher'), findsOneWidget);
      await openUpNext(tester);
      await tester.tap(find.byTooltip('Tirar Celeste de Próximos'));
      await tester.pumpAndSettle();
      expect(library.upNext, isEmpty);
      expect(find.text('Nada separado ainda'), findsOneWidget);
    });
  });

  group('registro dos gestos', () {
    testWidgets('guarda a nota do momento e o grupo', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame(
            'Hades',
            genre: 'RPG',
            status: GameStatus.finalizado,
            rating: 5,
          ),
          testGame('Tunic', genre: 'RPG'),
          testGame('Fifa', genre: 'Esportes'),
        ],
      );
      await openPick(tester);
      await skip(tester);
      await skip(tester);

      final byName = {for (final s in library.signals) s.gameName: s};
      expect(byName.keys, {'Tunic', 'Fifa'});
      expect(byName['Tunic']!.group, 'novos');
      expect(byName['Tunic']!.drawn, isFalse);
      expect(byName['Tunic']!.score.keys, {
        'taste',
        'mood',
        'skipped',
        'repeated',
      });
      // A nota é de antes do gesto: o pulo do próprio jogo não entra.
      expect(byName['Tunic']!.score['skipped'], 0);
      expect(
        byName['Tunic']!.score['taste'],
        greaterThan(byName['Fifa']!.score['taste']!),
      );
    });

    testWidgets('marca o que veio do sorteio, também depois de voltar', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 8; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      await tester.tap(find.byTooltip('Sortear um jogo'));
      await tester.pumpAndSettle();
      await skip(tester);
      expect(library.signals.single.drawn, isTrue);

      await goBack(tester);
      await like(tester);
      expect(library.signals.single.drawn, isTrue);

      await skip(tester);
      expect(library.signals.last.drawn, isFalse);
    });

    testWidgets('anota quando o curtido começa a ser jogado', (tester) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 4; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      await like(tester);
      await like(tester);
      final chosen = library.upNext.first;
      expect(library.signals.map((s) => s.playedAt), [null, null]);

      await library.setStatus(chosen.id, GameStatus.jogando);
      expect(library.signals.first.gameId, chosen.id);
      expect(library.signals.first.playedAt, isNotNull);
      expect(library.signals.last.playedAt, isNull);
    });

    test('vai e volta do backup, com ou sem a nota', () {
      final signal = SwipeSignal(
        gameName: 'Tunic',
        liked: true,
        source: 'fila',
        at: DateTime(2026, 12, 24),
        group: 'novos',
        score: const {'taste': 0.123456, 'skipped': -0.0},
        drawn: true,
        playedAt: DateTime(2026, 12, 25),
      );
      final json =
          jsonDecode(jsonEncode(signal.toJson())) as Map<String, dynamic>;
      final copy = SwipeSignal.fromJson(json);
      expect(copy.score, {'taste': 0.1235, 'skipped': 0});
      expect((copy.group, copy.drawn), ('novos', true));
      expect(copy.playedAt, DateTime(2026, 12, 25));

      // Como eram guardados antes.
      for (final key in ['group', 'score', 'drawn', 'playedAt']) {
        json.remove(key);
      }
      final old = SwipeSignal.fromJson(json);
      expect(old.score, isEmpty);
      expect((old.group, old.drawn, old.playedAt), (null, false, null));
    });
  });

  group('voltar', () {
    testWidgets('desfaz os gestos, do último para o primeiro', (tester) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 6; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      final first = topCard(library);
      await goBack(tester);
      expect(topCard(library), first, reason: 'ainda não há o que desfazer');

      await skip(tester);
      final second = topCard(library);
      await like(tester);
      expect(library.upNext.single.name, second);
      expect(library.signals, hasLength(2));

      await goBack(tester);
      expect(topCard(library), second);
      expect(library.upNext, isEmpty);
      expect(library.signals.single.gameName, first);

      await goBack(tester);
      expect(topCard(library), first);
      expect(library.signals, isEmpty);
    });

    testWidgets('o card entra pelo lado de onde saiu', (tester) async {
      await pumpApp(tester, games: [testGame('Celeste'), testGame('Hades')]);
      await openPick(tester);
      final center = tester.getCenter(find.byType(SwipeCard)).dx;
      Future<double> positionAfterBack() async {
        await tester.tap(find.byTooltip('Voltar ao card anterior'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final card = find.descendant(
          of: find.byType(SwipeCard),
          matching: find.byType(KeyedSubtree),
        );
        final position = tester.getCenter(card.first).dx;
        await tester.pumpAndSettle();
        expect(tester.getCenter(card.first).dx, center);
        return position;
      }

      await skip(tester);
      expect(await positionAfterBack(), lessThan(center));
      await like(tester);
      expect(await positionAfterBack(), greaterThan(center));
    });

    testWidgets('vale para o último card do baralho', (tester) async {
      final library = await pumpApp(tester, games: [testGame('Celeste')]);
      await openPick(tester);
      await like(tester);
      expect(find.text('Nada para escolher'), findsOneWidget);
      await goBack(tester);
      expect(topCard(library), 'Celeste');
      expect(library.upNext, isEmpty);
    });

    testWidgets('não mexe no jogo que já começou a ser jogado', (tester) async {
      final library = await pumpApp(
        tester,
        games: [testGame('Celeste'), testGame('Hades')],
      );
      await openPick(tester);
      await like(tester);
      final liked = library.upNext.single;
      await library.setStatus(liked.id, GameStatus.jogando);
      await tester.pumpAndSettle();
      final front = topCard(library);
      await goBack(tester);
      expect(library.byId(liked.id)!.status, GameStatus.jogando);
      expect(onFrontCard(front), findsOneWidget);
    });

    testWidgets('tira da biblioteca o jogo novo que tinha entrado', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        catalog: RawgClient(
          apiKey: 'teste',
          httpClient: MockClient(
            (request) async =>
                rawgResponse([rawgGame(1, 'Pista'), rawgGame(2, 'Rampa')]),
          ),
        ),
      );
      await openPick(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quero'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver mais jogos'));
      await tester.pumpAndSettle();
      expect(library.games.single.name, 'Pista');

      await goBack(tester);
      expect(library.games, isEmpty);
      expect(onFrontCard('Pista'), findsOneWidget);

      await skip(tester);
      expect(onFrontCard('Rampa'), findsOneWidget);
      await goBack(tester);
      expect(onFrontCard('Pista'), findsOneWidget);
    });
  });

  group('ordem da fila', () {
    testWidgets('mudanças na biblioteca não trocam o card da frente', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 12; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      final top = topCard(library);

      await library.add(testGame('Novato', genre: 'RPG'));
      await tester.pumpAndSettle();
      expect(topCard(library), top);

      await library.add(
        testGame(
          'Hades',
          genre: 'RPG',
          status: GameStatus.finalizado,
          rating: 5,
        ),
      );
      await library.setNotes(library.games.last.id, 'depois eu vejo');
      await tester.pumpAndSettle();
      expect(topCard(library), top);

      // Só sai da frente se deixar a fila.
      await library.setStatus(
        library.games.firstWhere((g) => g.name == top).id,
        GameStatus.finalizado,
      );
      await tester.pumpAndSettle();
      expect(topCard(library), isNot(top));
    });

    testWidgets('quem foi pulado só volta depois dos outros', (tester) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 5; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      final round = <String>[];
      for (var i = 0; i < 5; i++) {
        round.add(topCard(library));
        await skip(tester);
      }
      expect(round.toSet(), hasLength(5));
      expect(topCard(library), round.first);
    });

    testWidgets('gestos ensinam o gosto da pessoa', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Masmorra', genre: 'RPG', tags: ['Difícil']),
        ],
      );
      await openPick(tester);
      await skip(tester);
      expect(library.signals.single.genre, 'RPG');
      expect(library.signals.single.tags, ['Difícil']);
    });

    testWidgets('biblioteca de 750 jogos sem gênero nem tags', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          for (var i = 0; i < 750; i++)
            testGame('${i.toString().padLeft(3, '0')} jogo', platform: 'PC'),
        ],
      );
      await openPick(tester);
      expect(
        find.descendant(
          of: find.byType(SwipeCard),
          matching: find.textContaining('Na sua fila'),
        ),
        findsOneWidget,
      );

      final round = <String>[];
      for (var i = 0; i < 8; i++) {
        round.add(topCard(library));
        await skip(tester);
      }
      expect(round.toSet(), hasLength(8));
      expect(round, isNot([...round]..sort()));
      expect(tester.takeException(), isNull);
    });
  });

  group('jogos novos', () {
    testWidgets('o gosto da pessoa guia o pedido, a ordem e o motivo', (
      tester,
    ) async {
      final calls = <Uri>[];
      final catalog = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          calls.add(request.url);
          return rawgResponse([
            rawgGame(1, 'Mais Popular'),
            rawgGame(2, 'Masmorra', genre: 'role-playing-games-rpg'),
          ]);
        }),
      );
      await pumpApp(
        tester,
        catalog: catalog,
        games: [
          testGame(
            'Hades',
            genre: 'RPG',
            status: GameStatus.finalizado,
            rating: 5,
          ),
          // Estar na fila não conta como gosto.
          testGame('Jogo 1', genre: 'Corrida'),
          testGame('Jogo 2', genre: 'Corrida'),
        ],
      );
      await openPick(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();

      expect(calls.first.queryParameters['genres'], 'role-playing-games-rpg');
      expect(find.text('Masmorra'), findsOneWidget);
      expect(find.text('Parecido com Hades'), findsOneWidget);

      await skip(tester);
      expect(find.text('Mais Popular'), findsOneWidget);
      expect(find.text('Popular no RAWG'), findsOneWidget);
    });

    testWidgets('página só com jogos que a pessoa já tem não encerra a lista', (
      tester,
    ) async {
      final catalog = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          if (request.url.queryParameters['page'] != '1') {
            return rawgResponse([rawgGame(99, 'Novidade')]);
          }
          return rawgResponse([
            for (var i = 0; i < 20; i++) rawgGame(i, '$i jogo'),
          ], more: true);
        }),
      );
      await pumpApp(
        tester,
        catalog: catalog,
        games: [for (var i = 0; i < 20; i++) testGame('$i jogo')],
      );
      await openPick(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();
      expect(find.text('Novidade'), findsOneWidget);
    });

    testWidgets('trocar o filtro no meio da carga ignora a resposta antiga', (
      tester,
    ) async {
      final slow = Completer<http.Response>();
      final catalog = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          final platform = request.url.queryParameters['parent_platforms'];
          if (platform == null) return slow.future;
          return rawgResponse([rawgGame(2, 'Jogo do Switch')]);
        }),
      );
      await pumpApp(tester, catalog: catalog);
      await openPick(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pump();

      // Ainda carregando sem filtro: escolhe Switch.
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Plataforma'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Switch'));
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);

      slow.complete(rawgResponse([rawgGame(1, 'Jogo sem filtro')]));
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);
      expect(find.text('Jogo sem filtro'), findsNothing);
    });
  });
}

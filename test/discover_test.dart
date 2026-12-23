import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/discover/discover_filter.dart';
import 'package:nexplay/features/discover/widgets/swipe_card.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/game_options.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

import 'helpers.dart';

/// Um jogo no formato da resposta do RAWG.
Map<String, dynamic> rawgGame(int id, String name, {String genre = 'action'}) =>
    {
      'id': id,
      'name': name,
      'genres': [
        {'slug': genre},
      ],
    };

http.Response rawgResponse(List<Map<String, dynamic>> games) => http.Response(
  jsonEncode({'results': games}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> openDiscover(WidgetTester tester) async {
  await tester.tap(find.text('Descobrir'));
  await tester.pumpAndSettle();
}

/// O jogo do card da frente.
String topCard(LibraryController library) => library.games
    .map((game) => game.name)
    .singleWhere((name) => onFrontCard(name).evaluate().isNotEmpty);

/// Um texto só no card da frente: os de trás mostram os próximos jogos.
Finder onFrontCard(String text) =>
    find.descendant(of: find.byType(SwipeCard), matching: find.text(text));

Future<void> skip(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Pular'));
  await tester.pumpAndSettle();
}

/// Um jogo em Jogando; sem [daysAgo], não há registro da última vez.
Game startedGame(String name, {int? daysAgo}) {
  final game = testGame(name, status: GameStatus.jogando);
  if (daysAgo == null) return game;
  return game.copyWith(
    lastPlayedAt: DateTime.now().subtract(Duration(days: daysAgo)),
  );
}

/// Escolhe as opções na folha de filtros e aplica.
Future<void> chooseFilters(WidgetTester tester, List<String> options) async {
  await tester.tap(find.byTooltip(RegExp('^Filtros')));
  await tester.pumpAndSettle();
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
    await openDiscover(tester);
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
          for (var i = 0; i < 3; i++) testGame('Masmorra $i', genre: 'RPG'),
          for (var i = 0; i < 20; i++) testGame('Jogo $i'),
        ],
      );
      await openDiscover(tester);
      await chooseFilters(tester, ['RPG']);

      for (var i = 0; i < 15; i++) {
        final before = topCard(library);
        await tester.tap(find.byTooltip('Sortear um jogo'));
        await tester.pumpAndSettle();
        expect(topCard(library), isNot(before));
        expect(topCard(library), startsWith('Masmorra'));
      }
      expect(library.signals, isEmpty, reason: 'sortear não é um gesto');

      // O sorteado fica na frente mesmo se a biblioteca mudar.
      final drawn = topCard(library);
      await library.add(testGame('Masmorra 9', genre: 'RPG'));
      await tester.pumpAndSettle();
      expect(topCard(library), drawn);
    });

    testWidgets('também sorteia quem já foi pulado', (tester) async {
      final library = await pumpApp(
        tester,
        games: [testGame('Jogo 1'), testGame('Jogo 2')],
      );
      await openDiscover(tester);
      final first = topCard(library);
      await skip(tester);
      await tester.tap(find.byTooltip('Sortear um jogo'));
      await tester.pumpAndSettle();
      expect(topCard(library), first);
      await skip(tester);
      expect(topCard(library), isNot(first));
    });

    testWidgets('com um jogo só não há o que sortear', (tester) async {
      await pumpApp(tester, games: [testGame('Jogo 1')]);
      await openDiscover(tester);
      await tester.tap(find.byTooltip('Sortear um jogo'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Jogo 1'), findsOneWidget);
    });
  });

  group('filtro', () {
    test('já começados pelo tempo sem jogar', () {
      final now = DateTime(2026, 12, 23);
      bool matches(LastPlayed lastPlayed, DateTime? played) {
        final game = testGame('Hades', status: GameStatus.jogando);
        return DiscoverFilter(started: true, lastPlayed: lastPlayed).matches(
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
      await openDiscover(tester);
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
      await openDiscover(tester);
      await chooseFilters(tester, ['PC']);
      expect(find.text('Nada com esses filtros'), findsOneWidget);
      await chooseFilters(tester, ['Limpar']);
      expect(find.text('Masmorra'), findsOneWidget);
    });

    testWidgets('retomar um jogo já começado', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          testGame('Na Fila'),
          startedGame('Parado', daysAgo: 100),
          startedGame('Recente', daysAgo: 3),
          startedGame('Sem Registro'),
        ],
      );
      await openDiscover(tester);
      await chooseFilters(tester, ['Já começados', 'Mais de 1 mês']);
      expect(topCard(library), 'Parado');
      expect(find.text('Você não joga há 3 meses'), findsOneWidget);

      await tester.tap(find.byTooltip('Jogar agora'));
      await tester.pumpAndSettle();
      expect(find.text('Parado ficou marcado como jogado hoje.'), findsOne);
      expect(library.byId('parado')!.daysSincePlayed(), 0);
      expect(library.byId('parado')!.status, GameStatus.jogando);

      await tester.tap(find.text('Continuar descobrindo'));
      await tester.pumpAndSettle();
      expect(find.text('Nada com esses filtros'), findsOneWidget);
      expect(
        find.textContaining('1 jogo já começado não tem registro'),
        findsOneWidget,
      );
    });

    testWidgets('já começado sem registro não inventa um tempo', (
      tester,
    ) async {
      await pumpApp(tester, games: [startedGame('Sem Registro')]);
      await openDiscover(tester);
      await chooseFilters(tester, ['Já começados']);
      expect(find.text('Sem registro de quando você jogou'), findsOneWidget);
    });

    testWidgets('jogos novos: gênero vai para o RAWG, situação não aparece', (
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
      await openDiscover(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Situação'), findsNothing);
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
            status: GameStatus.jogando,
          ),
      ],
    );
    tester.view.physicalSize = const Size(360 * 3, 700 * 3);
    await tester.pumpAndSettle();
    await openDiscover(tester);
    await chooseFilters(tester, ['Já começados', 'PlayStation', 'Estratégia']);
    expect(find.textContaining('Estratégia'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  group('ordem da fila', () {
    testWidgets('mudanças na biblioteca não trocam o card da frente', (
      tester,
    ) async {
      final library = await pumpApp(
        tester,
        games: [for (var i = 0; i < 12; i++) testGame('Jogo $i')],
      );
      await openDiscover(tester);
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
        games: [for (var i = 0; i < 5; i++) testGame('Jogo $i')],
      );
      await openDiscover(tester);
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
      await openDiscover(tester);
      await skip(tester);
      expect(library.signals.single.genre, 'RPG');
      expect(library.signals.single.tags, ['Difícil']);
    });

    testWidgets('biblioteca de 750 jogos sem gênero nem tags', (tester) async {
      final library = await pumpApp(
        tester,
        games: [
          for (var i = 0; i < 750; i++)
            testGame('Jogo ${i.toString().padLeft(3, '0')}', platform: 'PC'),
        ],
      );
      await openDiscover(tester);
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
      await openDiscover(tester);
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
            for (var i = 0; i < 20; i++) rawgGame(i, 'Jogo $i'),
          ]);
        }),
      );
      await pumpApp(
        tester,
        catalog: catalog,
        games: [for (var i = 0; i < 20; i++) testGame('Jogo $i')],
      );
      await openDiscover(tester);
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
      await openDiscover(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pump();

      // Ainda carregando sem filtro: escolhe Switch.
      await tester.tap(find.byTooltip('Filtros'));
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

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';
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

/// O jogo do card da frente (os de trás não têm texto).
String topCard(LibraryController library) => library.games
    .map((game) => game.name)
    .singleWhere((name) => find.text(name).evaluate().isNotEmpty);

Future<void> skip(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Pular'));
  await tester.pumpAndSettle();
}

void main() {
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
      expect(find.textContaining('Na sua fila'), findsOneWidget);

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
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);

      slow.complete(rawgResponse([rawgGame(1, 'Jogo sem filtro')]));
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);
      expect(find.text('Jogo sem filtro'), findsNothing);
    });
  });
}

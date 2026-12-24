import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/state/catalog_feed.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

import 'helpers.dart';

Map<String, dynamic> rawgGame(int id, String name) => {
  'id': id,
  'name': name,
  'released': '2026-11-20',
  'background_image': 'https://media.rawg.io/media/games/$id.jpg',
  'genres': [
    {'slug': 'action'},
  ],
};

http.Response jsonResponse(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// RAWG de mentira: [onList] responde às listagens e cada chamada a
/// `/api/games` fica guardada em [calls].
RawgClient fakeRawg(
  List<Uri> calls,
  Future<http.Response> Function(Map<String, String> params) onList,
) {
  return RawgClient(
    apiKey: 'teste',
    now: () => DateTime(2026, 12, 23),
    httpClient: MockClient((request) async {
      if (request.url.path != '/api/games') {
        return jsonResponse({'description_raw': 'Uma descrição.'});
      }
      calls.add(request.url);
      return onList(request.url.queryParameters);
    }),
  );
}

/// A fonte padrão dos testes é bem mais larga que as do app; com as de verdade
/// dá para saber se o texto cabe.
Future<void> loadAppFonts() async {
  for (final (family, files) in [
    ('DM Sans', ['DMSans-Regular', 'DMSans-SemiBold', 'DMSans-Bold']),
    ('Bricolage Grotesque', ['BricolageGrotesque-Bold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  group('capa do RAWG', () {
    String? cover(Object? url) => RawgClient.parseGame({
      'id': 1,
      'name': 'Hollow Knight',
      'background_image': url,
    }).imageUrl;

    test('pede o tamanho certo para cada lugar', () {
      const base = 'https://media.rawg.io/media';
      for (final folder in ['games', 'screenshots']) {
        final url = '$base/$folder/a/b.jpg';
        final small = rawgCoverUrl(url, small: true);
        expect(small, '$base/crop/600/400/$folder/a/b.jpg');
        expect(
          rawgCoverUrl(url, small: false),
          '$base/resize/1280/-/$folder/a/b.jpg',
        );
        expect(rawgCoverUrl(small, small: false), small, reason: 'já reduzida');
      }
      const other = 'https://exemplo.com/media/games/a.jpg';
      expect(rawgCoverUrl(other, small: true), other);
    });

    test('aceita URL ausente ou de outro formato', () {
      expect(cover(null), isNull);
      expect(cover(''), isNull);
      expect(cover(42), isNull);
      expect(
        cover('https://media.rawg.io/media/screenshots/a.jpg'),
        'https://media.rawg.io/media/screenshots/a.jpg',
      );
    });
  });

  group('filtros', () {
    test('época vira intervalo de datas', () {
      final today = DateTime(2026, 3, 1, 22, 30);
      expect(ReleasePeriod.ultimos60Dias.dates(today), '2025-12-31,2026-03-01');
      expect(
        ReleasePeriod.ultimos12Meses.dates(today),
        '2025-03-01,2026-03-01',
      );
      expect(ReleasePeriod.ultimos5Anos.dates(today), '2021-03-01,2026-03-01');
      expect(ReleasePeriod.antesDe2010.dates(today), '1950-01-01,2009-12-31');
    });

    test('vão junto com o texto da busca', () async {
      final calls = <Uri>[];
      final client = fakeRawg(calls, (_) async => jsonResponse({}));
      await client.search(
        'celeste',
        filters: const CatalogFilters(
          platform: 'Nintendo',
          genre: 'Aventura',
          period: ReleasePeriod.antesDe2010,
        ),
      );
      final params = calls.single.queryParameters;
      expect(params['search'], 'celeste');
      expect(params['parent_platforms'], '7');
      expect(params['genres'], 'adventure');
      expect(params['dates'], '1950-01-01,2009-12-31');
      // A API ordena por relevância quando não pedimos outra ordem.
      expect(params, isNot(contains('ordering')));
    });

    test('sem filtro não manda parâmetro extra', () async {
      final calls = <Uri>[];
      final client = fakeRawg(calls, (_) async => jsonResponse({}));
      await client.search('celeste');
      expect(
        calls.single.queryParameters.keys,
        unorderedEquals(['search', 'search_precise', 'page_size', 'key']),
      );
    });

    test('populares: descarta jogo sem capa e sabe se tem mais', () async {
      final calls = <Uri>[];
      final client = fakeRawg(
        calls,
        (_) async => jsonResponse({
          'next': 'https://api.rawg.io/api/games?page=3',
          'results': [
            rawgGame(1, 'Com capa'),
            rawgGame(2, 'Sem capa')..remove('background_image'),
          ],
        }),
      );
      final page = await client.popular(
        const CatalogFilters(period: ReleasePeriod.ultimos60Dias),
        page: 2,
      );
      expect(page.games.map((g) => g.name), ['Com capa']);
      expect(page.hasMore, isTrue);
      final params = calls.single.queryParameters;
      expect(params['dates'], '2026-10-24,2026-12-23');
      expect(params['ordering'], '-added');
      expect(params['page'], '2');
    });
  });

  test('falha de TLS vira mensagem amigável', () {
    final client = fakeRawg([], (_) async => throw const HandshakeException());
    expect(client.search('celeste'), throwsA(isA<RawgException>()));
  });

  group('filtros na tela Adicionar', () {
    Future<void> searchFor(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip('Adicionar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
    }

    Future<void> choose(WidgetTester tester, List<String> options) async {
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await openFilterGroups(tester);
      for (final option in options) {
        await tester.ensureVisible(find.text(option));
        await tester.tap(find.text(option));
        await tester.pump();
      }
      await tester.tap(find.text('Ver jogos'));
      await tester.pumpAndSettle();
    }

    testWidgets('a busca pelo nome não mostra DLC', (tester) async {
      final client = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient(
          (request) async => jsonResponse(
            request.url.path == '/api/games'
                ? {
                    'results': [
                      rawgGame(1, 'The Alters: Last Variable'),
                      rawgGame(2, 'The Alters'),
                    ],
                  }
                : {'description_raw': 'This DLC follows the ending.'},
          ),
        ),
      );
      await pumpApp(tester, catalog: client);
      await searchFor(tester, 'alters');
      await tester.pumpAndSettle();
      expect(find.text('1 resultado'), findsOneWidget);
      expect(find.text('The Alters'), findsWidgets);
      expect(find.text('The Alters: Last Variable'), findsNothing);
    });

    testWidgets('aplica, mostra o que está ativo e limpa', (tester) async {
      final calls = <Uri>[];
      await pumpApp(
        tester,
        catalog: fakeRawg(calls, (_) async => jsonResponse({'results': []})),
      );
      await searchFor(tester, 'celeste');
      await choose(tester, ['Xbox', 'Antes de 2010', 'RPG']);

      expect(calls, hasLength(2));
      final params = calls.last.queryParameters;
      expect(params['search'], 'celeste');
      expect(params['parent_platforms'], '3');
      expect(params['genres'], 'role-playing-games-rpg');
      expect(params['dates'], '1950-01-01,2009-12-31');
      expect(find.text('Xbox · RPG · Antes de 2010'), findsOneWidget);
      expect(find.byTooltip('Filtros (em uso)'), findsOneWidget);

      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();
      expect(calls.last.queryParameters, isNot(contains('genres')));
      expect(find.byTooltip('Filtros'), findsOneWidget);
    });

    testWidgets('resposta antiga não aparece depois de trocar o filtro', (
      tester,
    ) async {
      final semFiltro = Completer<http.Response>();
      final comFiltro = Completer<http.Response>();
      await pumpApp(
        tester,
        catalog: fakeRawg(
          [],
          (params) => params.containsKey('genres')
              ? comFiltro.future
              : semFiltro.future,
        ),
      );
      await searchFor(tester, 'celeste');
      // O carregando da busca nunca para, então nada de pumpAndSettle aqui.
      Future<void> settle() => tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pump();
      await settle();
      await tester.tap(find.text('Gênero'));
      await settle();
      await tester.ensureVisible(find.text('RPG'));
      await tester.tap(find.text('RPG'));
      await tester.tap(find.text('Ver jogos'));
      await tester.pump();
      await settle();

      semFiltro.complete(
        jsonResponse({
          'results': [rawgGame(1, 'Resultado antigo')],
        }),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Resultado antigo'), findsNothing);

      comFiltro.complete(
        jsonResponse({
          'results': [rawgGame(2, 'Resultado novo')],
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Resultado antigo'), findsNothing);
      expect(find.text('Resultado novo'), findsWidgets);
    });
  });

  group('aba Descobrir', () {
    const emAlta = '2025-12-23,2026-12-23';

    Future<http.Response> shelves(Map<String, String> params) async =>
        jsonResponse({
          'results': switch (params) {
            {'metacritic': _} => [rawgGame(4, 'Tunic')],
            {'dates': emAlta} => [
              rawgGame(1, 'Celeste'),
              rawgGame(2, 'Balatro'),
            ],
            {'dates': _} => [rawgGame(3, 'Outer Wilds')],
            _ => [rawgGame(5, 'Do gênero ${params['genres']}')],
          },
        });

    Future<void> openTab(WidgetTester tester, String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<void> scrollTo(WidgetTester tester, Finder finder) =>
        tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find.byType(Scrollable).hitTestable().first,
        );

    testWidgets('só carrega ao abrir a aba, e uma vez por sessão', (
      tester,
    ) async {
      final calls = <Uri>[];
      await pumpApp(tester, catalog: fakeRawg(calls, shelves));
      expect(calls, isEmpty);

      await openTab(tester, 'Descobrir');
      expect(find.text('Celeste'), findsOneWidget);
      expect(find.text('Outer Wilds'), findsOneWidget);
      // Sem histórico não há o que recomendar.
      expect(find.text('Recomendados pra você'), findsNothing);

      final before = calls.length;
      await openTab(tester, 'Biblioteca');
      await openTab(tester, 'Descobrir');
      expect(calls, hasLength(before));
    });

    testWidgets('recomenda pelos gêneros de que a pessoa gosta', (
      tester,
    ) async {
      final calls = <Uri>[];
      await pumpApp(
        tester,
        catalog: fakeRawg(calls, shelves),
        games: [
          testGame(
            'Hades',
            genre: 'RPG',
            status: GameStatus.finalizado,
            rating: 5,
          ),
          testGame('Forza', genre: 'Corrida'),
        ],
      );
      await openTab(tester, 'Descobrir');
      expect(find.text('Recomendados pra você'), findsOneWidget);
      expect(find.text('Pelo seu gosto: RPG'), findsOneWidget);
      expect(find.text('Tunic'), findsOneWidget);
      expect(calls.first.queryParameters['genres'], 'role-playing-games-rpg');
    });

    testWidgets('por gênero: troca a fileira sem repetir pedidos', (
      tester,
    ) async {
      final calls = <Uri>[];
      await pumpApp(tester, catalog: fakeRawg(calls, shelves));
      await openTab(tester, 'Descobrir');
      await scrollTo(tester, find.text('Do gênero action'));

      await tester.ensureVisible(find.text('Aventura'));
      await openTab(tester, 'Aventura');
      expect(find.text('Do gênero adventure'), findsOneWidget);
      final before = calls.length;
      // Os cards também mostram o gênero; este é o nome da aba.
      await tester.ensureVisible(find.bySemanticsLabel('Ação'));
      await tester.tap(find.bySemanticsLabel('Ação'));
      await tester.pumpAndSettle();
      expect(find.text('Do gênero action'), findsOneWidget);
      expect(calls, hasLength(before));
    });

    testWidgets('não mostra o que já está na biblioteca', (tester) async {
      await pumpApp(
        tester,
        games: [testGame('Celeste')],
        catalog: fakeRawg([], shelves),
      );
      await openTab(tester, 'Descobrir');
      expect(find.text('Balatro'), findsOneWidget);
      expect(find.text('Celeste'), findsNothing);
    });

    testWidgets('adiciona pela capa, e dá para desfazer', (tester) async {
      final library = await pumpApp(tester, catalog: fakeRawg([], shelves));
      await openTab(tester, 'Descobrir');
      await tester.tap(find.byTooltip('Adicionar Celeste'));
      await tester.pumpAndSettle();
      expect(library.games.single.name, 'Celeste');
      expect(find.byTooltip('Adicionar Celeste'), findsNothing);
      expect(find.text('Na biblioteca'), findsOneWidget);

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      expect(library.games, isEmpty);

      // O que foi adicionado some da próxima vez que a aba abre.
      await tester.tap(find.byTooltip('Adicionar Celeste'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Escolher');
      await openTab(tester, 'Descobrir');
      expect(find.byTooltip('Adicionar Balatro'), findsOneWidget);
      expect(find.text('Celeste'), findsNothing);
    });

    testWidgets('a busca pelo nome abre a tela de adicionar', (tester) async {
      await pumpApp(tester, catalog: fakeRawg([], shelves));
      await openTab(tester, 'Descobrir');
      await openTab(tester, 'Buscar um jogo pelo nome');
      expect(find.text('Nome do jogo'), findsOneWidget);
    });

    testWidgets('erro em uma fileira não derruba a outra', (tester) async {
      var falhar = true;
      await pumpApp(
        tester,
        catalog: fakeRawg([], (params) async {
          if (params['dates'] == emAlta && falhar) {
            throw http.ClientException('sem rede');
          }
          return shelves(params);
        }),
      );
      await openTab(tester, 'Descobrir');
      expect(find.textContaining('Verifique sua conexão'), findsOneWidget);
      expect(find.text('Outer Wilds'), findsOneWidget);

      falhar = false;
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Celeste'), findsOneWidget);
    });

    testWidgets('sem chave, oferece adicionar à mão', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Descobrir');
      expect(find.text('Em alta'), findsNothing);
      await openTab(tester, 'Adicionar à mão');
      expect(find.text('Salvar jogo'), findsOneWidget);
    });

    testWidgets('aguenta fonte grande do sistema', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, catalog: fakeRawg([], shelves));
      await openTab(tester, 'Descobrir');
      await scrollTo(tester, find.text('Do gênero action'));
      expect(tester.takeException(), isNull);
    });
  });

  group('grade do "Ver tudo"', () {
    /// Três páginas de 30 jogos; com filtro de gênero, uma página de 1 jogo.
    Future<http.Response> pages(Map<String, String> params) async {
      if (params.containsKey('genres')) {
        return jsonResponse({
          'results': [rawgGame(999, 'Jogo filtrado')],
        });
      }
      final page = int.parse(params['page']!);
      return jsonResponse({
        'next': page < 3 ? 'https://api.rawg.io/api/games?page=x' : null,
        'results': [
          for (var i = 1; i <= 30; i++) rawgGame(page * 100 + i, 'J$page-$i'),
        ],
      });
    }

    Future<void> openGrid(WidgetTester tester) async {
      await tester.tap(find.text('Descobrir'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Ver tudo').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Iterable<String?> pagesAsked(List<Uri> calls) => calls
        .where((c) => c.queryParameters['dates'] == '2025-12-23,2026-12-23')
        .map((c) => c.queryParameters['page']);

    testWidgets('continua da fileira e carrega mais ao rolar', (tester) async {
      final calls = <Uri>[];
      await pumpApp(tester, catalog: fakeRawg(calls, pages));
      await openGrid(tester);
      expect(find.text('J1-1'), findsOneWidget);
      expect(pagesAsked(calls), ['1']);

      final grid = find.byType(CustomScrollView).hitTestable();
      for (var i = 0; i < 20; i++) {
        await tester.drag(grid, const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(find.text('J3-30'), findsOneWidget);
      expect(pagesAsked(calls), ['1', '2', '3']);
    });

    testWidgets('filtra e volta ao limpar, sem repetir a requisição', (
      tester,
    ) async {
      final calls = <Uri>[];
      await pumpApp(tester, catalog: fakeRawg(calls, pages));
      await openGrid(tester);

      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await tester.tap(find.byTooltip('Filtros'));
      await settle();
      await tester.tap(find.text('Gênero'));
      await settle();
      await tester.ensureVisible(find.text('RPG'));
      await tester.tap(find.text('RPG'));
      await tester.tap(find.text('Ver jogos'));
      await settle();
      expect(find.text('Jogo filtrado'), findsOneWidget);
      expect(find.text('J1-1'), findsNothing);
      expect(find.text('RPG · Últimos 12 meses'), findsOneWidget);

      final before = calls.length;
      await tester.tap(find.text('Limpar filtros'));
      await settle();
      expect(find.text('J1-1'), findsOneWidget);
      expect(calls, hasLength(before));
    });

    test('erro ao carregar mais espera o "Tentar de novo"', () async {
      final calls = <Uri>[];
      var falhar = false;
      final feed = CatalogFeed(
        fakeRawg(calls, (params) async {
          if (falhar) throw http.ClientException('sem rede');
          return pages(params);
        }),
        LibraryController(MemoryGameStore()),
        const CatalogFilters(),
      );
      await feed.loadMore();
      falhar = true;
      await feed.loadMore();
      await feed.loadMore();
      expect(feed.error, isNotNull);
      expect(feed.games, hasLength(30));
      expect(calls, hasLength(2));

      falhar = false;
      await feed.retry();
      expect(feed.games, hasLength(60));
      expect(calls.last.queryParameters['page'], '2');
    });

    test('esconde DLC e só abre a ficha de quem tem cara de uma', () async {
      final sheets = {
        1: {'description_raw': 'This DLC follows the ending of the game.'},
        2: {'description_raw': 'Uma aventura nova.', 'parents_count': 1},
        3: {'description_raw': 'A história continua.', 'parents_count': 0},
        4: null,
      };
      final opened = <int>[];
      final client = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          if (request.url.path == '/api/games') {
            return jsonResponse({
              'results': [
                rawgGame(1, 'The Alters: Last Variable'),
                rawgGame(2, 'Skyrim - Dawnguard'),
                rawgGame(3, 'Life is Strange: Reunion'),
                rawgGame(4, 'Sem resposta: Ficha fora do ar'),
                rawgGame(5, 'Zelda: Link (2019)'),
                rawgGame(6, 'Hades II'),
                {...rawgGame(7, 'God of War: Ragnarök'), 'playtime': 20},
              ],
            });
          }
          final id = int.parse(request.url.pathSegments.last);
          opened.add(id);
          final sheet = sheets[id];
          return sheet == null
              ? jsonResponse({}, status: 500)
              : jsonResponse(sheet);
        }),
      );
      final feed = CatalogFeed(
        client,
        LibraryController(MemoryGameStore()),
        const CatalogFilters(),
      );
      await feed.loadMore();
      expect(feed.games.map((g) => g.id), [3, 4, 5, 6, 7]);
      expect(opened, unorderedEquals([1, 2, 3, 4]));
      expect(feed.error, isNull);
    });

    test('para de pedir quando só vêm jogos sem capa', () async {
      final calls = <Uri>[];
      final feed = CatalogFeed(
        fakeRawg(
          calls,
          (_) async => jsonResponse({
            'next': 'https://api.rawg.io/api/games?page=x',
            'results': [rawgGame(1, 'Sem capa')..remove('background_image')],
          }),
        ),
        LibraryController(MemoryGameStore()),
        const CatalogFilters(),
      );
      await feed.loadMore();
      expect(feed.hasMore, isFalse);
      expect(calls, hasLength(3));
    });

    testWidgets('grade e filtros aguentam fonte grande', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, catalog: fakeRawg([], pages));
      await tester.tap(find.text('Descobrir'));
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Ver tudo').first,
        200,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await tester.ensureVisible(find.text('Ver tudo').first);
      await tester.pump();
      await tester.tap(find.text('Ver tudo').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('J1-1'), findsOneWidget);
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ver jogos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('folha de detalhes', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.text('Descobrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hollow Knight').first);
      await tester.pumpAndSettle();
    }

    testWidgets('adiciona o jogo à biblioteca', (tester) async {
      final library = await pumpApp(
        tester,
        catalog: fakeRawg(
          [],
          (_) async => jsonResponse({
            'results': [rawgGame(7, 'Hollow Knight')],
          }),
        ),
      );
      await openSheet(tester);

      await tester.tap(find.text('Adicionar à biblioteca'));
      await tester.pumpAndSettle();

      final game = library.games.single;
      expect(game.rawgId, 7);
      expect(game.status, GameStatus.novo);
      expect(game.description, 'Uma descrição.');

      // O botão muda e não deixa adicionar de novo.
      await tester.tap(find.text('Já está na biblioteca'));
      await tester.pumpAndSettle();
      expect(library.games, hasLength(1));
    });
  });
}

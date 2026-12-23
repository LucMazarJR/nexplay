import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/data/library_view_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/library_filter.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/library_filter_sheet.dart';
import 'package:nexplay/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  group('LibraryFilter', () {
    final hades = testGame(
      'Hades',
      genre: 'Ação',
      platform: 'PC',
      tags: ['Indie', 'Difícil'],
    );
    final celeste = testGame(
      'Celeste',
      genre: 'Plataforma',
      platform: 'Switch',
      tags: ['Indie'],
    );
    final semCadastro = testGame('Balatro').copyWith(platforms: ['PC', 'Xbox']);
    final games = [hades, celeste, semCadastro];

    List<String> namesFor(LibraryFilter filter) => [
      for (final game in games.where(filter.matches)) game.name,
    ];

    test('vazio mostra tudo', () {
      expect(const LibraryFilter().isEmpty, isTrue);
      expect(namesFor(const LibraryFilter()), hasLength(3));
    });

    test('soma no mesmo grupo e restringe entre grupos', () {
      const platforms = LibraryFilter(platforms: {'PC', 'Switch'});
      expect(namesFor(platforms), ['Hades', 'Celeste', 'Balatro']);
      expect(namesFor(platforms.toggleTag('Indie')), ['Hades', 'Celeste']);
      expect(namesFor(platforms.toggleTag('Indie').toggleGenre('Ação')), [
        'Hades',
      ]);
    });

    test('a plataforma escolhida vale mais que a lista', () {
      final onSwitch = celeste.copyWith(platforms: ['PC', 'Switch']);
      const pc = LibraryFilter(platforms: {'PC'});
      expect(pc.matches(onSwitch), isFalse);
      expect(pc.matches(semCadastro), isTrue);
    });

    test('acha jogos sem gênero, junto com outro gênero se quiser', () {
      const semGenero = LibraryFilter(genres: {null});
      expect(namesFor(semGenero), ['Balatro']);
      expect(namesFor(semGenero.toggleGenre('Ação')), ['Hades', 'Balatro']);
    });

    test('por onde está, se já tem, origem dos dados e sem fim', () {
      final minecraft = testGame(
        'Minecraft',
        stores: ['Pirata'],
        status: GameStatus.finalizado,
        endless: true,
      );
      final portal = testGame(
        'Portal',
        stores: ['Steam', 'PlayStation'],
        rawgId: 4200,
      );
      final uncharted = testGame('Uncharted', stores: ['PlayStation']);
      List<String> names(LibraryFilter filter) => [
        for (final game in [minecraft, portal, uncharted])
          if (filter.matches(game)) game.name,
      ];

      const none = LibraryFilter();
      expect(names(none.withOwned(true)), ['Portal']);
      expect(names(none.withOwned(false)), ['Minecraft', 'Uncharted']);
      expect(names(none.withFromRawg(true)), ['Portal']);
      expect(names(none.withFromRawg(false)), ['Minecraft', 'Uncharted']);
      expect(names(none.withEndless(true)), ['Minecraft']);
      expect(names(none.toggleStore('PlayStation')), ['Portal', 'Uncharted']);
      expect(names(none.toggleStore('PlayStation').withOwned(false)), [
        'Uncharted',
      ]);
      expect(none.withOwned(true).withOwned(null).isEmpty, isTrue);

      final options = LibraryFilterOptions.from([minecraft, portal, uncharted]);
      expect(options.stores, {'PlayStation': 2, 'Pirata': 1, 'Steam': 1});
      expect(options.endless, 1);
    });

    test('opções vêm da biblioteca, das mais usadas para as menos', () {
      final options = LibraryFilterOptions.from(games);
      expect(options.platforms, {'PC': 2, 'Switch': 1, 'Xbox': 1});
      expect(options.platforms.keys.first, 'PC');
      expect(options.genres, {'Ação': 1, 'Plataforma': 1, null: 1});
      expect(options.genres.keys.last, isNull);
      expect(options.tags.keys, ['Indie', 'Difícil']);
    });

    test('tira o que não existe mais na biblioteca', () {
      const saved = LibraryFilter(
        platforms: {'PC', 'Mobile'},
        genres: {null, 'Luta'},
        tags: {'Curto'},
      );
      final kept = saved.keepOnly(LibraryFilterOptions.from(games));
      expect(kept.platforms, {'PC'});
      expect(kept.genres, {null});
      expect(kept.tags, isEmpty);
    });

    test('vai e volta do JSON e ignora o que for inválido', () {
      const filter = LibraryFilter(
        platforms: {'PC'},
        genres: {null, 'RPG'},
        tags: {'Indie'},
        stores: {'Steam'},
        owned: false,
        fromRawg: true,
        endless: true,
      );
      final json = jsonDecode(jsonEncode(filter)) as Map<String, dynamic>;
      final restored = LibraryFilter.fromJson(json);
      expect(restored.platforms, filter.platforms);
      expect(restored.genres, filter.genres);
      expect(restored.tags, filter.tags);
      expect(restored.stores, filter.stores);
      expect(restored.owned, isFalse);
      expect(restored.fromRawg, isTrue);
      expect(restored.endless, isTrue);

      final broken = LibraryFilter.fromJson({
        'platforms': 'PC',
        'genres': [3],
        'tags': [null, 'Indie'],
        'owned': 'sim',
      });
      expect(broken.platforms, isEmpty);
      expect(broken.genres, isEmpty);
      expect(broken.tags, {'Indie'});
      expect(broken.owned, isNull);
    });
  });

  group('tela', () {
    final games = [
      testGame(
        'Hades',
        genre: 'Ação',
        platform: 'PC',
        tags: ['Indie', 'Difícil'],
        status: GameStatus.jogando,
      ),
      testGame('Celeste', genre: 'Plataforma', platform: 'Switch'),
      testGame('Elden Ring', genre: 'RPG', platform: 'PC'),
      testGame('Balatro'),
    ];

    Future<void> openFilters(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await openFilterGroups(tester);
    }

    /// Opção da folha, pelo texto lido em voz alta ("PC, 2 jogos").
    Finder option(String label) => find.descendant(
      of: find.byType(LibraryFilterSheet),
      matching: find.bySemanticsLabel(label),
    );

    Future<void> tapOption(WidgetTester tester, String label) async {
      await tester.ensureVisible(option(label));
      await tester.tap(option(label));
      await tester.pumpAndSettle();
    }

    testWidgets('filtra pela folha e mostra quantos jogos vão aparecer', (
      tester,
    ) async {
      await pumpApp(tester, games: games);
      await openFilters(tester);
      expect(find.text('Ver 4 jogos'), findsOneWidget);

      await tapOption(tester, 'PC, 2 jogos');
      expect(find.text('Ver 2 jogos'), findsOneWidget);
      await tapOption(tester, 'RPG, 1 jogo');
      await tester.tap(find.text('Ver 1 jogo'));
      await tester.pumpAndSettle();

      expect(find.text('Elden Ring'), findsOneWidget);
      expect(find.text('Hades'), findsNothing);
      // As abas acompanham a lista; o total da coleção não muda.
      expect(find.bySemanticsLabel('Todos, 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Jogando, 0'), findsOneWidget);
      expect(find.text('4 jogos na sua coleção'), findsOneWidget);
      expect(find.byTooltip('Filtrar, 2 filtros ligados'), findsOneWidget);

      // Tira um filtro sem abrir a folha.
      await tester.tap(find.bySemanticsLabel('Remover filtro RPG'));
      await tester.pumpAndSettle();
      expect(find.text('Hades'), findsOneWidget);
      expect(find.text('Elden Ring'), findsOneWidget);
      expect(find.text('Celeste'), findsNothing);
      expect(find.byTooltip('Filtrar, 1 filtro ligado'), findsOneWidget);
    });

    testWidgets('mostra os jogos sem gênero e limpa pela folha', (
      tester,
    ) async {
      await pumpApp(tester, games: games);
      await openFilters(tester);
      await tapOption(tester, 'Sem gênero, 1 jogo');
      expect(find.text('Ver 1 jogo'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Limpar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver 4 jogos'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Filtrar'), findsOneWidget);
      expect(find.text('Hades'), findsOneWidget);
    });

    testWidgets('a contagem da folha respeita a busca e a aba', (tester) async {
      await pumpApp(tester, games: games);
      await tester.tap(find.bySemanticsLabel('Jogando, 1'));
      await tester.pumpAndSettle();
      await openFilters(tester);
      expect(find.text('Ver 1 jogo'), findsOneWidget);
      await tapOption(tester, 'Switch, 1 jogo');
      expect(find.text('Nenhum jogo'), findsOneWidget);
    });

    testWidgets('as abas contam o que a busca achou', (tester) async {
      await pumpApp(tester, games: games);
      await tester.enterText(find.byType(TextField).first, 'el');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Todos, 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Jogando, 0'), findsOneWidget);
      expect(find.text('4 jogos na sua coleção'), findsOneWidget);
    });

    testWidgets('busca sem resultado na aba mostra todos', (tester) async {
      await pumpApp(
        tester,
        games: [
          testGame('Hades', status: GameStatus.jogando),
          testGame('Celeste'),
        ],
      );
      await tester.tap(find.bySemanticsLabel('Jogando, 1'));
      await tester.pumpAndSettle();
      expect(find.text('Celeste'), findsNothing);

      await tester.enterText(find.byType(TextField), 'cele');
      await tester.pumpAndSettle();
      expect(find.text('Celeste'), findsOneWidget);

      // Limpar a busca volta para a aba em que a pessoa estava.
      await tester.tap(find.byTooltip('Limpar busca'));
      await tester.pumpAndSettle();
      expect(find.text('Celeste'), findsNothing);
      expect(find.text('Hades'), findsOneWidget);
    });

    testWidgets('a busca acompanha a edição do jogo', (tester) async {
      final library = await pumpApp(tester, games: games);
      await tester.enterText(find.byType(TextField).first, 'estrategia');
      await tester.pumpAndSettle();
      expect(find.text('Balatro'), findsNothing);

      final balatro = library.byId('balatro')!;
      await library.update(balatro.copyWith(genre: 'Estratégia'));
      await tester.pumpAndSettle();
      expect(find.text('Balatro'), findsOneWidget);
    });

    testWidgets('lista vazia oferece limpar busca e filtros', (tester) async {
      await pumpApp(tester, games: games);
      await openFilters(tester);
      await tapOption(tester, 'PC, 2 jogos');
      await tester.tap(find.text('Ver 2 jogos'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'celeste');
      await tester.pumpAndSettle();
      expect(
        find.text('Nenhum jogo combina com a busca e os filtros.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Limpar busca e filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Celeste'), findsOneWidget);
      expect(find.text('Hades'), findsOneWidget);
      expect(find.byTooltip('Filtrar'), findsOneWidget);
    });

    testWidgets('aba vazia não oferece limpar', (tester) async {
      await pumpApp(tester, games: games);
      await tester.ensureVisible(find.bySemanticsLabel('Finalizado, 0'));
      await tester.tap(find.bySemanticsLabel('Finalizado, 0'));
      await tester.pumpAndSettle();
      expect(find.text('Nenhum jogo em Finalizado ainda.'), findsOneWidget);
      expect(find.textContaining('Limpar'), findsNothing);
    });

    testWidgets('filtro some quando a opção deixa de existir', (tester) async {
      final library = await pumpApp(tester, games: games);
      await openFilters(tester);
      await tapOption(tester, 'Switch, 1 jogo');
      await tester.tap(find.text('Ver 1 jogo'));
      await tester.pumpAndSettle();

      await library.remove('celeste');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Filtrar'), findsOneWidget);
      expect(find.text('Hades'), findsOneWidget);
    });

    testWidgets('mostra primeiro só as tags mais usadas', (tester) async {
      await pumpApp(
        tester,
        games: [
          testGame('Hades', tags: [for (var i = 10; i < 30; i++) 'Tag $i']),
          testGame('Celeste', tags: ['Tag 29']),
        ],
      );
      await openFilters(tester);
      expect(option('Tag 29, 2 jogos'), findsOneWidget);
      expect(option('Tag 28, 1 jogo'), findsNothing);

      await tester.ensureVisible(find.text('Ver mais 8'));
      await tester.tap(find.text('Ver mais 8'));
      await tester.pumpAndSettle();
      expect(option('Tag 28, 1 jogo'), findsOneWidget);
    });

    testWidgets('aguenta fonte grande em tela estreita', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(
        tester,
        games: [
          ...games,
          testGame('Outer Wilds', tags: ['Uma tag bem comprida ' * 3]),
        ],
      );
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      await tester.pumpAndSettle();

      await openFilters(tester);
      await tapOption(tester, 'PC, 2 jogos');
      await tapOption(tester, 'Sem gênero, 2 jogos');
      await tapOption(tester, '${'Uma tag bem comprida ' * 3}, 1 jogo');
      expect(
        find.widgetWithText(TextButton, 'Limpar').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.text('Nenhum jogo'));
      await tester.pumpAndSettle();
      expect(find.text('Limpar filtros'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leitor de tela consegue abrir um jogo', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, games: [testGame('Hades')]);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Hades, Novo')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('opções e filtros ligados têm área de toque suficiente', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, games: games);
      await openFilters(tester);
      await tapOption(tester, 'PC, 2 jogos');
      expect(tester.getSize(option('PC, 2 jogos')).height, 44);
      expect(
        tester.getSemantics(option('PC, 2 jogos')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      await tester.tap(find.text('Ver 2 jogos'));
      await tester.pumpAndSettle();
      final chip = find.bySemanticsLabel('Remover filtro PC');
      expect(tester.getSize(chip).height, 44);
      expect(tester.getSemantics(chip), isSemantics(hasTapAction: true));
      semantics.dispose();
    });
  });

  group('lembra as escolhas', () {
    const key = 'library.view.v1';
    final games = [
      testGame('Hades', genre: 'Ação', platform: 'PC'),
      testGame('Celeste', genre: 'Plataforma', platform: 'Switch'),
      testGame('Balatro', platform: 'PC'),
    ];

    /// Abre o app do zero, como se ele tivesse sido fechado antes.
    Future<void> openApp(WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      final library = LibraryController(MemoryGameStore(games));
      await library.load();
      await tester.pumpWidget(
        MyApp(
          key: UniqueKey(),
          library: library,
          catalog: RawgClient(apiKey: ''),
          libraryView: LibraryViewStore(prefs),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<Object?> savedView() async {
      final prefs = await SharedPreferences.getInstance();
      return jsonDecode(prefs.getString(key)!);
    }

    testWidgets('ordenação e filtros voltam, a busca não', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await openApp(tester);
      await tester.tap(find.byTooltip('Ordenar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nome (A a Z)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtrar'));
      await tester.pumpAndSettle();
      await openFilterGroups(tester);
      await tester.tap(find.bySemanticsLabel('PC, 2 jogos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver 2 jogos'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'hades');
      await tester.pumpAndSettle();

      await openApp(tester);
      expect(find.bySemanticsLabel('Remover filtro PC'), findsOneWidget);
      expect(find.text('Celeste'), findsNothing);
      // Em ordem de nome, Balatro vem antes de Hades.
      expect(
        tester.getTopLeft(find.text('Balatro')).dx,
        lessThan(tester.getTopLeft(find.text('Hades')).dx),
      );
    });

    testWidgets('opção salva que não existe mais é esquecida', (tester) async {
      SharedPreferences.setMockInitialValues({
        key: jsonEncode({
          'sort': 'nome',
          'platforms': ['Mobile'],
          'genres': ['Ação', 'Luta'],
          'tags': ['Curto'],
        }),
      });
      await openApp(tester);
      expect(find.text('Hades'), findsOneWidget);
      expect(find.byTooltip('Filtrar, 1 filtro ligado'), findsOneWidget);
      expect(await savedView(), {
        'sort': 'nome',
        'platforms': <Object>[],
        'genres': ['Ação'],
        'tags': <Object>[],
        'stores': <Object>[],
        'owned': null,
        'fromRawg': null,
        'endless': false,
      });
    });

    for (final broken in ['{', '[]', '"x"', '{"sort":7,"genres":{"a":1}}']) {
      testWidgets('dado salvo inválido vira o padrão: $broken', (tester) async {
        SharedPreferences.setMockInitialValues({key: broken});
        await openApp(tester);
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('Filtrar'), findsOneWidget);
        expect(find.bySemanticsLabel('Todos, 3'), findsOneWidget);
      });
    }
  });
}

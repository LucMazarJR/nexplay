import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';

import 'helpers.dart';

void main() {
  testWidgets('biblioteca vazia mostra o convite para adicionar', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Biblioteca'), findsWidgets);
    expect(find.text('0 jogos na sua coleção'), findsOneWidget);
    expect(find.text('Sua biblioteca está vazia'), findsOneWidget);
  });

  testWidgets('adiciona um jogo pelo formulário manual', (tester) async {
    final library = await pumpApp(tester);

    // Sem chave do RAWG, o botão abre direto o formulário manual.
    await tester.tap(find.byTooltip('Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar jogo'), findsOneWidget);

    // Salvar sem nome mostra o erro.
    await tester.tap(find.text('Salvar jogo'));
    await tester.pumpAndSettle();
    expect(find.text('Digite o nome do jogo.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Celeste');
    await tester.tap(find.text('Jogando'));
    await tester.scrollUntilVisible(
      find.text('Difícil'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Difícil'));
    await tester.tap(find.text('Salvar jogo'));
    await tester.pumpAndSettle();

    expect(library.games, hasLength(1));
    final game = library.games.single;
    expect(game.name, 'Celeste');
    expect(game.status, GameStatus.jogando);
    expect(game.tags, ['Difícil']);
    expect(find.text('1 jogo na sua coleção'), findsOneWidget);
    expect(find.text('Celeste'), findsOneWidget);
  });

  testWidgets('não deixa adicionar o mesmo jogo duas vezes', (tester) async {
    final library = await pumpApp(tester, games: [testGame('Hades')]);

    await tester.tap(find.byTooltip('Adicionar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'hades');
    await tester.tap(find.text('Salvar jogo'));
    await tester.pumpAndSettle();

    expect(find.text('Esse jogo já está na sua biblioteca.'), findsOneWidget);
    expect(library.games, hasLength(1));
  });

  testWidgets('filtra por status e busca pelo nome', (tester) async {
    await pumpApp(
      tester,
      games: [
        testGame('Hollow Knight', status: GameStatus.jogando),
        testGame('Celeste', status: GameStatus.finalizado, rating: 4),
        testGame('Outer Wilds'),
      ],
    );

    expect(find.text('3 jogos na sua coleção'), findsOneWidget);

    await tester.ensureVisible(find.text('Finalizado').first);
    await tester.tap(find.text('Finalizado').first);
    await tester.pumpAndSettle();
    expect(find.text('Celeste'), findsOneWidget);
    expect(find.text('Hollow Knight'), findsNothing);
    expect(find.text('4,0'), findsOneWidget);

    await tester.ensureVisible(find.text('Todos'));
    await tester.tap(find.text('Todos'));
    await tester.enterText(find.byType(TextField).first, 'outer');
    await tester.pumpAndSettle();
    expect(find.text('Outer Wilds'), findsOneWidget);
    expect(find.text('Celeste'), findsNothing);
  });

  testWidgets('detalhe: finalizar libera a nota', (tester) async {
    final library = await pumpApp(
      tester,
      games: [testGame('Hollow Knight', status: GameStatus.jogando)],
    );

    await tester.tap(find.text('Hollow Knight'));
    await tester.pumpAndSettle();
    expect(
      find.text('A nota aparece quando você marcar como Finalizado.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Finalizado'));
    await tester.pumpAndSettle();
    expect(find.text('Toque ou arraste'), findsOneWidget);

    await tester.tap(find.byTooltip('Nota 4 de 5'));
    await tester.pumpAndSettle();
    expect(find.text('4,0 de 5'), findsOneWidget);

    final game = library.byId('hollow-knight')!;
    expect(game.status, GameStatus.finalizado);
    expect(game.rating, 4);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('detalhe: nota quebrada na tela de $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final library = await pumpApp(
        tester,
        games: [testGame('Celeste', status: GameStatus.finalizado)],
      );
      double? rating() => library.byId('celeste')!.rating;

      await tester.tap(find.text('Celeste'));
      await tester.pumpAndSettle();
      expect(find.text('Toque ou arraste'), findsOneWidget);

      // Arrasta da primeira estrela até o meio da quarta.
      final drag = await tester.startGesture(
        tester.getCenter(find.byTooltip('Nota 1 de 5')),
      );
      await drag.moveBy(const Offset(30, 0));
      await drag.moveTo(tester.getCenter(find.byTooltip('Nota 4 de 5')));
      await tester.pump();
      expect(find.text('3,5 de 5'), findsOneWidget);
      expect(rating(), isNull);
      await drag.up();
      await tester.pumpAndSettle();
      expect(rating(), 3.5);

      // Passar das pontas fica no mínimo e no máximo.
      final stars = find.byTooltip('Nota 3 de 5');
      await tester.drag(stars, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(rating(), 1);
      await tester.tap(find.byTooltip('Nota 5 de 5'));
      await tester.pumpAndSettle();
      expect(rating(), 5);

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('5,0'), findsOneWidget);
    });
  }

  testWidgets('voltar do Android fecha o menu lateral', (tester) async {
    // O que o app diz ao Android: se é ele quem trata o voltar.
    final handles = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handles.add(call.arguments);
        }
        return null;
      },
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpApp(tester, games: [testGame('Hades')]);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Franquias'), findsOneWidget);
    expect(handles.last, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Franquias'), findsNothing);
    expect(handles.last, isFalse, reason: 'com o menu fechado, sai do app');

    // Abrir uma página pelo menu e voltar cai na biblioteca, sem o menu.
    await openMenu(tester, 'Franquias');
    expect(handles.last, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Hades'), findsOneWidget);
    expect(find.byTooltip('Menu'), findsOneWidget);
    expect(handles.last, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('detalhe: arrastar para o lado passa para o próximo jogo', (
    tester,
  ) async {
    final library = await pumpApp(
      tester,
      games: [
        for (final (i, name) in ['Hades', 'Tunic', 'Celeste', 'Limbo'].indexed)
          testGame(
            name,
            status: name == 'Tunic' ? GameStatus.novo : GameStatus.finalizado,
            addedAt: DateTime(2026, 9, 12 - i),
          ),
      ],
    );
    // Só os da aba aberta entram na sequência.
    await tester.ensureVisible(find.text('Finalizado').first);
    await tester.tap(find.text('Finalizado').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hades'));
    await tester.pumpAndSettle();

    final title = find.descendant(
      of: find.byType(GameDetailPage),
      matching: find.text('Celeste'),
    );
    expect(title, findsNothing);

    // Nas estrelas, arrastar dá a nota e não troca de jogo.
    await tester.drag(find.byTooltip('Nota 1 de 5'), const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(library.byId('hades')!.rating, greaterThan(1));
    expect(title, findsNothing);

    // Uma anotação que acabou de ser escrita não se perde na troca.
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Muito bom');
    await tester.pump();
    await tester.fling(find.text('Status'), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(library.byId('hades')!.notes, 'Muito bom');

    // Sair da aba não tira o jogo da sequência já aberta.
    await tester.tap(find.text('Larguei'));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);

    await tester.fling(find.text('Status'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('Muito bom'), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.byType(GameDetailPage), findsNothing);
  });

  testWidgets('detalhe: remove o jogo da biblioteca', (tester) async {
    final library = await pumpApp(tester, games: [testGame('Balatro')]);

    await tester.tap(find.text('Balatro'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover da biblioteca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();

    expect(library.games, isEmpty);
    expect(find.text('Sua biblioteca está vazia'), findsOneWidget);
  });

  testWidgets('escolher: "Quero jogar" tira o jogo da fila', (tester) async {
    final library = await pumpApp(
      tester,
      games: [
        testGame('Outer Wilds', genre: 'Aventura'),
        testGame('Elden Ring', genre: 'RPG'),
        testGame(
          'Hades',
          genre: 'RPG',
          status: GameStatus.finalizado,
          rating: 5,
        ),
      ],
    );

    await tester.tap(find.text('Escolher'));
    await tester.pumpAndSettle();

    // O que combina com o que a pessoa já gostou aparece primeiro.
    expect(find.text('Elden Ring'), findsWidgets);
    expect(find.text('Parecido com Hades'), findsOneWidget);

    await tester.tap(find.byTooltip('Quero jogar'));
    await tester.pumpAndSettle();
    expect(library.byId('elden-ring')!.upNextAt, isNotNull);
    expect(library.signals.single.liked, isTrue);

    expect(find.text('Outer Wilds'), findsWidgets);

    await tester.tap(find.byTooltip('Pular'));
    await tester.pumpAndSettle();
    expect(library.signals.last.liked, isFalse);
    expect(library.byId('outer-wilds')!.status, GameStatus.novo);
  });

  group('com o RAWG', () {
    const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

    Map<String, dynamic> rawgGame(int id, String name, String genre) => {
      'id': id,
      'name': name,
      'released': '2017-02-24',
      'background_image': 'https://exemplo.com/$id.jpg',
      'genres': [
        {'slug': genre},
      ],
      'parent_platforms': [
        {
          'platform': {'slug': 'pc'},
        },
        {
          'platform': {'slug': 'nintendo'},
        },
      ],
      'platforms': [
        {
          'platform': {'slug': 'nintendo-switch'},
        },
      ],
      'tags': [
        {'slug': 'difficult'},
      ],
    };

    RawgClient fakeRawg(List<Uri> calls) {
      return RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          calls.add(request.url);
          if (request.url.path == '/api/games/1') {
            return http.Response(
              jsonEncode({
                'description_raw': 'Um reino de insetos em ruínas.',
                'developers': [
                  {'name': 'Team Cherry'},
                ],
              }),
              200,
              headers: jsonHeaders,
            );
          }
          return http.Response(
            jsonEncode({
              'results': [
                rawgGame(1, 'Hollow Knight', 'platformer'),
                rawgGame(2, 'Hollow Knight: Silksong', 'action'),
              ],
            }),
            200,
            headers: jsonHeaders,
          );
        }),
      );
    }

    testWidgets('adiciona um jogo pela busca online', (tester) async {
      final calls = <Uri>[];
      final library = await pumpApp(tester, catalog: fakeRawg(calls));

      await tester.tap(find.byTooltip('Adicionar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'hollow');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      final searches = calls.where((c) => c.path == '/api/games');
      expect(searches.single.queryParameters['search'], 'hollow');
      expect(find.text('2 resultados'), findsOneWidget);

      // Esconde o teclado para o painel do jogo selecionado aparecer.
      tester.testTextInput.hide();
      await tester.tap(find.text('Hollow Knight').first);
      await tester.pumpAndSettle();
      expect(find.text('Vamos preencher automaticamente'), findsOneWidget);

      await tester.tap(find.text('Switch').last);
      await tester.ensureVisible(find.text('Jogando').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jogando').last);
      await tester.tap(find.text('Adicionar à biblioteca'));
      await tester.pumpAndSettle();

      final game = library.games.single;
      expect(game.name, 'Hollow Knight');
      expect(game.rawgId, 1);
      expect(game.status, GameStatus.jogando);
      expect(game.platform, 'Switch');
      expect(game.genre, 'Plataforma');
      expect(game.developer, 'Team Cherry');
      expect(game.description, 'Um reino de insetos em ruínas.');
      expect(find.text('1 jogo na sua coleção'), findsOneWidget);
    });

    testWidgets('escolher: "Quero" adiciona um jogo novo', (tester) async {
      final library = await pumpApp(tester, catalog: fakeRawg([]));

      await tester.tap(find.text('Escolher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jogos novos'));
      await tester.pumpAndSettle();
      expect(find.text('Hollow Knight'), findsOneWidget);

      await tester.tap(find.byTooltip('Quero'));
      await tester.pumpAndSettle();
      expect(find.text('Boa escolha!'), findsOneWidget);
      await tester.tap(find.text('Ver mais jogos'));
      await tester.pumpAndSettle();

      expect(library.games.single.name, 'Hollow Knight');
      expect(library.games.single.status, GameStatus.novo);
      // O próximo card já é o seguinte da lista.
      expect(find.text('Hollow Knight: Silksong'), findsOneWidget);
    });
  });
}

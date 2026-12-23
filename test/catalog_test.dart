import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';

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
    httpClient: MockClient((request) async {
      if (request.url.path != '/api/games') {
        return jsonResponse({'description_raw': 'Uma descrição.'});
      }
      calls.add(request.url);
      return onList(request.url.queryParameters);
    }),
  );
}

void main() {
  group('capa do RAWG', () {
    String? cover(Object? url) => RawgClient.parseGame({
      'id': 1,
      'name': 'Hollow Knight',
      'background_image': url,
    }).imageUrl;

    test('pede a versão reduzida, uma vez só', () {
      const small = 'https://media.rawg.io/media/resize/640/-/games/a/b.jpg';
      expect(cover('https://media.rawg.io/media/games/a/b.jpg'), small);
      expect(cover(small), small);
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

  group('folha de detalhes', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'hollow');
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hollow Knight'));
      await tester.tap(find.text('Hollow Knight'));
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

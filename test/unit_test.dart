import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';

import 'helpers.dart';

void main() {
  group('Game', () {
    test('ida e volta pelo JSON', () {
      final game = Game(
        id: 'abc',
        name: 'Hollow Knight',
        status: GameStatus.finalizado,
        addedAt: DateTime(2026, 9, 12),
        genre: 'Plataforma',
        platform: 'Switch',
        platforms: const ['PC', 'Switch'],
        tags: const ['Difícil', 'Indie'],
        rating: 5,
        notes: 'Parei antes do Palácio Branco.',
        developer: 'Team Cherry',
        releaseYear: 2017,
        rawgId: 9767,
        playtimeHours: 30,
      );
      final copy = Game.fromJson(
        jsonDecode(jsonEncode(game.toJson())) as Map<String, dynamic>,
      );

      expect(copy.toJson(), game.toJson());
      expect(copy.meta, 'Plataforma · Switch');
      expect(copy.hasRating, isTrue);
    });

    test('nota: guarda uma casa e lê a inteira de antes', () {
      final game = testGame('Hades', rating: 3.2);
      expect(Game.fromJson(game.toJson()).rating, 3.2);
      expect(Game.fromJson({...game.toJson(), 'rating': 4}).rating, 4);
      expect(formatRating(3.2), '3,2');
      expect(formatRating(4), '4,0');
    });

    test('nota só conta quando finalizado', () {
      expect(
        testGame('Celeste', status: GameStatus.jogando, rating: 4).hasRating,
        isFalse,
      );
    });
  });

  group('capa gerada', () {
    test('iniciais', () {
      expect(monogramFor('Hollow Knight'), 'HK');
      expect(monogramFor('Celeste'), 'Ce');
      expect(monogramFor('A Short Hike'), 'SH');
      expect(monogramFor('Dave the Diver'), 'DD');
      expect(monogramFor('Hollow Knight: Silksong'), 'HK');
      expect(monogramFor(''), '?');
    });

    test('cor é sempre a mesma para o mesmo nome', () {
      expect(coverColorsFor('Hades'), coverColorsFor('Hades'));
    });
  });

  group('datas', () {
    final now = DateTime(2026, 12, 18);

    test('formato curto', () {
      expect(formatShortDate(DateTime(2026, 9, 12), now: now), '12 set.');
      expect(formatShortDate(DateTime(2025, 1, 3), now: now), '3 jan. 2025');
    });

    test('tempo na fila', () {
      expect(formatTimeAgo(DateTime(2026, 11, 27), now: now), 'há 3 semanas');
      expect(formatTimeAgo(DateTime(2026, 10, 1), now: now), 'há 2 meses');
      expect(formatTimeAgo(now, now: now), 'desde hoje');
    });
  });

  group('RawgClient', () {
    final sample = {
      'results': [
        {
          'id': 9767,
          'name': 'Hollow Knight',
          'released': '2017-02-24',
          'background_image': 'https://media.rawg.io/hk.jpg',
          'playtime': 22,
          'rating': 4.4,
          'genres': [
            {'slug': 'indie', 'name': 'Indie'},
            {'slug': 'platformer', 'name': 'Platformer'},
          ],
          'parent_platforms': [
            {
              'platform': {'slug': 'pc'},
            },
            {
              'platform': {'slug': 'nintendo'},
            },
            {
              'platform': {'slug': 'mac'},
            },
          ],
          'platforms': [
            {
              'platform': {'slug': 'pc'},
            },
            {
              'platform': {'slug': 'nintendo-switch'},
            },
          ],
          'tags': [
            {'slug': 'singleplayer'},
            {'slug': 'atmospheric'},
            {'slug': 'difficult'},
            {'slug': 'metroidvania'},
          ],
        },
      ],
    };

    test('busca e converte os dados', () async {
      late Uri requested;
      final client = RawgClient(
        apiKey: 'chave',
        httpClient: MockClient((request) async {
          requested = request.url;
          return http.Response(jsonEncode(sample), 200);
        }),
      );

      final results = await client.search('hollow');
      expect(requested.host, 'api.rawg.io');
      expect(requested.queryParameters['search'], 'hollow');
      expect(requested.queryParameters['key'], 'chave');

      final game = results.single;
      expect(game.name, 'Hollow Knight');
      expect(game.year, 2017);
      expect(game.genre, 'Plataforma');
      expect(game.platforms, ['PC', 'Switch']);
      expect(game.tags, ['Metroidvania', 'Difícil', 'Atmosférico', 'Indie']);
      expect(game.meta, '2017 · Plataforma');

      final asGame = game.toGame(status: GameStatus.novo);
      expect(asGame.rawgId, 9767);
      expect(asGame.coverUrl, 'https://media.rawg.io/hk.jpg');
      expect(asGame.platform, isNull);
    });

    test('chave recusada vira mensagem amigável', () async {
      final client = RawgClient(
        apiKey: 'errada',
        httpClient: MockClient((_) async => http.Response('{}', 401)),
      );
      expect(
        () => client.search('celeste'),
        throwsA(
          isA<RawgException>().having(
            (e) => e.message,
            'message',
            contains('recusada'),
          ),
        ),
      );
    });

    test('sem chave não faz requisição', () {
      expect(RawgClient(apiKey: '').isConfigured, isFalse);
      expect(
        () => RawgClient(apiKey: '').search('x'),
        throwsA(isA<RawgException>()),
      );
    });
  });
}

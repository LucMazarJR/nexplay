import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/search/query_parser.dart';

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

  group('busca em linguagem natural', () {
    test('entende a frase do exemplo', () {
      final criteria = parseQuery(
        'algo curto e tranquilo pra jogar no Switch antes de dormir',
      );
      expect(criteria.map((c) => c.toString()), [
        'Plataforma: Switch',
        'Duração: curta',
        'Clima: tranquilo',
      ]);
    });

    test('ignora acentos e maiúsculas', () {
      final criteria = parseQuery('RPG com HISTÓRIA boa no PS5');
      expect(
        criteria.map((c) => c.value),
        containsAll(['RPG', 'História forte', 'PlayStation']),
      );
    });

    test('não confunde palavras parecidas', () {
      expect(parseQuery('quero algo pra pcar'), isEmpty);
      expect(parseQuery('plataforma Switch').map((c) => c.kind), [
        CriterionKind.platform,
      ]);
    });

    test('procura na biblioteca', () {
      final games = [
        testGame(
          'Stardew Valley',
          platform: 'Switch',
          tags: ['Relaxante'],
          status: GameStatus.jogando,
        ),
        testGame('Unpacking', platform: 'Switch', tags: ['Curto']),
        testGame('Elden Ring', platform: 'PlayStation', playtimeHours: 60),
      ];
      final results = searchLibrary(games, parseQuery('algo curto no switch'));
      expect(results.map((r) => r.game.name), ['Unpacking', 'Stardew Valley']);
      expect(results.first.matched, hasLength(2));
    });

    test('status é obrigatório quando aparece na frase', () {
      final games = [
        testGame('Hades', platform: 'PC', status: GameStatus.finalizado),
        testGame('Balatro', platform: 'PC'),
      ];
      final results = searchLibrary(
        games,
        parseQuery('jogo de pc que nunca joguei'),
      );
      expect(results.map((r) => r.game.name), ['Balatro']);
    });

    test('vira filtros do RAWG', () {
      final filters = toRawgFilters(
        parseQuery('rpg tranquilo e curto no switch'),
      );
      expect(filters.genres, ['role-playing-games-rpg']);
      expect(filters.tags, containsAll(['relaxing', 'short']));
      expect(filters.platform, 'Switch');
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
      expect(game.tags, ['Indie', 'Atmosférico', 'Difícil', 'Metroidvania']);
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

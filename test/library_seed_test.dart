import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/data/library_seed.dart';
import 'package:nexplay/features/library/models/game.dart';

const _rawg = {
  'id': 9767,
  'name': 'Hollow Knight',
  'released': '2017-02-23',
  'background_image': 'https://exemplo/hk.jpg',
  'playtime': 11,
  'genres': [
    {'slug': 'indie'},
    {'slug': 'platformer'},
  ],
  'tags': [
    {'slug': 'metroidvania'},
  ],
  'parent_platforms': [
    {
      'platform': {'slug': 'pc'},
    },
  ],
  'platforms': <Object>[],
  'description': 'Um reino de insetos.',
  'developer': 'Team Cherry',
};

String _seed({Object? rawg}) => jsonEncode([
  {
    'id': 'seed-hollow-knight',
    'name': 'hollow knight',
    'status': 'jogando',
    'platforms': ['PlayStation'],
    'notes': 'Falta: o final verdadeiro',
    'rawg': rawg,
  },
  {
    'id': 'seed-omori',
    'name': 'Omori',
    'status': 'finalizado',
    'platforms': ['PC', 'PlayStation'],
    'notes': '',
    'rawg': null,
  },
]);

void main() {
  test('importa tudo quando a biblioteca está vazia', () async {
    final store = MemoryGameStore();
    await applySeed(store, _seed(rawg: _rawg), now: DateTime(2026, 12, 23));

    final [hollow, omori] = store.games;
    expect(hollow.name, 'Hollow Knight');
    expect(hollow.status, GameStatus.jogando);
    expect(hollow.notes, 'Falta: o final verdadeiro');
    expect(hollow.platform, 'PlayStation');
    expect(hollow.platforms, ['PlayStation', 'PC']);
    expect(hollow.genre, 'Plataforma');
    expect(hollow.tags, ['Indie', 'Metroidvania']);
    expect(hollow.developer, 'Team Cherry');
    expect(hollow.rawgId, 9767);

    expect(omori.name, 'Omori');
    expect(omori.platform, isNull, reason: 'tem em mais de uma plataforma');
    expect(hollow.addedAt.isAfter(omori.addedAt), isTrue);
  });

  test('depois, só completa o RAWG e mantém o que a pessoa mudou', () async {
    final store = MemoryGameStore();
    await applySeed(store, _seed());
    // A pessoa finaliza um jogo e remove o outro.
    store.games = [
      store.games.first.copyWith(status: GameStatus.finalizado, rating: 5),
    ];

    await applySeed(store, _seed(rawg: _rawg));

    final game = store.games.single;
    expect(game.rawgId, 9767);
    expect(game.coverUrl, 'https://exemplo/hk.jpg');
    expect(game.status, GameStatus.finalizado);
    expect(game.rating, 5);
    expect(game.notes, 'Falta: o final verdadeiro');
  });
}

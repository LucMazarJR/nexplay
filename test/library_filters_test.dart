import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/library/models/library_filter.dart';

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
      );
      final json = jsonDecode(jsonEncode(filter)) as Map<String, dynamic>;
      final restored = LibraryFilter.fromJson(json);
      expect(restored.platforms, filter.platforms);
      expect(restored.genres, filter.genres);
      expect(restored.tags, filter.tags);

      final broken = LibraryFilter.fromJson({
        'platforms': 'PC',
        'genres': [3],
        'tags': [null, 'Indie'],
      });
      expect(broken.platforms, isEmpty);
      expect(broken.genres, isEmpty);
      expect(broken.tags, {'Indie'});
    });
  });
}

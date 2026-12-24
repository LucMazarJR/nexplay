import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/pick/recommender.dart';
import 'package:nexplay/features/library/models/game.dart';

import 'helpers.dart';

final _now = DateTime(2026, 12, 23, 15);

SwipeSignal _signal(
  String name, {
  required bool liked,
  String? genre,
  List<String> tags = const [],
  int daysAgo = 0,
}) => SwipeSignal(
  gameName: name,
  gameId: name.toLowerCase().replaceAll(' ', '-'),
  liked: liked,
  source: 'fila',
  at: _now.subtract(Duration(days: daysAgo)),
  genre: genre,
  tags: tags,
);

Game _finished(String name, {String? genre, List<String> tags = const []}) =>
    testGame(
      name,
      status: GameStatus.finalizado,
      genre: genre,
      tags: tags,
      rating: 5,
    );

List<String> _rank(
  List<Game> queue, {
  List<Game> played = const [],
  List<SwipeSignal> signals = const [],
}) {
  final recommender = Recommender(
    library: [...played, ...queue],
    signals: signals,
    now: _now,
  );
  return recommender
      .rank(queue, GameTraits.ofGame)
      .map((game) => game.name)
      .toList();
}

void main() {
  group('ordem', () {
    test('nota quebrada pesa entre as duas cheias', () {
      List<String> rank(double rpg, double puzzle) => _rank(
        [
          testGame('Masmorra', genre: 'RPG'),
          testGame('Blocos', genre: 'Puzzle'),
        ],
        played: [
          for (final (name, genre, rating) in [
            ('Hades', 'RPG', rpg),
            ('Portal', 'Puzzle', puzzle),
          ])
            testGame(
              name,
              status: GameStatus.finalizado,
              genre: genre,
              rating: rating,
            ),
        ],
      );
      // Com notas iguais, vale a ordem em que vieram.
      expect(rank(3, 3).first, 'Masmorra');
      expect(rank(3, 3.9).first, 'Blocos');
      expect(rank(3.9, 3).first, 'Masmorra');
    });

    test('o que parece com o que a pessoa gostou vem primeiro', () {
      final names = _rank(
        [
          testGame('Corrida 1', genre: 'Corrida'),
          testGame('Sem dados'),
          testGame('Masmorra', genre: 'RPG', tags: ['Difícil']),
        ],
        played: [
          _finished('Hades', genre: 'RPG', tags: ['Difícil', 'Roguelike']),
        ],
      );
      expect(names.first, 'Masmorra');
    });

    test('nota baixa e jogos pulados puxam para baixo', () {
      final names = _rank(
        [
          testGame('Luta 1', genre: 'Luta'),
          testGame('Corrida 1', genre: 'Corrida'),
          testGame('Puzzle 1', genre: 'Puzzle'),
        ],
        played: [
          testGame(
            'Ringue',
            genre: 'Luta',
            status: GameStatus.finalizado,
            rating: 1,
          ),
        ],
        signals: [
          for (var i = 0; i < 5; i++)
            _signal('Pista $i', liked: false, genre: 'Corrida'),
        ],
      );
      expect(names.first, 'Puzzle 1');
    });

    test('gesto antigo pesa menos que gesto novo', () {
      final names = _rank(
        [
          testGame('Luta 1', genre: 'Luta'),
          testGame('Puzzle 1', genre: 'Puzzle'),
        ],
        signals: [
          _signal('Ringue', liked: true, genre: 'Luta', daysAgo: 300),
          _signal('Blocos', liked: true, genre: 'Puzzle', daysAgo: 2),
        ],
      );
      expect(names, ['Puzzle 1', 'Luta 1']);
    });

    test('jogo pulado agora há pouco vai para o fim, mas volta depois', () {
      final queue = [
        testGame('Masmorra', genre: 'RPG'),
        testGame('Puzzle 1', genre: 'Puzzle'),
      ];
      final played = [
        for (var i = 0; i < 5; i++) _finished('Saga $i', genre: 'RPG'),
      ];
      List<String> after(int days) => _rank(
        queue,
        played: played,
        signals: [
          _signal('Masmorra', liked: false, genre: 'RPG', daysAgo: days),
        ],
      );
      expect(after(0).last, 'Masmorra');
      expect(after(45).first, 'Masmorra');
    });

    test('característica que quase todo jogo tem pesa menos', () {
      final names = _rank(
        [
          for (var i = 0; i < 20; i++) testGame('Indie $i', tags: ['Indie']),
          testGame('Noite', tags: ['Terror']),
        ],
        played: [
          _finished('Hades', tags: ['Indie', 'Terror']),
        ],
      );
      expect(names.first, 'Noite');
    });

    test('no máximo dois do mesmo gênero seguidos quando há outros', () {
      final names = _rank(
        [
          for (var i = 0; i < 10; i++) testGame('RPG $i', genre: 'RPG'),
          for (var i = 0; i < 5; i++) testGame('Puzzle $i', genre: 'Puzzle'),
        ],
        played: [
          for (var i = 0; i < 5; i++) _finished('Saga $i', genre: 'RPG'),
        ],
      );
      expect(names.first, startsWith('RPG'));
      for (var i = 0; i + 2 < 12; i++) {
        final three = names.sublist(i, i + 3);
        expect(
          three.every((n) => n.startsWith('RPG')),
          isFalse,
          reason: '$three',
        );
      }
    });

    test('a variedade considera os cards que já estavam na tela', () {
      final rpgs = [
        for (var i = 0; i < 3; i++) testGame('RPG $i', genre: 'RPG'),
      ];
      final recommender = Recommender(library: rpgs, now: _now);
      final ranked = recommender.rank(
        [rpgs.last, testGame('Puzzle 1', genre: 'Puzzle')],
        GameTraits.ofGame,
        previous: [for (final game in rpgs.take(2)) GameTraits.ofGame(game)],
      );
      expect(ranked.first.name, 'Puzzle 1');
    });

    test('sem histórico, mantém a ordem recebida', () {
      final queue = [testGame('B'), testGame('C', genre: 'RPG'), testGame('A')];
      expect(_rank(queue), ['B', 'C', 'A']);
      expect(_rank([]), isEmpty);
    });
  });

  group('no momento', () {
    final queue = [
      testGame(
        'RPG novo',
        genre: 'RPG',
        tags: ['Por turnos'],
        playtimeHours: 40,
      ),
      testGame('Outro', genre: 'Ação', tags: ['Roguelike'], playtimeHours: 4),
    ];
    // Gosta mais de RPG, mas também de ação.
    final gosto = [
      testGame(
        'Ação zerado',
        status: GameStatus.finalizado,
        genre: 'Ação',
        tags: ['Roguelike'],
        rating: 5,
        playtimeHours: 4,
      ),
      for (var i = 0; i < 2; i++)
        testGame(
          'RPG zerado $i',
          status: GameStatus.finalizado,
          genre: 'RPG',
          tags: ['Por turnos'],
          rating: 5,
          playtimeHours: 40,
        ),
    ];

    test('varia do que está sendo jogado, mesmo sendo o gosto da pessoa', () {
      final playing = testGame(
        'RPG de agora',
        status: GameStatus.jogando,
        genre: 'RPG',
        tags: ['Por turnos'],
        playtimeHours: 60,
      );
      List<String> ranked({required bool vary}) => [
        for (final game in Recommender(
          library: [...gosto, playing, ...queue],
          vary: vary,
          now: _now,
        ).rank(queue, GameTraits.ofGame))
          game.name,
      ];

      expect(ranked(vary: true).first, 'Outro');
      expect(ranked(vary: false).first, 'RPG novo');

      final recommender = Recommender(
        library: [...gosto, playing, ...queue],
        now: _now,
      );
      expect(recommender.varyingFrom?.name, 'RPG de agora');
      expect(
        recommender.differentFrom(GameTraits.ofGame(queue.last)),
        'RPG de agora',
      );
      expect(recommender.differentFrom(GameTraits.ofGame(queue.first)), isNull);
    });

    test('jogado há muito tempo já não pesa', () {
      final old = gosto.first.copyWith(
        lastPlayedAt: _now.subtract(const Duration(days: 200)),
      );
      final recommender = Recommender(library: [old, ...queue], now: _now);
      expect(recommender.varyingFrom, isNull);
    });

    test('o que acabou de ser curtido puxa os parecidos', () {
      final likes = [
        for (var i = 0; i < 3; i++)
          _signal('Curtido $i', liked: true, genre: 'Puzzle'),
      ];
      final games = [
        testGame('Ação', genre: 'Ação'),
        testGame('Corrida', genre: 'Corrida'),
        testGame('Puzzle', genre: 'Puzzle'),
      ];
      expect(_rank(games, signals: likes).first, 'Puzzle');
    });

    test('largar um jogo afasta os parecidos', () {
      final dropped = testGame(
        'Largado',
        status: GameStatus.larguei,
        genre: 'Corrida',
      );
      final games = [
        testGame('Corrida', genre: 'Corrida'),
        testGame('Puzzle', genre: 'Puzzle'),
      ];
      expect(_rank(games, played: [dropped]).last, 'Corrida');
    });

    test('mistura os grupos na proporção pedida', () {
      final games = [
        for (var i = 0; i < 60; i++) testGame('novo $i'),
        for (var i = 0; i < 60; i++)
          testGame('volta $i', status: GameStatus.continuar),
      ];
      final top = Recommender(library: games, now: _now)
          .rank(
            games,
            GameTraits.ofGame,
            groupOf: (game) => game.status == GameStatus.novo
                ? ('novos', 0.75)
                : ('continuar', 0.25),
          )
          .take(20);
      final again = top.where((g) => g.status == GameStatus.continuar).length;
      expect(again, inInclusiveRange(4, 6));
    });
  });

  group('embaralhada do dia', () {
    final games = [
      for (var i = 0; i < 26; i++) testGame(String.fromCharCode(65 + i)),
    ];
    List<String> names(DateTime day, [List<Game>? list]) =>
        dailyShuffle(list ?? games, day).map((g) => g.name).toList();

    test('é igual no mesmo dia, muda no outro e nunca é alfabética', () {
      final today = names(DateTime(2026, 12, 23, 8));
      final alphabetical = games.map((g) => g.name).toList();
      expect(names(DateTime(2026, 12, 23, 22)), today);
      expect(names(DateTime(2026, 12, 24)), isNot(today));
      expect(today, isNot(alphabetical));
      expect(today.toSet(), alphabetical.toSet());
      // Nem "quase" alfabética: poucos vizinhos ficam em sequência.
      var inSequence = 0;
      for (var i = 1; i < today.length; i++) {
        if (today[i].codeUnitAt(0) - today[i - 1].codeUnitAt(0) == 1) {
          inSequence++;
        }
      }
      expect(inSequence, lessThan(5));
    });

    test('entrar um jogo não mexe na ordem dos outros', () {
      final day = DateTime(2026, 12, 23);
      final before = names(day);
      final after = names(day, [testGame('Novato'), ...games]);
      expect(after.where((name) => name != 'Novato'), before);
    });
  });

  group('motivo', () {
    String? reason(Game game, List<Game> played, {List<SwipeSignal>? signals}) {
      return Recommender(
        library: [...played, game],
        signals: signals ?? const [],
        now: _now,
      ).reasonFor(GameTraits.ofGame(game));
    }

    test('jogo muito parecido é citado pelo nome', () {
      expect(
        reason(testGame('Masmorra', genre: 'RPG', tags: ['Roguelike']), [
          _finished('Hades', genre: 'RPG', tags: ['Roguelike']),
          _finished('Celeste', genre: 'Plataforma', tags: ['Difícil']),
        ]),
        'Parecido com Hades',
      );
    });

    test('gosto repetido vira costume', () {
      expect(
        reason(
          testGame('Reino', genre: 'RPG', tags: ['Espaço', 'Fofo', 'Mistério']),
          [
            _finished('Saga 1', genre: 'RPG', tags: ['Terror', 'Difícil']),
            _finished('Saga 2', genre: 'RPG', tags: ['Fantasia', 'Pixel art']),
            _finished('Saga 3', genre: 'RPG', tags: ['Co-op', 'Curto']),
          ],
        ),
        'Você costuma gostar de RPG',
      );
    });

    test('um jogo só não é costume', () {
      expect(
        reason(
          testGame('Reino', genre: 'RPG', tags: ['Espaço', 'Fofo', 'Mistério']),
          [
            _finished('Hades', genre: 'RPG', tags: ['Terror', 'Difícil']),
          ],
        ),
        'RPG, como Hades',
      );
    });

    test('não inventa quando não há o que dizer', () {
      final rpg = testGame('Masmorra', genre: 'RPG');
      expect(reason(rpg, []), isNull);
      expect(reason(testGame('Vazio'), [_finished('Hades')]), isNull);
      expect(reason(rpg, [_finished('Blocos', genre: 'Puzzle')]), isNull);
      // O gesto no próprio jogo não serve de explicação.
      final itself = _signal('Masmorra', liked: true, genre: 'RPG');
      expect(reason(rpg, [], signals: [itself]), isNull);
    });
  });

  test('sugestões do RAWG usam o mesmo perfil', () {
    final recommender = Recommender(
      library: [
        _finished('Hades', genre: 'RPG'),
        _finished('Saga', genre: 'RPG'),
        _finished('Blocos', genre: 'Puzzle'),
      ],
      now: _now,
    );
    expect(recommender.topGenres(2), ['RPG', 'Puzzle']);

    const popular = CatalogGame(id: 1, name: 'Pista', genre: 'Corrida');
    const rpg = CatalogGame(id: 2, name: 'Reino', genre: 'RPG', playtime: 0);
    expect(recommender.rank([popular, rpg], GameTraits.ofCatalog), [
      rpg,
      popular,
    ]);
  });

  test('gesto guarda gênero e tags, e gesto antigo continua valendo', () {
    final signal = _signal('Hades', liked: true, genre: 'RPG', tags: ['Indie']);
    final json =
        jsonDecode(jsonEncode(signal.toJson())) as Map<String, dynamic>;
    expect(SwipeSignal.fromJson(json).genre, 'RPG');
    expect(SwipeSignal.fromJson(json).tags, ['Indie']);

    json
      ..remove('genre')
      ..remove('tags');
    expect(SwipeSignal.fromJson(json).genre, isNull);
    expect(SwipeSignal.fromJson(json).tags, isEmpty);
  });

  test('750 jogos sem gênero nem tags: rápido e fora de ordem alfabética', () {
    final library = [
      for (var i = 0; i < 750; i++)
        testGame(
          'Jogo ${i.toString().padLeft(3, '0')}',
          platform: i.isEven ? 'PC' : 'PlayStation',
          status: i % 7 == 0 ? GameStatus.finalizado : GameStatus.novo,
        ),
    ];
    final signals = [
      for (var i = 0; i < 500; i++)
        _signal('Jogo ${i.toString().padLeft(3, '0')}', liked: false),
    ];
    final queue = library.where((g) => g.status == GameStatus.novo).toList();

    final watch = Stopwatch()..start();
    final ranked = Recommender(
      library: library,
      signals: signals,
      now: _now,
    ).rank(dailyShuffle(queue, _now), GameTraits.ofGame);
    watch.stop();

    expect(ranked, hasLength(queue.length));
    final names = ranked.map((g) => g.name).toList();
    expect(names.take(20), isNot([...names.take(20)]..sort()));
    // Folga grande: aqui o código roda sem otimização.
    printOnFailure('levou ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}

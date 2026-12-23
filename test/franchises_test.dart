import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/discover/franchises.dart';
import 'package:nexplay/features/library/models/game.dart';

import 'helpers.dart';

void main() {
  List<String> together(List<Game> games) => [
    for (final game in Franchises(games).membersWith(games.first)) game.name,
  ];

  test('junta pelo nome da série', () {
    expect(
      together([
        testGame('Halo: Combat Evolved'),
        testGame('Halo 2'),
        testGame('HALO 3: ODST'),
        testGame('Hades'),
      ]),
      ['Halo: Combat Evolved', 'Halo 2', 'HALO 3: ODST'],
    );
    expect(
      together([
        testGame("Dragon's Dogma"),
        testGame('Dragon’s Dogma 2'),
        testGame('Dragon Age II'),
      ]),
      ["Dragon's Dogma", 'Dragon’s Dogma 2'],
    );
    expect(
      together([
        testGame('Resident Evil 5'),
        testGame('Resident Evil Village'),
      ]),
      ['Resident Evil 5', 'Resident Evil Village'],
    );
  });

  test('uma palavra igual no começo não faz uma série', () {
    expect(
      together([
        testGame('Kingdom: Two Crowns'),
        testGame('Kingdom Come: Deliverance'),
      ]),
      ['Kingdom: Two Crowns'],
    );
    // O número do começo é parte do nome, não a ordem na série.
    expect(together([testGame('7 Days to Die'), testGame('7 Sins')]), [
      '7 Days to Die',
    ]);
  });

  test('a franquia escrita pela pessoa vale mais que o nome', () {
    final skyrim = Game.fromJson({
      ...testGame('Skyrim').toJson(),
      'franchise': 'The Elder Scrolls',
    });
    expect(together([testGame('The Elder Scrolls Online'), skyrim]), [
      'The Elder Scrolls Online',
      'Skyrim',
    ]);
  });

  group('um por franquia', () {
    List<String> chosen(List<Game> games) => [
      for (final game in Franchises(games).onePerFranchise(games)) game.name,
    ];

    test('o mais antigo que a pessoa nunca jogou', () {
      expect(
        chosen([
          testGame('Halo 3', releaseYear: 2007),
          testGame('Halo 2', releaseYear: 2004),
          testGame('Halo Infinite'),
          testGame('Halo', releaseYear: 2001, status: GameStatus.continuar),
          testGame('Celeste'),
        ]),
        ['Halo 2', 'Halo Infinite', 'Celeste'],
      );
    });

    test('sem nenhum novo, o mais antigo para continuar', () {
      expect(
        chosen([
          testGame('Halo 2', releaseYear: 2004, status: GameStatus.continuar),
          testGame('Halo', releaseYear: 2001, status: GameStatus.continuar),
        ]),
        ['Halo'],
      );
    });

    test('some enquanto um dela está sendo jogado ou em Próximos', () {
      expect(
        chosen([
          testGame('Halo', status: GameStatus.jogando),
          testGame('Halo 2'),
        ]),
        isEmpty,
      );
      expect(
        chosen([
          testGame('Halo').copyWith(upNextAt: DateTime(2026)),
          testGame('Halo 2'),
        ]),
        isEmpty,
      );
    });
  });
}

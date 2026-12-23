/// Opções fixas dos formulários.
abstract final class GameOptions {
  static const List<String> categories = [
    'Ação',
    'Aventura',
    'RPG',
    'Estratégia',
    'Simulação',
    'Puzzle',
    'Esporte',
    'Plataforma',
    'Tiro',
    'Corrida',
    'Luta',
    'Casual',
  ];

  static const List<String> platforms = [
    'PC',
    'PlayStation',
    'Xbox',
    'Switch',
    'Mobile',
  ];

  /// Onde dá para jogar ou conseguir o jogo.
  static const List<String> stores = [...ownedStores, 'PlayStation', 'Pirata'];

  /// Só as lojas em que o jogo é seu. Pirata diz onde achar, e PlayStation fica
  /// de fora porque não há mais um console para jogar.
  static const List<String> ownedStores = ['Steam', 'GOG', 'Epic', 'Prime'];

  static const List<String> presetTags = [
    'Indie',
    'Difícil',
    'Relaxante',
    'Multiplayer',
    'História forte',
    'Curto',
  ];
}

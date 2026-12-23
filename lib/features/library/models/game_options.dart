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

  /// Onde a pessoa tem o jogo. Nenhuma marcada quer dizer que ainda não tem.
  static const List<String> stores = [...ownedStores, 'PlayStation'];

  /// As que contam como "já tenho". PlayStation fica de fora porque não há mais
  /// um console para jogar.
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

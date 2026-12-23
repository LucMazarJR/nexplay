/// Traduções entre os dados do RAWG (em inglês) e os nomes usados no app.
abstract final class RawgMappings {
  /// slug do gênero no RAWG -> nome em português.
  static const Map<String, String> genres = {
    'action': 'Ação',
    'adventure': 'Aventura',
    'role-playing-games-rpg': 'RPG',
    'strategy': 'Estratégia',
    'simulation': 'Simulação',
    'puzzle': 'Puzzle',
    'sports': 'Esporte',
    'platformer': 'Plataforma',
    'shooter': 'Tiro',
    'racing': 'Corrida',
    'fighting': 'Luta',
    'arcade': 'Arcade',
    'casual': 'Casual',
    'indie': 'Indie',
    'family': 'Família',
    'board-games': 'Tabuleiro',
    'card': 'Cartas',
    'educational': 'Educativo',
    'massively-multiplayer': 'MMO',
  };

  /// slug da tag no RAWG -> tag em português. Tags fora da lista são ignoradas.
  ///
  /// A ordem importa: um jogo fica só com as primeiras que tiver, então vêm
  /// antes as que mais dizem como é jogar.
  static const Map<String, String> tags = {
    'turn-based': 'Por turnos',
    'turn-based-combat': 'Por turnos',
    'turn-based-strategy': 'Por turnos',
    'turn-based-tactics': 'Por turnos',
    'jrpg': 'JRPG',
    'metroidvania': 'Metroidvania',
    'roguelike': 'Roguelike',
    'roguelite': 'Roguelike',
    'souls-like': 'Soulslike',
    'visual-novel': 'Visual novel',
    'open-world': 'Mundo aberto',
    'horror': 'Terror',
    'survival': 'Sobrevivência',
    'stealth': 'Furtivo',
    'hack-and-slash': 'Hack and slash',
    'sandbox': 'Sandbox',
    'building': 'Construção',
    'farming': 'Fazenda',
    'management': 'Gerenciamento',
    'story-rich': 'História forte',
    'choices-matter': 'Escolhas importam',
    'short': 'Curto',
    'difficult': 'Difícil',
    'relaxing': 'Relaxante',
    'cozy': 'Aconchegante',
    'online-co-op': 'Co-op',
    'co-op': 'Co-op',
    'multiplayer': 'Multiplayer',
    'mystery': 'Mistério',
    'sci-fi': 'Ficção científica',
    'fantasy': 'Fantasia',
    'space': 'Espaço',
    'anime': 'Anime',
    'pixel-graphics': 'Pixel art',
    'cute': 'Fofo',
    'funny': 'Engraçado',
    'exploration': 'Exploração',
    'atmospheric': 'Atmosférico',
    'great-soundtrack': 'Trilha marcante',
  };

  /// Família de plataforma do app -> ids de "parent_platforms" no RAWG.
  static const Map<String, String> platformIds = {
    'PC': '1',
    'PlayStation': '2',
    'Xbox': '3',
    'Switch': '7',
    'Nintendo': '7',
    'Mobile': '4,8',
  };

  static String? genreSlugFor(String genre) {
    for (final entry in genres.entries) {
      if (entry.value == genre) return entry.key;
    }
    return null;
  }

  static String? tagSlugFor(String tag) {
    for (final entry in tags.entries) {
      if (entry.value == tag) return entry.key;
    }
    return null;
  }

  /// Converte as plataformas do RAWG nas famílias usadas pelo app.
  static List<String> platformFamilies(
    List<String> parentSlugs,
    List<String> platformSlugs,
  ) {
    final families = <String>{};
    for (final slug in parentSlugs) {
      switch (slug) {
        case 'pc' || 'mac' || 'linux':
          families.add('PC');
        case 'playstation':
          families.add('PlayStation');
        case 'xbox':
          families.add('Xbox');
        case 'nintendo':
          families.add(
            platformSlugs.any((p) => p.startsWith('nintendo-switch'))
                ? 'Switch'
                : 'Nintendo',
          );
        case 'ios' || 'android':
          families.add('Mobile');
      }
    }
    return families.toList();
  }
}

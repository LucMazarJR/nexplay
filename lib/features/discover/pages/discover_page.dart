import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/widgets/catalog_preview_sheet.dart';
import 'package:nexplay/features/discover/widgets/swipe_card.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/game_options.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

enum DiscoverMode {
  fila('Da minha fila', 'Jogar agora', Icons.play_arrow_rounded),
  novos('Jogos novos', 'Quero', Icons.add_rounded);

  const DiscoverMode(this.label, this.likeLabel, this.likeIcon);

  final String label;
  final String likeLabel;
  final IconData likeIcon;
}

/// Um card do baralho: ou um jogo da biblioteca, ou um sugerido pelo RAWG.
class _DeckItem {
  _DeckItem.fromGame(Game this.game)
    : catalog = null,
      key = 'g-${game.id}',
      title = game.name,
      meta = game.meta,
      tags = game.tags,
      why = 'Na sua fila ${formatTimeAgo(game.addedAt)}';

  _DeckItem.fromCatalog(CatalogGame this.catalog, {required this.why})
    : game = null,
      key = 'r-${catalog.id}',
      title = catalog.name,
      meta = [
        catalog.genre,
        catalog.platforms.take(2).join(' · '),
      ].where((s) => s != null && s.isNotEmpty).join(' · '),
      tags = catalog.tags;

  final Game? game;
  final CatalogGame? catalog;
  final String key;
  final String title;
  final String meta;
  final List<String> tags;
  final String why;

  String? get imageUrl => game?.coverUrl ?? catalog?.imageUrl;
  String? get imagePath => game?.coverPath;
}

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _cardKey = GlobalKey<SwipeCardState>();
  DiscoverMode _mode = DiscoverMode.fila;
  String? _platform;

  /// Conta os gestos; entra na chave do card para cada card ser "novo".
  int _swipes = 0;

  /// Jogos da fila pulados nesta sessão, na ordem em que foram pulados.
  final List<String> _skippedQueue = [];

  // Sugestões do RAWG
  List<_DeckItem> _suggestions = [];
  final Set<int> _dismissed = {};
  bool _loadingSuggestions = false;
  String? _suggestionsError;
  int _suggestionsPage = 1;
  bool _suggestionsExhausted = false;

  List<_DeckItem> _queueDeck(LibraryController library) {
    final games = library.games.where((g) {
      if (g.status != GameStatus.novo) return false;
      if (_platform == null) return true;
      return g.platform == _platform || g.platforms.contains(_platform);
    }).toList()..sort((a, b) => a.addedAt.compareTo(b.addedAt));

    final fresh = games.where((g) => !_skippedQueue.contains(g.id));
    final skipped = _skippedQueue
        .map((id) => games.where((g) => g.id == id).firstOrNull)
        .whereType<Game>();
    return [...fresh, ...skipped].map(_DeckItem.fromGame).toList();
  }

  List<_DeckItem> _suggestionDeck(LibraryController library) {
    return _suggestions
        .where((item) => !_dismissed.contains(item.catalog!.id))
        .where(
          (item) =>
              !library.contains(rawgId: item.catalog!.id, name: item.title),
        )
        .toList();
  }

  Future<void> _loadSuggestions({bool reset = false}) async {
    final client = CatalogScope.of(context);
    final library = LibraryScope.read(context);
    if (!client.isConfigured || _loadingSuggestions) return;
    if (reset) {
      _suggestions = [];
      _suggestionsPage = 1;
      _suggestionsExhausted = false;
    }

    // Os gêneros mais comuns da biblioteca guiam as sugestões.
    final counts = <String, int>{};
    for (final game in library.games) {
      final slug = game.genre == null
          ? null
          : RawgMappings.genreSlugFor(game.genre!);
      if (slug != null) counts[slug] = (counts[slug] ?? 0) + 1;
    }
    final topGenres =
        (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(3)
            .map((e) => e.key)
            .toList();

    setState(() {
      _loadingSuggestions = true;
      _suggestionsError = null;
    });
    try {
      final results = await client.browse(
        genreSlugs: topGenres,
        platformFamily: _platform,
        page: _suggestionsPage,
      );
      if (!mounted) return;
      final items = results
          .map(
            (game) => _DeckItem.fromCatalog(game, why: _whyFor(game, library)),
          )
          .toList();
      setState(() {
        _suggestions = [..._suggestions, ...items];
        _suggestionsPage++;
        _suggestionsExhausted = results.isEmpty;
        _loadingSuggestions = false;
      });
    } on RawgException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSuggestions = false;
        _suggestionsError = e.message;
      });
    }
  }

  String _whyFor(CatalogGame game, LibraryController library) {
    for (final owned in library.games) {
      if (owned.genre != null &&
          owned.genre == game.genre &&
          owned.status != GameStatus.novo) {
        return 'Parecido com ${owned.name}';
      }
    }
    if (game.rating != null && game.rating! >= 4) {
      return 'Nota ${game.rating!.toStringAsFixed(1).replaceAll('.', ',')} no RAWG';
    }
    return 'Popular no RAWG';
  }

  void _setMode(DiscoverMode mode) {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    if (mode == DiscoverMode.novos && _suggestions.isEmpty) _loadSuggestions();
  }

  Future<void> _chooseFilter() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: SectionLabel('Plataforma'),
            ),
            for (final option in ['Todas', ...GameOptions.platforms])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(option),
                trailing:
                    (option == 'Todas'
                        ? _platform == null
                        : _platform == option)
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppColors.accentSoft,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() => _platform = picked == 'Todas' ? null : picked);
    if (_mode == DiscoverMode.novos || _suggestions.isNotEmpty) {
      _loadSuggestions(reset: true);
    }
  }

  Future<void> _handleSwipe(_DeckItem item, bool liked) async {
    final library = LibraryScope.read(context);
    final client = CatalogScope.of(context);
    setState(() => _swipes++);

    unawaited(
      library.recordSignal(
        SwipeSignal(
          gameName: item.title,
          liked: liked,
          source: _mode.name,
          at: DateTime.now(),
          gameId: item.game?.id,
          rawgId: item.catalog?.id ?? item.game?.rawgId,
        ),
      ),
    );

    if (!liked) {
      setState(() {
        if (item.game != null) {
          _skippedQueue
            ..remove(item.game!.id)
            ..add(item.game!.id);
        } else {
          _dismissed.add(item.catalog!.id);
        }
      });
      _maybeLoadMore(library);
      return;
    }

    String gameId;
    if (item.game != null) {
      gameId = item.game!.id;
      await library.setStatus(gameId, GameStatus.jogando);
    } else {
      final catalog = item.catalog!;
      _dismissed.add(catalog.id);
      final game = catalog.toGame(status: GameStatus.novo);
      gameId = game.id;
      await library.add(game);
      unawaited(_fillDetails(client, library, game.id, catalog));
    }
    if (!mounted) return;
    setState(() {});
    _maybeLoadMore(library);
    await _showMatch(item, gameId);
  }

  /// Completa descrição e desenvolvedora em segundo plano.
  Future<void> _fillDetails(
    RawgClient client,
    LibraryController library,
    String id,
    CatalogGame catalog,
  ) async {
    final full = await withDetails(client, catalog);
    final current = library.byId(id);
    if (current == null) return;
    await library.update(
      current.copyWith(
        description: full.description,
        developer: full.developer,
      ),
    );
  }

  void _maybeLoadMore(LibraryController library) {
    if (_mode != DiscoverMode.novos || _suggestionsExhausted) return;
    if (_suggestionDeck(library).length < 3) _loadSuggestions();
  }

  Future<void> _showMatch(_DeckItem item, String gameId) async {
    final open = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xE60A0A0E),
      pageBuilder: (context, _, _) =>
          _MatchView(item: item, fromQueue: item.game != null),
    );
    if (open == true && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => GameDetailPage(gameId: gameId)),
      );
    }
  }

  void _openDetails(_DeckItem item) {
    if (item.game != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameDetailPage(gameId: item.game!.id),
        ),
      );
    } else {
      showCatalogPreview(context, item.catalog!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final deck = _mode == DiscoverMode.fila
        ? _queueDeck(library)
        : _suggestionDeck(library);
    final current = deck.isEmpty ? null : deck.first;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: const Text(
                                'Descobrir',
                                style: AppText.pageTitle,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _platform == null
                                  ? 'O que jogar agora?'
                                  : 'O que jogar agora? · $_platform',
                              style: AppText.subtitle,
                            ),
                          ],
                        ),
                      ),
                      RoundIconButton(
                        icon: Icons.tune_rounded,
                        tooltip: 'Filtros',
                        onPressed: _chooseFilter,
                        background: _platform == null
                            ? AppColors.surface
                            : AppColors.accentContainer,
                        borderColor: _platform == null
                            ? AppColors.border
                            : AppColors.accentBorderStrong,
                        radius: 14,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _ModeToggle(mode: _mode, onChanged: _setMode),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: current == null ? _buildEmpty() : _buildDeck(deck),
              ),
            ),
            if (current != null)
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 16),
                child: _ActionRow(
                  likeLabel: _mode.likeLabel,
                  likeIcon: _mode.likeIcon,
                  onSkip: () => _cardKey.currentState?.swipe(false),
                  onDetails: () => _openDetails(current),
                  onLike: () => _cardKey.currentState?.swipe(true),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeck(List<_DeckItem> deck) {
    final current = deck.first;
    final next1 = deck.length > 1 ? deck[1] : null;
    final next2 = deck.length > 2 ? deck[2] : null;

    return Stack(
      children: [
        if (next2 != null)
          Positioned(
            left: 24,
            right: 24,
            top: 24,
            bottom: 0,
            child: _BackCard(item: next2, opacity: 0.35),
          ),
        if (next1 != null)
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            bottom: 12,
            child: _BackCard(item: next1, opacity: 0.6),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 24,
          child: SwipeCard(
            key: _cardKey,
            likeLabel: _mode.likeLabel,
            onSwipe: (liked) => _handleSwipe(current, liked),
            // A chave de valor garante um card novo (sem o arrasto anterior).
            child: KeyedSubtree(
              key: ValueKey('${current.key}#$_swipes'),
              child: _DeckCard(item: current),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty() {
    final configured = CatalogScope.of(context).isConfigured;
    if (_mode == DiscoverMode.fila) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyMessage(
            icon: Icons.inbox_outlined,
            title: 'Sua fila está vazia',
            message: _platform == null
                ? 'Jogos marcados como Novo aparecem aqui para você decidir o que jogar.'
                : 'Nenhum jogo Novo para $_platform na sua biblioteca.',
            action: configured
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _setMode(DiscoverMode.novos),
                    child: const Text('Ver jogos novos'),
                  )
                : null,
          ),
        ),
      );
    }
    if (!configured) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Sugestões desligadas',
            message: 'As sugestões de jogos novos vêm do RAWG. Rode o app com a chave da API (veja o README).',
          ),
        ),
      );
    }
    if (_loadingSuggestions) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: SingleChildScrollView(
        child: EmptyMessage(
          icon: _suggestionsError != null
              ? Icons.wifi_off_rounded
              : Icons.auto_awesome_outlined,
          title: _suggestionsError != null
              ? 'Não deu para carregar'
              : 'Acabaram as sugestões',
          message:
              _suggestionsError ??
              'Volte mais tarde ou troque o filtro de plataforma.',
          action: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => _loadSuggestions(reset: true),
            child: const Text('Tentar de novo'),
          ),
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final DiscoverMode mode;
  final ValueChanged<DiscoverMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final (index, option) in DiscoverMode.values.indexed) ...[
            if (index > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                button: true,
                selected: option == mode,
                child: Material(
                  color: option == mode
                      ? AppColors.accentContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChanged(option),
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        child: Text(
                          option.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: option == mode
                                ? AppColors.accentText
                                : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BackCard extends StatelessWidget {
  const _BackCard({required this.item, required this.opacity});

  final _DeckItem item;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: Container(
          decoration: BoxDecoration(
            color: coverColorsFor(item.title).background,
            borderRadius: BorderRadius.circular(26),
          ),
        ),
      ),
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({required this.item});

  final _DeckItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CoverArt(
                title: item.title,
                imageUrl: item.imageUrl,
                imagePath: item.imagePath,
                radius: 0,
                monoSize: 120,
                monoOnTop: true,
              ),
            ),
            Container(
              color: AppColors.navBar,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: AppColors.accentText,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.why,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 28,
                      height: 1.05,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (item.meta.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      item.meta,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                  if (item.tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in item.tags.take(3))
                          TagPill(tag, height: 28, fontSize: 12.5),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.likeLabel,
    required this.likeIcon,
    required this.onSkip,
    required this.onDetails,
    required this.onLike,
  });

  final String likeLabel;
  final IconData likeIcon;
  final VoidCallback onSkip;
  final VoidCallback onDetails;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    Widget labeled(Widget button, String label, {bool strong = false}) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          button,
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                color: strong ? AppColors.accentText : AppColors.textMuted,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        labeled(
          RoundIconButton(
            icon: Icons.close_rounded,
            iconSize: 28,
            tooltip: 'Pular',
            onPressed: onSkip,
            size: 64,
            background: AppColors.surface,
            borderColor: AppColors.borderStrong,
          ),
          'Pular',
        ),
        const SizedBox(width: 30),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: labeled(
            RoundIconButton(
              icon: Icons.info_outline_rounded,
              tooltip: 'Ver detalhes do jogo',
              onPressed: onDetails,
              size: 52,
              background: AppColors.surface,
              borderColor: AppColors.borderStrong,
            ),
            'Detalhes',
          ),
        ),
        const SizedBox(width: 30),
        labeled(
          Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x4D9B8CFF),
                  blurRadius: 22,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Semantics(
              button: true,
              child: Tooltip(
                message: likeLabel,
                child: Material(
                  color: AppColors.accent,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onLike,
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: Icon(
                        likeIcon,
                        size: 32,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          likeLabel,
          strong: true,
        ),
      ],
    );
  }
}

class _MatchView extends StatelessWidget {
  const _MatchView({required this.item, required this.fromQueue});

  final _DeckItem item;
  final bool fromQueue;

  @override
  Widget build(BuildContext context) {
    final text = fromQueue
        ? '${item.title} saiu da fila e foi para Jogando.'
        : '${item.title} entrou na sua biblioteca como Novo.';

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 140,
                  height: 186,
                  child: CoverArt(
                    title: item.title,
                    imageUrl: item.imageUrl,
                    imagePath: item.imagePath,
                    radius: 20,
                    monoSize: 52,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  fromQueue ? 'Bora jogar!' : 'Boa escolha!',
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 34,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 270),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppColors.textBody,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 290),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Abrir jogo'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('Continuar descobrindo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

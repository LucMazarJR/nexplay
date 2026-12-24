import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/widgets/catalog_preview_sheet.dart';
import 'package:nexplay/features/pick/pick_filter.dart';
import 'package:nexplay/features/pick/recommender.dart';
import 'package:nexplay/features/pick/widgets/filter_sheet.dart';
import 'package:nexplay/features/pick/widgets/swipe_card.dart';
import 'package:nexplay/features/pick/widgets/up_next_list.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/play_flow.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

enum PickMode {
  fila('Da biblioteca', 'Quero jogar', Icons.playlist_add_rounded),
  novos('Jogos novos', 'Quero', Icons.add_rounded),

  /// Os escolhidos. É uma lista, sem cards para arrastar.
  proximos('Próximos');

  const PickMode(
    this.label, [
    this.likeLabel = '',
    this.likeIcon = Icons.add_rounded,
  ]);

  final String label;
  final String likeLabel;
  final IconData likeIcon;
}

/// O card da frente e os dois que aparecem atrás dele.
const _visibleCards = 3;

/// Um card do baralho: ou um jogo da biblioteca, ou um sugerido pelo RAWG.
class _DeckItem {
  _DeckItem.fromGame(Game this.game, {required this.why, int franchiseSize = 1})
    : catalog = null,
      key = 'g-${game.id}',
      title = game.name,
      meta = [
        if (game.meta.isNotEmpty) game.meta,
        if (franchiseSize > 1) 'Franquia com $franchiseSize jogos',
      ].join(' · '),
      genre = game.genre,
      tags = game.tags;

  _DeckItem.fromCatalog(CatalogGame this.catalog, {required this.why})
    : game = null,
      key = 'r-${catalog.id}',
      title = catalog.name,
      meta = [
        catalog.genre,
        catalog.platforms.take(2).join(' · '),
      ].where((s) => s != null && s.isNotEmpty).join(' · '),
      genre = catalog.genre,
      tags = catalog.tags;

  final Game? game;
  final CatalogGame? catalog;
  final String key;
  final String title;
  final String meta;
  final String? genre;
  final List<String> tags;

  /// Por que este jogo apareceu.
  final String why;

  String? get imageUrl => game?.coverUrl ?? catalog?.imageUrl;
  String? get imagePath => game?.coverPath;
}

/// Um gesto feito, com o que é preciso para desfazer.
class _Swipe {
  const _Swipe(this.item, this.mode, this.signal, {this.addedId});

  final _DeckItem item;
  final PickMode mode;
  final SwipeSignal signal;

  /// O jogo que entrou na biblioteca, quando era uma sugestão do RAWG.
  final String? addedId;

  bool get liked => signal.liked;
}

class PickPage extends StatefulWidget {
  const PickPage({super.key});

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  final _cardKey = GlobalKey<SwipeCardState>();

  /// Quanto o card da frente já foi arrastado, de 0 a 1.
  final _dragProgress = ValueNotifier<double>(0);
  PickMode _mode = PickMode.fila;
  PickFilter _filter = const PickFilter();

  /// Conta os gestos; entra na chave do card para cada card ser "novo".
  int _swipes = 0;

  /// Gestos desta sessão, para o botão Voltar.
  final List<_Swipe> _history = [];

  /// De que lado o card da frente está voltando, depois de um Voltar.
  int? _comingFrom;

  /// Ids da fila, na ordem do baralho. Fica guardada para a ordem não mudar
  /// sozinha: só é refeita depois de um gesto, ao trocar o filtro ou quando
  /// entra jogo novo na fila.
  List<String> _queue = [];

  /// Jogos da fila que já passaram nesta sessão, na ordem dos gestos. Eles só
  /// voltam depois de todos os outros.
  final List<String> _seen = [];

  /// Os que chegaram à frente pelo sorteio, para o registro dos gestos.
  final Set<String> _drawn = {};

  /// O recomendador que montou a ordem atual da fila.
  Recommender _recommender = Recommender(library: const []);

  // Sugestões do RAWG
  List<_DeckItem> _suggestions = [];
  final Set<int> _dismissed = {};
  bool _loadingSuggestions = false;
  String? _suggestionsError;
  int _suggestionsPage = 1;
  bool _suggestionsExhausted = false;

  /// Número do último pedido ao RAWG. A resposta de um pedido antigo (o filtro
  /// já mudou) é descartada.
  int _suggestionsRequest = 0;

  /// Gêneros pedidos ao RAWG. São os mesmos em todas as páginas de uma lista.
  List<String> _suggestionGenres = [];

  @override
  void dispose() {
    _dragProgress.dispose();
    super.dispose();
  }

  /// Roda de novo sempre que a biblioteca muda.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ids = _queueGames(LibraryScope.of(context)).keys.toSet();
    _queue = _queue.where(ids.contains).toList();
    if (_queue.length != ids.length) _rankQueue();
  }

  /// Jogos da biblioteca que passam nos filtros, por id. Cada franquia entra
  /// com um só.
  Map<String, Game> _queueGames(LibraryController library) {
    return {
      for (final game in library.franchises.onePerFranchise(
        library.games.where(_filter.matches),
      ))
        game.id: game,
    };
  }

  /// Refaz a ordem da fila com o que se sabe agora do gosto da pessoa.
  void _rankQueue() {
    final library = LibraryScope.read(context);
    final now = DateTime.now();
    final games = _queueGames(library);
    final seen = [for (final id in _seen) ?games.remove(id)];
    // Os cards que já estão na tela ficam onde estão.
    final visible = [
      for (final id in _queue.take(_visibleCards)) ?games.remove(id),
    ];
    // Os outros voltam para o lugar da nota deles.
    _drawn.retainAll(visible.map((game) => game.id));

    _recommender = Recommender(
      library: library.games,
      signals: library.signals,
      vary: _filter.vary,
      now: now,
    );
    final ranked = _recommender.rank(
      dailyShuffle(games.values.toList(), now),
      GameTraits.ofGame,
      groupOf: (game) {
        final group = DeckGroup.of(game) ?? DeckGroup.novos;
        return (group, group.share);
      },
      previous: visible.map(GameTraits.ofGame).toList(),
    );
    _queue = [
      for (final game in [...visible, ...ranked, ...seen]) game.id,
    ];
  }

  /// Só os cards que aparecem na tela, para não montar centenas à toa.
  List<_DeckItem> _queueDeck(LibraryController library) => [
    for (final id in _queue.take(_visibleCards))
      if (library.byId(id) case final game?)
        _DeckItem.fromGame(
          game,
          why: _whyInQueue(game),
          franchiseSize: library.franchises.membersWith(game).length,
        ),
  ];

  String _whyInQueue(Game game) {
    final group = DeckGroup.of(game);
    final note = game.notes.trim().split('\n').first;
    if (group == DeckGroup.continuar && note.isNotEmpty) return 'Falta: $note';
    if (group == DeckGroup.continuar || group == DeckGroup.semFim) {
      final label = group!.label;
      final days = game.daysSincePlayed();
      if (days == null) return '$label, sem registro de quando você jogou';
      final now = DateTime.now();
      final played = now.subtract(Duration(days: days));
      return '$label, você não joga ${formatTimeAgo(played, now: now)}';
    }
    final traits = GameTraits.ofGame(game);
    if (_recommender.reasonFor(traits) case final reason?) return reason;
    final last = _recommender.differentFrom(traits);
    return last == null
        ? 'Na sua fila ${formatTimeAgo(game.addedAt)}'
        : 'Bem diferente de $last';
  }

  List<_DeckItem> _suggestionDeck(LibraryController library) {
    return _suggestions
        .where((item) => !_dismissed.contains(item.catalog!.id))
        .where(
          (item) =>
              !library.contains(rawgId: item.catalog!.id, name: item.title),
        )
        .take(_visibleCards)
        .toList();
  }

  /// Esquece a lista atual e a resposta que ainda estiver a caminho.
  void _resetSuggestions() {
    _suggestionsRequest++;
    _suggestions = [];
    _suggestionsPage = 1;
    _suggestionsExhausted = false;
    _suggestionsError = null;
    _loadingSuggestions = false;
  }

  Future<void> _loadSuggestions() async {
    final client = CatalogScope.of(context);
    final library = LibraryScope.read(context);
    if (!client.isConfigured || _loadingSuggestions) return;
    final request = ++_suggestionsRequest;

    final recommender = Recommender(
      library: library.games,
      signals: library.signals,
      vary: _filter.vary,
    );
    if (_suggestionsPage == 1) {
      _suggestionGenres = _genresToBrowse(library, recommender);
    }

    setState(() {
      _loadingSuggestions = true;
      _suggestionsError = null;
    });
    try {
      // Uma página inteira pode ser de jogos que a pessoa já tem. Nesse caso
      // tenta as próximas, com um limite para não ficar pedindo sem parar.
      for (var attempt = 0; attempt < 5; attempt++) {
        final page = await client.popular(
          CatalogFilters(platform: _filter.platform),
          genreSlugs: _suggestionGenres,
          page: _suggestionsPage,
        );
        final games = await client.withoutDlc([
          for (final game in page.games)
            if (!library.contains(rawgId: game.id, name: game.name)) game,
        ]);
        if (!mounted || request != _suggestionsRequest) return;
        setState(() {
          _addSuggestions(games, recommender);
          _suggestionsPage++;
          _suggestionsExhausted = !page.hasMore;
        });
        if (_suggestionsExhausted ||
            _suggestionDeck(library).length == _visibleCards) {
          break;
        }
      }
      setState(() => _loadingSuggestions = false);
    } on RawgException catch (e) {
      if (!mounted || request != _suggestionsRequest) return;
      setState(() {
        _loadingSuggestions = false;
        _suggestionsError = e.message;
      });
    }
  }

  void _addSuggestions(List<CatalogGame> page, Recommender recommender) {
    final known = {for (final item in _suggestions) item.catalog!.id};
    final ranked = recommender.rank(
      page.where((game) => !known.contains(game.id)).toList(),
      GameTraits.ofCatalog,
      previous: [
        for (final item in _suggestions) GameTraits.ofCatalog(item.catalog!),
      ],
    );
    _suggestions = [
      ..._suggestions,
      for (final game in ranked)
        _DeckItem.fromCatalog(game, why: _whySuggested(game, recommender)),
    ];
  }

  /// O gênero do filtro; sem ele, os do gosto da pessoa ou, sem histórico, os
  /// mais comuns na biblioteca. Devolve os slugs que o RAWG espera.
  List<String> _genresToBrowse(
    LibraryController library,
    Recommender recommender,
  ) {
    var genres = _filter.genre == null
        ? recommender.topGenres(3)
        : [_filter.genre!];
    if (genres.isEmpty) genres = _genresByCount(library);
    return genres
        .map(RawgMappings.genreSlugFor)
        .whereType<String>()
        .take(3)
        .toList();
  }

  /// Gêneros que existem na biblioteca, dos mais comuns para os mais raros.
  List<String> _genresByCount(LibraryController library) {
    final counts = <String, int>{};
    for (final game in library.games) {
      if (game.genre case final genre?) {
        counts[genre] = (counts[genre] ?? 0) + 1;
      }
    }
    return counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }

  String _whySuggested(CatalogGame game, Recommender recommender) {
    final reason = recommender.reasonFor(GameTraits.ofCatalog(game));
    if (reason != null) return reason;
    if (game.rating != null && game.rating! >= 4) {
      return 'Nota ${formatRating(game.rating!)} no RAWG';
    }
    return 'Popular no RAWG';
  }

  void _setMode(PickMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _comingFrom = null;
    });
    if (mode == PickMode.novos && _suggestions.isEmpty) _loadSuggestions();
  }

  Future<void> _chooseFilter() async {
    final genres = _genresByCount(LibraryScope.read(context));
    final picked = await showModalBottomSheet<PickFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FilterSheet(
        initial: _filter,
        // O gênero escolhido continua na lista mesmo se sair da biblioteca.
        genres: {...genres, ?_filter.genre}.toList(),
        forQueue: _mode == PickMode.fila,
        lastGame: _recommender.varyingFrom?.name,
      ),
    );
    if (picked != null && mounted) _applyFilter(picked);
  }

  void _applyFilter(PickFilter filter) {
    if (listEquals(filter.labels, _filter.labels)) return;
    final sameCatalog = listEquals(filter.catalogLabels, _filter.catalogLabels);
    setState(() {
      _filter = filter;
      _history.clear();
      _comingFrom = null;
      _queue = [];
      _rankQueue();
      if (!sameCatalog) _resetSuggestions();
    });
    if (!sameCatalog && _mode == PickMode.novos) _loadSuggestions();
  }

  /// Traz para a frente um jogo qualquer do baralho, menos o que já está lá.
  void _drawRandom() {
    final id = _queue[1 + Random().nextInt(_queue.length - 1)];
    setState(() {
      _comingFrom = null;
      _drawn.add(id);
      _bringToFront(id);
    });
  }

  void _bringToFront(String id) {
    _seen.remove(id);
    _queue = [id, ..._queue.where((other) => other != id)];
  }

  /// O último gesto desta aba que dá para desfazer. Um jogo que mudou depois
  /// dele (começou a ser jogado, por exemplo) fica como está.
  _Swipe? _lastSwipe(LibraryController library) {
    for (final swipe in _history.reversed) {
      if (swipe.mode == _mode && _canUndo(swipe, library)) return swipe;
    }
    return null;
  }

  bool _canUndo(_Swipe swipe, LibraryController library) {
    final _DeckItem(:game, :catalog) = swipe.item;
    if (game != null) {
      return swipe.liked
          ? library.byId(game.id)?.upNextAt != null
          : _queue.contains(game.id);
    }
    return swipe.liked
        ? library.byId(swipe.addedId!)?.status == GameStatus.novo
        : !library.contains(rawgId: catalog!.id, name: catalog.name);
  }

  /// Desfaz o último gesto e traz o card de volta.
  Future<void> _goBack() async {
    final library = LibraryScope.read(context);
    final swipe = _lastSwipe(library);
    if (swipe == null) return;
    final game = swipe.item.game;

    unawaited(library.forgetSignal(swipe.signal));
    final saving = switch (swipe) {
      _Swipe(liked: false) => null,
      _Swipe(:final addedId?) => library.remove(addedId),
      _ => library.setUpNext(game!.id, false),
    };
    setState(() {
      _history.remove(swipe);
      _swipes++;
      _comingFrom = swipe.liked ? 1 : -1;
      if (game != null) {
        if (swipe.signal.drawn) _drawn.add(game.id);
        _bringToFront(game.id);
      } else {
        _dismissed.remove(swipe.item.catalog!.id);
      }
    });
    await saving;
  }

  Future<void> _handleSwipe(_DeckItem item, bool liked) async {
    final library = LibraryScope.read(context);
    final client = CatalogScope.of(context);
    final game = item.game;
    final added = liked ? item.catalog?.toGame(status: GameStatus.novo) : null;

    final signal = SwipeSignal(
      gameName: item.title,
      liked: liked,
      source: _mode.name,
      at: DateTime.now(),
      gameId: game?.id,
      rawgId: item.catalog?.id ?? game?.rawgId,
      genre: item.genre,
      tags: item.tags,
      group: game == null ? null : DeckGroup.of(game)?.name,
      score: _recommender.scoreOf(
        game == null
            ? GameTraits.ofCatalog(item.catalog!)
            : GameTraits.ofGame(game),
      ),
      drawn: _drawn.remove(game?.id),
    );
    unawaited(library.recordSignal(signal));
    _history.add(_Swipe(item, _mode, signal, addedId: added?.id));
    _comingFrom = null;

    if (game != null) {
      final saving = liked ? library.setUpNext(game.id, true) : null;
      setState(() {
        _swipes++;
        // O curtido também conta como visto: se sair de Próximos, volta para o
        // fim da fila.
        _seen
          ..remove(game.id)
          ..add(game.id);
        _rankQueue();
      });
      await saving;
      return;
    }

    final catalog = item.catalog!;
    setState(() {
      _swipes++;
      _dismissed.add(catalog.id);
    });
    _maybeLoadMore(library);
    if (added == null) return;

    await library.add(added);
    unawaited(_fillDetails(client, library, added.id, catalog));
    if (mounted) await _showMatch(item, added.id);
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
    if (_mode != PickMode.novos || _suggestionsExhausted) return;
    if (_suggestionDeck(library).length < _visibleCards) _loadSuggestions();
  }

  Future<void> _play(Game game) async {
    if (!await startPlaying(context, game)) return;
    if (mounted) await _showMatch(_DeckItem.fromGame(game, why: ''), game.id);
  }

  Future<void> _showMatch(_DeckItem item, String gameId) async {
    final open = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xE60A0A0E),
      pageBuilder: (context, _, _) => _MatchView(item: item),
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
    final upNext = library.upNext;
    final deck = switch (_mode) {
      PickMode.fila => _queueDeck(library),
      PickMode.novos => _suggestionDeck(library),
      PickMode.proximos => const <_DeckItem>[],
    };
    final current = deck.isEmpty ? null : deck.first;
    final canGoBack = _lastSwipe(library) != null;
    // O que é da biblioteca não vale para os jogos do RAWG.
    final activeFilters = switch (_mode) {
      PickMode.fila => _filter.labels,
      PickMode.novos => _filter.catalogLabels,
      PickMode.proximos => const <String>[],
    };
    final last = _recommender.varyingFrom;
    final subtitle = switch (_mode) {
      PickMode.proximos => 'Os que você escolheu jogar',
      _ when activeFilters.isNotEmpty => activeFilters.join(' · '),
      _ when last != null => 'Variando de ${last.name}',
      _ => 'O que jogar agora?',
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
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
                                'Escolher',
                                style: AppText.pageTitle,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(subtitle, style: AppText.subtitle),
                          ],
                        ),
                      ),
                      if (_mode == PickMode.fila) ...[
                        RoundIconButton(
                          icon: Icons.casino_outlined,
                          tooltip: 'Sortear um jogo',
                          onPressed: _queue.length > 1 ? _drawRandom : null,
                          iconSize: 24,
                          background: Colors.transparent,
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (_mode != PickMode.proximos)
                        RoundIconButton(
                          icon: Icons.tune_rounded,
                          tooltip: activeFilters.isEmpty
                              ? 'Filtros'
                              : 'Filtros, ${activeFilters.length} em uso',
                          onPressed: _chooseFilter,
                          iconSize: 24,
                          background: activeFilters.isEmpty
                              ? Colors.transparent
                              : AppColors.accentContainer,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextTabs<PickMode>(
                value: _mode,
                onChanged: _setMode,
                options: [
                  for (final mode in PickMode.values)
                    (
                      mode,
                      mode.label,
                      mode == PickMode.proximos && upNext.isNotEmpty
                          ? upNext.length
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _mode == PickMode.proximos
                  ? UpNextList(games: upNext, onPlay: _play)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: current == null ? _buildEmpty() : _buildDeck(deck),
                    ),
            ),
            // Sem cards, o Voltar ainda serve para quem passou o último.
            if (current != null || canGoBack)
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 16),
                child: _ActionRow(
                  likeLabel: _mode.likeLabel,
                  likeIcon: _mode.likeIcon,
                  onBack: canGoBack ? _goBack : null,
                  onSkip: () => _cardKey.currentState?.swipe(false),
                  onDetails: current == null
                      ? null
                      : () => _openDetails(current),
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
        for (final (index, item) in [next2, next1].indexed)
          if (item != null)
            Positioned.fill(
              bottom: 24,
              child: _BackCard(
                // Com a chave, o card que passa do fundo para o meio continua
                // com a capa que já carregou.
                key: ValueKey('back-${item.key}'),
                item: item,
                depth: 2 - index,
                progress: _dragProgress,
              ),
            ),
        Positioned.fill(
          bottom: 24,
          child: SwipeCard(
            key: _cardKey,
            likeLabel: _mode.likeLabel,
            progress: _dragProgress,
            comingFrom: _comingFrom,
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

  String _emptyQueueMessage(LibraryController library) {
    if (_filter.labels.isEmpty) {
      return 'Jogos em Novo, em Continuar e os sem fim aparecem aqui para você decidir o que jogar.';
    }
    final undated = _filter.countUndated(library.games);
    if (undated > 0) {
      return undated == 1
          ? '1 jogo não tem registro da última vez. Ele aparece em “Qualquer”.'
          : '$undated jogos não têm registro da última vez. Eles aparecem em “Qualquer”.';
    }
    return 'Nenhum jogo da sua biblioteca combina com eles.';
  }

  Widget _buildEmpty() {
    final configured = CatalogScope.of(context).isConfigured;
    if (_mode == PickMode.fila) {
      final filtered = _filter.labels.isNotEmpty;
      return Center(
        child: SingleChildScrollView(
          child: EmptyMessage(
            icon: Icons.inbox_outlined,
            title: filtered ? 'Nada com esses filtros' : 'Nada para escolher',
            message: _emptyQueueMessage(LibraryScope.read(context)),
            action: filtered || configured
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => filtered
                        ? _applyFilter(const PickFilter())
                        : _setMode(PickMode.novos),
                    child: Text(
                      filtered ? 'Limpar filtros' : 'Ver jogos novos',
                    ),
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
              : Icons.videogame_asset_outlined,
          title: _suggestionsError != null
              ? 'Não deu para carregar'
              : 'Acabaram as sugestões',
          message:
              _suggestionsError ?? 'Volte mais tarde ou troque os filtros.',
          action: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            // Depois de um erro, continua da página em que parou.
            onPressed: () {
              if (_suggestionsExhausted) _resetSuggestions();
              _loadSuggestions();
            },
            child: const Text('Tentar de novo'),
          ),
        ),
      ),
    );
  }
}

/// Um dos cards de trás. Ele já é o card do próximo jogo, menor e mais escuro,
/// e avança para o lugar do da frente conforme o arrasto.
class _BackCard extends StatelessWidget {
  const _BackCard({
    super.key,
    required this.item,
    required this.depth,
    required this.progress,
  });

  final _DeckItem item;

  /// 1 é o logo atrás da frente; 2, o seguinte.
  final int depth;
  final ValueListenable<double> progress;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ValueListenableBuilder(
        valueListenable: progress,
        child: _DeckCard(item: item),
        builder: (context, progress, card) {
          final distance = depth - progress;
          return Transform.translate(
            offset: Offset(0, 12 * distance),
            child: Transform.scale(
              scale: 1 - 0.07 * distance,
              alignment: Alignment.bottomCenter,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(
                    alpha: 0.35 * distance,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: card,
              ),
            ),
          );
        },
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
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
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
              // O texto nunca passa da altura do card: com fonte muito grande em
              // tela baixa ele é cortado no fim, sem estourar.
              Container(
                color: AppColors.surface,
                constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.why,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Leitor de tela anuncia o jogo novo quando o card troca.
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.displayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 32,
                            height: 1.05,
                          ),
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
                        const SizedBox(height: 2),
                        Text(
                          item.tags.take(3).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.likeLabel,
    required this.likeIcon,
    required this.onBack,
    required this.onSkip,
    required this.onDetails,
    required this.onLike,
  });

  final String likeLabel;
  final IconData likeIcon;

  /// Nulo quando não há gesto para desfazer.
  final VoidCallback? onBack;
  final VoidCallback onSkip;

  /// Nulo quando não há card na frente: aí só o Voltar aparece.
  final VoidCallback? onDetails;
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

    /// Os das pontas são menores, mas ficam centrados com os do gesto.
    Widget small(Widget button, String label) =>
        labeled(SizedBox(height: 64, child: Center(child: button)), label);

    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 24,
      children: [
        small(
          RoundIconButton(
            icon: Icons.undo_rounded,
            tooltip: 'Voltar ao card anterior',
            onPressed: onBack,
            size: 52,
            background: AppColors.surface,
          ),
          'Voltar',
        ),
        if (onDetails != null) ...[
          labeled(
            RoundIconButton(
              icon: Icons.close_rounded,
              iconSize: 28,
              tooltip: 'Pular',
              onPressed: onSkip,
              size: 64,
              background: AppColors.surface,
            ),
            'Pular',
          ),
          labeled(
            Semantics(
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
            likeLabel,
            strong: true,
          ),
          small(
            RoundIconButton(
              icon: Icons.info_outline_rounded,
              tooltip: 'Ver detalhes do jogo',
              onPressed: onDetails,
              size: 52,
              background: AppColors.surface,
            ),
            'Detalhes',
          ),
        ],
      ],
    );
    // Com fonte muito grande em tela estreita, encolhe em vez de estourar.
    return FittedBox(fit: BoxFit.scaleDown, child: row);
  }
}

class _MatchView extends StatelessWidget {
  const _MatchView({required this.item});

  final _DeckItem item;

  @override
  Widget build(BuildContext context) {
    final text = item.game == null
        ? '${item.title} entrou na sua biblioteca como Novo.'
        : '${item.title} foi para Jogando.';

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
                    radius: 10,
                    monoSize: 52,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  item.game != null ? 'Bora jogar!' : 'Boa escolha!',
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 38,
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
                        child: const Text('Ver mais jogos'),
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

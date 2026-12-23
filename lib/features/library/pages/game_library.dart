import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/library/data/library_view_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/library_filter.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/active_filters.dart';
import 'package:nexplay/features/library/widgets/game_card.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';
import 'package:nexplay/features/library/widgets/library_filter_sheet.dart';

/// A biblioteca, com busca, abas de status, filtros e ordem.
class GameLibrary extends StatefulWidget {
  const GameLibrary({super.key, this.asList = false});

  /// Em vez da grade de capas, uma lista que começa pelas maiores notas. É uma
  /// tela à parte, aberta pelo menu lateral: o que se escolhe nela não muda a
  /// aba Biblioteca.
  final bool asList;

  @override
  State<GameLibrary> createState() => _GameLibraryState();
}

class _GameLibraryState extends State<GameLibrary> {
  final _searchController = TextEditingController();

  /// Tirar os acentos de centenas de jogos a cada letra digitada é lento, então
  /// guardamos o texto pronto. Ele some junto com o jogo: ao editar, o jogo é
  /// outro objeto e o texto é refeito.
  final _searchTexts = Expando<String>();

  /// A aba que a pessoa escolheu. A que aparece é a [_visibleStatus].
  GameStatus? _status;
  String _query = '';
  LibraryFilter _filter = const LibraryFilter();
  late LibrarySort _sort = widget.asList
      ? LibrarySort.nota
      : LibrarySort.recentes;

  @override
  void initState() {
    super.initState();
    if (widget.asList) return;
    final saved = LibraryViewScope.read(context)?.load();
    if (saved == null) return;
    _sort = saved.sort;
    _filter = saved.filter;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Roda ao abrir a tela e sempre que a biblioteca muda.
    if (_filter.isEmpty) return;
    final games = LibraryScope.of(context).games;
    final kept = _filter.keepOnly(LibraryFilterOptions.from(games));
    if (kept.count == _filter.count) return;
    _filter = kept;
    _saveView();
  }

  void _saveView() {
    if (widget.asList) return;
    LibraryViewScope.read(context)?.save((sort: _sort, filter: _filter));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Jogos que atendem à busca e ao [filter], de qualquer status.
  List<Game> _matchingGames(List<Game> all, LibraryFilter filter) {
    final query = withoutAccents(_query.trim());
    return all.where((g) {
      if (!filter.matches(g)) return false;
      if (query.isEmpty) return true;
      return _searchTextOf(g).contains(query);
    }).toList();
  }

  /// Nome, gênero e tags sem acento, um por linha.
  String _searchTextOf(Game game) => _searchTexts[game] ??= withoutAccents(
    [game.name, ?game.genre, ...game.tags].join('\n'),
  );

  /// A aba mostrada. Quando a busca só acha jogos em outras abas, mostra
  /// "Todos" em vez de uma lista vazia; ao limpar a busca, volta sozinha.
  GameStatus? _visibleStatus(List<Game> matching) {
    final found = matching.any((g) => g.status == _status);
    final elsewhere = _query.trim().isNotEmpty && matching.isNotEmpty;
    return !found && elsewhere ? null : _status;
  }

  List<Game> _withStatus(List<Game> matching) {
    final status = _visibleStatus(matching);
    return status == null
        ? matching
        : matching.where((g) => g.status == status).toList();
  }

  void _sortGames(List<Game> list) {
    switch (_sort) {
      case LibrarySort.recentes:
        list.sort((a, b) => b.latestAt.compareTo(a.latestAt));
      case LibrarySort.nome:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case LibrarySort.nota:
        list.sort((a, b) {
          final byRating = (b.hasRating ? b.rating! : 0).compareTo(
            a.hasRating ? a.rating! : 0,
          );
          return byRating != 0
              ? byRating
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    }
  }

  void _setFilter(LibraryFilter filter) {
    setState(() => _filter = filter);
    _saveView();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _openFilters() {
    // Sem isto o teclado da busca voltaria ao fechar a folha.
    FocusScope.of(context).unfocus();
    final games = LibraryScope.read(context).games;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: LibraryFilterSheet(
          options: LibraryFilterOptions.from(games),
          initialFilter: _filter,
          countFor: (filter) =>
              _withStatus(_matchingGames(games, filter)).length,
          onChanged: _setFilter,
        ),
      ),
    );
  }

  void _openGame(Game game) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => GameDetailPage(gameId: game.id)),
    );
  }

  Future<void> _chooseSort() async {
    final picked = await showModalBottomSheet<LibrarySort>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: SectionLabel('Ordenar por'),
            ),
            for (final option in LibrarySort.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(
                  option.label,
                  style: const TextStyle(fontSize: 15.5),
                ),
                trailing: option == _sort
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppColors.accentSoft,
                      )
                    : null,
                selected: option == _sort,
                onTap: () => Navigator.of(context).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    _saveView();
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final all = library.games;
    final matching = _matchingGames(all, _filter);
    final games = [..._withStatus(matching)];
    _sortGames(games);

    return Scaffold(
      floatingActionButton: widget.asList
          ? null
          : FloatingActionButton(
              onPressed: () => openAddGame(context),
              tooltip: 'Adicionar',
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(all.length, matching)),
            if (all.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: EmptyMessage(
                    icon: Icons.sports_esports_outlined,
                    title: 'Sua biblioteca está vazia',
                    message: 'Adicione os jogos que você tem, está jogando ou quer jogar.',
                    action: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: () => openAddGame(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Adicionar primeiro jogo'),
                    ),
                  ),
                ),
              )
            else if (games.isEmpty)
              SliverToBoxAdapter(child: _buildNoResults())
            else if (widget.asList)
              ..._buildList(games)
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 140,
                    mainAxisSpacing: 20,
                    crossAxisSpacing: 12,
                    mainAxisExtent: gameCardHeight(context),
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => GameCard(
                      game: games[index],
                      onTap: () => _openGame(games[index]),
                    ),
                    childCount: games.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// As linhas. Na ordem das notas, os sem nota ficam separados no fim.
  List<Widget> _buildList(List<Game> games) {
    final rated = _sort == LibrarySort.nota
        ? games.where((g) => g.hasRating).length
        : games.length;
    return [
      _buildTiles(games.sublist(0, rated)),
      if (rated < games.length) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, rated == 0 ? 0 : 24, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Sem nota'),
                if (rated == 0) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'Dê uma nota na tela de um jogo finalizado e ele vem para o topo.',
                    style: AppText.subtitle,
                  ),
                ],
              ],
            ),
          ),
        ),
        _buildTiles(games.sublist(rated)),
      ],
      SliverToBoxAdapter(
        child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
      ),
    ];
  }

  Widget _buildTiles(List<Game> games) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    sliver: SliverList.builder(
      itemCount: games.length,
      itemBuilder: (_, index) {
        final game = games[index];
        return GameTile(
          game: game,
          details: [game.genre, game.releaseYear?.toString()],
          onTap: () => _openGame(game),
          trailing: game.hasRating ? _Rating(game.rating!) : null,
        );
      },
    ),
  );

  /// Diz por que a lista está vazia e oferece desfazer.
  Widget _buildNoResults() {
    final hasSearch = _query.trim().isNotEmpty;
    final hasFilter = !_filter.isEmpty;
    final status = _status;
    final none = status == null
        ? 'Nenhum jogo'
        : 'Nenhum jogo em ${status.label}';
    final (message, clearLabel) = switch ((hasSearch, hasFilter)) {
      (true, true) => (
        '$none combina com a busca e os filtros.',
        'Limpar busca e filtros',
      ),
      (true, false) => ('$none combina com a busca.', 'Limpar busca'),
      (false, true) => ('$none combina com os filtros.', 'Limpar filtros'),
      (false, false) => ('$none ainda.', null),
    };
    return EmptyMessage(
      icon: Icons.search_off_rounded,
      title: 'Nada por aqui',
      message: message,
      action: clearLabel == null
          ? null
          : TextButton(
              onPressed: () {
                _clearSearch();
                _setFilter(const LibraryFilter());
              },
              child: Text(clearLabel),
            ),
    );
  }

  /// [matching] são os jogos que passaram pela busca e pelos filtros: as abas
  /// contam só eles, para bater com a lista.
  Widget _buildHeader(int total, List<Game> matching) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                if (widget.asList) ...[
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Voltar',
                    onPressed: () => Navigator.of(context).maybePop(),
                    background: Colors.transparent,
                    iconSize: 24,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          widget.asList ? 'Lista' : 'Biblioteca',
                          style: AppText.pageTitle,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.asList
                            ? _sort.label
                            : total == 1
                            ? '1 jogo na sua coleção'
                            : '$total jogos na sua coleção',
                        style: AppText.subtitle,
                      ),
                    ],
                  ),
                ),
                RoundIconButton(
                  icon: Icons.sort_rounded,
                  tooltip: 'Ordenar',
                  onPressed: total == 0 ? null : _chooseSort,
                  background: Colors.transparent,
                  iconSize: 24,
                ),
                if (!widget.asList)
                  RoundIconButton(
                    icon: Icons.menu_rounded,
                    tooltip: 'Menu',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    background: Colors.transparent,
                    iconSize: 24,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    hint: 'Buscar na biblioteca',
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                const SizedBox(width: 8),
                _FilterButton(
                  activeCount: _filter.count,
                  onPressed: total == 0 ? null : _openFilters,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextTabs<GameStatus?>(
            value: _visibleStatus(matching),
            onChanged: (status) => setState(() => _status = status),
            options: [
              (null, 'Todos', matching.length),
              for (final status in GameStatus.values)
                (
                  status,
                  status.label,
                  matching.where((g) => g.status == status).length,
                ),
            ],
          ),
          if (!_filter.isEmpty) ...[
            const SizedBox(height: 8),
            ActiveFilters(filter: _filter, onChanged: _setFilter),
          ],
        ],
      ),
    );
  }
}

/// Estrela e nota no fim da linha.
class _Rating extends StatelessWidget {
  const _Rating(this.rating);

  final int rating;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Nota $rating de 5',
      excludeSemantics: true,
      child: Row(
        children: [
          Text(
            '$rating',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 3),
          const Icon(Icons.star_rounded, size: 18, color: AppColors.star),
        ],
      ),
    );
  }
}

/// Botão que abre os filtros, com um ponto quando há algum ligado.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.activeCount, required this.onPressed});

  final int activeCount;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RoundIconButton(
          icon: Icons.tune_rounded,
          tooltip: switch (activeCount) {
            0 => 'Filtrar',
            1 => 'Filtrar, 1 filtro ligado',
            _ => 'Filtrar, $activeCount filtros ligados',
          },
          onPressed: onPressed,
          background: Colors.transparent,
          iconSize: 24,
        ),
        if (activeCount > 0)
          const Positioned(
            top: 8,
            right: 8,
            child: IgnorePointer(child: Dot(AppColors.accent)),
          ),
      ],
    );
  }
}

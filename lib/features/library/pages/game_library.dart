import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/game_card.dart';

enum LibrarySort {
  recentes('Adicionados recentemente'),
  nome('Nome (A a Z)'),
  nota('Maior nota');

  const LibrarySort(this.label);

  final String label;
}

class GameLibrary extends StatefulWidget {
  const new({super.key});

  @override
  State<GameLibrary> createState() => _GameLibraryState();
}

class _GameLibraryState extends State<GameLibrary> {
  final _searchController = TextEditingController();
  GameStatus? _filter;
  String _query = '';
  LibrarySort _sort = LibrarySort.recentes;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Game> _visibleGames(List<Game> all) {
    final query = _query.trim().toLowerCase();
    final list = all.where((g) {
      if (_filter != null && g.status != _filter) return false;
      if (query.isEmpty) return true;
      return g.name.toLowerCase().contains(query) ||
          (g.genre?.toLowerCase().contains(query) ?? false) ||
          g.tags.any((t) => t.toLowerCase().contains(query));
    }).toList();

    switch (_sort) {
      case LibrarySort.recentes:
        list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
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
    return list;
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
    if (picked != null) setState(() => _sort = picked);
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final all = library.games;
    final games = _visibleGames(all);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openAddGame(context),
        icon: const Icon(Icons.add_rounded, size: 24),
        label: const Text('Adicionar'),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(library, all.length)),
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
              const SliverToBoxAdapter(
                child: EmptyMessage(
                  icon: Icons.search_off_rounded,
                  title: 'Nada por aqui',
                  message:
                      'Nenhum jogo combina com a busca ou o filtro escolhido.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 20,
                    crossAxisSpacing: 14,
                    mainAxisExtent: gameCardHeight,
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

  Widget _buildHeader(LibraryController library, int total) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: const Text(
                          'Biblioteca',
                          style: AppText.pageTitle,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        total == 1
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
                  background: AppColors.surface,
                  borderColor: AppColors.border,
                  radius: 14,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Buscar na biblioteca',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textFaint,
                  size: 20,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpar busca',
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Todos',
                  count: total,
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                for (final status in GameStatus.values) ...[
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: status.label,
                    count: library.countByStatus(status),
                    dotColor: status.color,
                    selected: _filter == status,
                    onTap: () => setState(() => _filter = status),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.textSoft;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.accent : AppColors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppColors.accent : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Dot(selected ? AppColors.onAccent : dotColor!),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: 0.72),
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

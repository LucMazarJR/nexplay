import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/state/catalog_feed.dart';
import 'package:nexplay/features/catalog/widgets/catalog_card.dart';
import 'package:nexplay/features/catalog/widgets/catalog_filter_widgets.dart';

/// "Ver tudo" de uma fileira: grade com rolagem infinita e filtros.
class CatalogGridPage extends StatefulWidget {
  const CatalogGridPage({super.key, required this.title, required this.feed});

  final String title;

  /// O mesmo da fileira, para continuar de onde ela parou.
  final CatalogFeed feed;

  @override
  State<CatalogGridPage> createState() => _CatalogGridPageState();
}

class _CatalogGridPageState extends State<CatalogGridPage> {
  late CatalogFeed _feed = widget.feed;

  CatalogFilters get _initial => widget.feed.filters;

  Future<void> _chooseFilters() async {
    final picked = await showCatalogFilters(
      context,
      _feed.filters,
      initial: _initial,
    );
    if (picked != null && mounted) _applyFilters(picked);
  }

  /// Cada filtro tem o seu feed, então uma resposta atrasada do filtro
  /// anterior nunca aparece aqui.
  void _applyFilters(CatalogFilters filters) {
    if (filters == _feed.filters) return;
    setState(() {
      _feed = filters == _initial
          ? widget.feed
          : CatalogFeed(CatalogScope.of(context), filters);
    });
    if (_feed.games.isEmpty) _feed.loadMore();
  }

  /// Pede mais jogos quando falta pouco para o fim da lista.
  bool _loadNearEnd(ScrollMetrics metrics) {
    if (metrics.extentAfter < 600) _feed.loadMore();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _feed.filters != _initial;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          widget.title,
          style: AppText.pageTitle.copyWith(fontSize: 22),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: CatalogFilterButton(
              active: filtered,
              onPressed: _chooseFilters,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (filtered)
            ActiveFiltersBar(
              filters: _feed.filters,
              onClear: () => _applyFilters(_initial),
            ),
          Expanded(
            child: ListenableBuilder(
              listenable: _feed,
              builder: (context, _) => _buildGames(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGames(BuildContext context) {
    final feed = _feed;
    if (feed.games.isEmpty) return Center(child: _buildEmpty(feed));

    // O primeiro aviso vem da rolagem; o segundo, de quando a lista muda de
    // tamanho (uma tela grande pode não encher só com a primeira página).
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => _loadNearEnd(n.metrics),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _loadNearEnd(n.metrics),
        child: CustomScrollView(
          // Outro filtro, outra lista: volta para o topo.
          key: ObjectKey(feed),
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: RawgCredit(),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 140,
                  mainAxisSpacing: 20,
                  crossAxisSpacing: 12,
                  mainAxisExtent: catalogCardHeight(context),
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, index) => CatalogCard(game: feed.games[index]),
                  childCount: feed.games.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                child: _buildFooter(feed),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fim da lista: carregando mais, erro ou nada.
  Widget? _buildFooter(CatalogFeed feed) {
    if (feed.error != null) {
      return Column(
        children: [
          Text(
            feed.error!,
            textAlign: TextAlign.center,
            style: AppText.subtitle,
          ),
          TextButton(
            onPressed: feed.retry,
            child: const Text('Tentar de novo'),
          ),
        ],
      );
    }
    if (feed.hasMore) return const Center(child: CircularProgressIndicator());
    return null;
  }

  Widget _buildEmpty(CatalogFeed feed) {
    if (feed.error != null) {
      return SingleChildScrollView(
        child: EmptyMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Não deu para carregar',
          message: feed.error!,
          action: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: feed.retry,
            child: const Text('Tentar de novo'),
          ),
        ),
      );
    }
    if (feed.hasMore) return const CircularProgressIndicator();
    return const SingleChildScrollView(
      child: EmptyMessage(
        icon: Icons.search_off_rounded,
        title: 'Nada por aqui',
        message: 'Nenhum jogo combina com esses filtros.',
      ),
    );
  }
}

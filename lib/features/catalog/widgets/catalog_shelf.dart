import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/catalog/pages/catalog_grid_page.dart';
import 'package:nexplay/features/catalog/state/catalog_feed.dart';
import 'package:nexplay/features/catalog/widgets/catalog_card.dart';

const double _cardWidth = 112;

/// Fileira horizontal de capas ("Em alta", "Lançamentos").
class CatalogShelf extends StatefulWidget {
  const CatalogShelf({
    super.key,
    required this.title,
    required this.feed,
    this.allTitle,
    this.header,
  });

  final String title;
  final CatalogFeed feed;

  /// Título do "Ver tudo", quando não é o mesmo da fileira.
  final String? allTitle;

  /// Fica entre o título e as capas.
  final Widget? header;

  @override
  State<CatalogShelf> createState() => _CatalogShelfState();
}

class _CatalogShelfState extends State<CatalogShelf> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CatalogShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.feed != oldWidget.feed) _load();
  }

  /// O feed vive mais que a fileira: se já carregou, não pede de novo.
  void _load() {
    if (widget.feed.games.isEmpty) widget.feed.loadMore();
  }

  void _openAll() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CatalogGridPage(
          title: widget.allTitle ?? widget.title,
          feed: widget.feed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.feed,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
              child: SectionLabel(
                widget.title,
                trailing: TextButton(
                  onPressed: _openAll,
                  child: Text(
                    'Ver tudo',
                    semanticsLabel: 'Ver tudo em ${widget.title}',
                  ),
                ),
              ),
            ),
            ?widget.header,
            _buildContent(context),
          ],
        );
      },
    );
  }

  Widget _buildContent(BuildContext context) {
    final feed = widget.feed;
    if (feed.games.isEmpty && feed.error != null) {
      return Padding(
        padding: const EdgeInsets.only(left: 20, right: 8),
        child: Row(
          children: [
            Expanded(child: Text(feed.error!, style: AppText.subtitle)),
            TextButton(
              onPressed: feed.retry,
              child: const Text('Tentar de novo'),
            ),
          ],
        ),
      );
    }
    if (feed.games.isEmpty && !feed.hasMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text('Nada novo por aqui no momento.', style: AppText.subtitle),
      );
    }

    final loading = feed.games.isEmpty;
    return SizedBox(
      height: catalogCardHeight(context),
      child: ListView.separated(
        // Outra lista começa do começo.
        key: ObjectKey(feed),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: loading ? 4 : feed.games.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, index) => SizedBox(
          width: _cardWidth,
          child: loading
              ? const _Placeholder()
              : CatalogCard(game: feed.games[index]),
        ),
      ),
    );
  }
}

/// Espaço da capa enquanto a fileira carrega.
class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        height: 150,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Mostra os detalhes de um jogo do RAWG e deixa adicionar à biblioteca.
Future<void> showCatalogPreview(BuildContext context, CatalogGame game) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scrollController) =>
          _CatalogPreview(game: game, scrollController: scrollController),
    ),
  );
}

class _CatalogPreview extends StatefulWidget {
  const _CatalogPreview({required this.game, required this.scrollController});

  final CatalogGame game;
  final ScrollController scrollController;

  @override
  State<_CatalogPreview> createState() => _CatalogPreviewState();
}

class _CatalogPreviewState extends State<_CatalogPreview> {
  /// Começa com o que veio da lista e ganha a descrição quando ela chega.
  late CatalogGame _game = widget.game;
  bool _loadingDetails = true;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final full = await withDetails(CatalogScope.of(context), widget.game);
    if (!mounted) return;
    setState(() {
      _game = full;
      _loadingDetails = false;
    });
  }

  Future<void> _add() async {
    setState(() => _adding = true);
    await addCatalogGame(context, _game);
    if (mounted) setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final inLibrary = LibraryScope.of(context)
        .contains(rawgId: game.id, name: game.name);

    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              height: 128,
              child: CoverArt(
                title: game.name,
                imageUrl: game.imageUrl,
                radius: 10,
                monoSize: 36,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.name,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      height: 1.15,
                    ),
                  ),
                  if (game.meta.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(game.meta, style: AppText.subtitle),
                  ],
                  if (game.platforms.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      game.platforms.join(' · '),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                  if (game.playtime != null && game.playtime! > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Cerca de ${game.playtime} h para jogar',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (game.tags.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in game.tags) TagPill(tag)],
          ),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: inLibrary || _adding ? null : _add,
          icon: _adding
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                )
              : Icon(
                  inLibrary ? Icons.check_rounded : Icons.add_rounded,
                  size: 22,
                ),
          label: Text(
            inLibrary ? 'Já está na biblioteca' : 'Adicionar à biblioteca',
          ),
        ),
        const SizedBox(height: 24),
        const SectionLabel('Sobre', trailing: RawgCredit()),
        const SizedBox(height: 10),
        if (_loadingDetails)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          Text(
            game.description ?? 'Sem descrição disponível.',
            style: AppText.body,
          ),
      ],
    );
  }
}

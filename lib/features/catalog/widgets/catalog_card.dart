import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/widgets/catalog_preview_sheet.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Altura do card: capa + textos, que crescem com a fonte do sistema.
double catalogCardHeight(BuildContext context) =>
    150 + 8 + MediaQuery.textScalerOf(context).scale(40);

/// Card de um jogo do RAWG, no mesmo formato da grade da biblioteca.
class CatalogCard extends StatelessWidget {
  const CatalogCard({super.key, required this.game});

  final CatalogGame game;

  @override
  Widget build(BuildContext context) {
    final inLibrary = LibraryScope.of(context)
        .contains(rawgId: game.id, name: game.name);

    return Stack(
      children: [
        Positioned.fill(child: _buildCard(context, inLibrary)),
        if (!inLibrary)
          Positioned(top: 0, right: 0, child: _AddButton(game: game)),
      ],
    );
  }

  Widget _buildCard(BuildContext context, bool inLibrary) {
    return Semantics(
      button: true,
      label: inLibrary ? '${game.name}, na biblioteca' : game.name,
      onTap: () => showCatalogPreview(context, game),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => showCatalogPreview(context, game),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CoverArt(
                title: game.name,
                imageUrl: game.imageUrl,
                radius: 12,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              game.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                if (inLibrary) ...[
                  const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    inLibrary ? 'Na biblioteca' : game.genre ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Adiciona direto, sem abrir os detalhes.
class _AddButton extends StatefulWidget {
  const _AddButton({required this.game});

  final CatalogGame game;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _adding = false;

  Future<void> _add() async {
    if (_adding) return;
    setState(() => _adding = true);
    final library = LibraryScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final added = await addCatalogGame(context, widget.game);
    if (mounted) setState(() => _adding = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${added.name} entrou na biblioteca como Novo.'),
          persist: false,
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => library.remove(added.id),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    // O círculo é pequeno para não cobrir a capa, mas a área de toque não.
    return Semantics(
      button: true,
      child: Tooltip(
        message: 'Adicionar ${widget.game.name}',
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: _add,
            radius: 24,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xB30F1014),
                    shape: BoxShape.circle,
                  ),
                  child: _adding
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_rounded, size: 20),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

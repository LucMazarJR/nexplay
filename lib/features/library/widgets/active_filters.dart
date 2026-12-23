import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/features/library/models/library_filter.dart';
import 'package:nexplay/features/library/widgets/library_filter_sheet.dart';

/// Linha com os filtros ligados. Tocar em um deles o remove.
class ActiveFilters extends StatelessWidget {
  const ActiveFilters({
    super.key,
    required this.filter,
    required this.onChanged,
  });

  final LibraryFilter filter;
  final ValueChanged<LibraryFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        spacing: 8,
        children: [
          if (filter.owned case final owned?)
            _chip(owned ? 'Já tenho' : 'Não tenho', filter.withOwned(null)),
          if (filter.fromRawg case final fromRawg?)
            _chip(
              fromRawg ? 'Da RAWG' : 'Só locais',
              filter.withFromRawg(null),
            ),
          if (filter.endless) _chip('Sem fim', filter.withEndless(false)),
          for (final store in filter.stores)
            _chip(store, filter.toggleStore(store)),
          for (final platform in filter.platforms)
            _chip(platform, filter.togglePlatform(platform)),
          for (final genre in filter.genres)
            _chip(genreFilterLabel(genre), filter.toggleGenre(genre)),
          for (final tag in filter.tags) _chip(tag, filter.toggleTag(tag)),
          if (filter.count > 1)
            TextButton(
              onPressed: () => onChanged(const LibraryFilter()),
              child: const Text('Limpar'),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, LibraryFilter without) {
    void remove() => onChanged(without);
    return Semantics(
      button: true,
      label: 'Remover filtro $label',
      excludeSemantics: true,
      onTap: remove,
      // A área de toque tem 44 de altura; o fundo é menor, para pesar menos.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: remove,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                spacing: 6,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSoft,
                    ),
                  ),
                  const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

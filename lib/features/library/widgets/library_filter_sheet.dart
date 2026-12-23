import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/widgets/filters.dart';
import 'package:nexplay/features/library/models/library_filter.dart';

/// Nome de um gênero no filtro (`null` são os jogos sem gênero).
String genreFilterLabel(String? genre) => genre ?? 'Sem gênero';

/// Folha com os filtros da Biblioteca. Cada toque já vale para a lista que
/// está atrás; o botão só fecha a folha.
class LibraryFilterSheet extends StatefulWidget {
  const LibraryFilterSheet({
    super.key,
    required this.options,
    required this.initialFilter,
    required this.countFor,
    required this.onChanged,
  });

  final LibraryFilterOptions options;
  final LibraryFilter initialFilter;

  /// Quantos jogos a lista mostra com um filtro.
  final int Function(LibraryFilter filter) countFor;
  final ValueChanged<LibraryFilter> onChanged;

  @override
  State<LibraryFilterSheet> createState() => _LibraryFilterSheetState();
}

class _LibraryFilterSheetState extends State<LibraryFilterSheet> {
  late LibraryFilter _filter = widget.initialFilter;

  void _change(LibraryFilter filter) {
    setState(() => _filter = filter);
    widget.onChanged(filter);
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final count = widget.countFor(_filter);

    return FilterSheetLayout(
      onClear: _filter.isEmpty ? null : () => _change(const LibraryFilter()),
      action: FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(switch (count) {
          0 => 'Nenhum jogo',
          1 => 'Ver 1 jogo',
          _ => 'Ver $count jogos',
        }),
      ),
      children: [
        FilterSegments<bool?>(
          title: 'Você já tem?',
          options: const [
            (null, 'Tanto faz'),
            (true, 'Já tenho'),
            (false, 'Não tenho'),
          ],
          selected: {_filter.owned},
          onTap: (value) => _change(_filter.withOwned(value)),
        ),
        FilterSegments<bool?>(
          title: 'Dados do jogo',
          options: const [
            (null, 'Tanto faz'),
            (true, 'Da RAWG'),
            (false, 'Só locais'),
          ],
          selected: {_filter.fromRawg},
          onTap: (value) => _change(_filter.withFromRawg(value)),
        ),
        if (options.stores.isNotEmpty)
          _picker('Onde', options.stores, _filter.stores, _filter.toggleStore),
        if (options.platforms.isNotEmpty)
          _picker(
            'Plataforma',
            options.platforms,
            _filter.platforms,
            _filter.togglePlatform,
          ),
        FilterPicker<String?>(
          title: 'Gênero',
          options: [
            for (final MapEntry(key: genre, value: count)
                in options.genres.entries)
              (genre, genreFilterLabel(genre), count),
          ],
          selected: _filter.genres,
          onTap: (genre) => _change(_filter.toggleGenre(genre)),
        ),
        if (options.tags.isNotEmpty)
          _picker('Tags', options.tags, _filter.tags, _filter.toggleTag),
        if (options.endless > 0)
          FilterSwitch(
            title: 'Só os sem fim',
            value: _filter.endless,
            onChanged: (value) => _change(_filter.withEndless(value)),
          ),
      ],
    );
  }

  Widget _picker(
    String title,
    Map<String, int> options,
    Set<String> selected,
    LibraryFilter Function(String value) toggle,
  ) {
    return FilterPicker<String>(
      title: title,
      options: [
        for (final MapEntry(key: value, value: count) in options.entries)
          (value, value, count),
      ],
      selected: selected,
      onTap: (value) => _change(toggle(value)),
    );
  }
}

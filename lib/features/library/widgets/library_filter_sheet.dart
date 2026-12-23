import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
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
  static const _firstTags = 12;

  late LibraryFilter _filter = widget.initialFilter;
  bool _showAllTags = false;

  void _change(LibraryFilter filter) {
    setState(() => _filter = filter);
    widget.onChanged(filter);
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final count = widget.countFor(_filter);

    // As tags mais usadas e, para não sumirem, as que já estão escolhidas.
    final tags = [
      for (final (index, tag) in options.tags.keys.indexed)
        if (_showAllTags || index < _firstTags || _filter.tags.contains(tag))
          tag,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                const Expanded(child: SectionLabel('Filtros')),
                if (!_filter.isEmpty)
                  TextButton(
                    onPressed: () => _change(const LibraryFilter()),
                    child: const Text('Limpar tudo'),
                  ),
              ],
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (options.platforms.isNotEmpty)
                  _Group(
                    title: 'Plataforma',
                    children: [
                      for (final MapEntry(key: platform, value: count)
                          in options.platforms.entries)
                        _Option(
                          label: platform,
                          count: count,
                          selected: _filter.platforms.contains(platform),
                          onTap: () =>
                              _change(_filter.togglePlatform(platform)),
                        ),
                    ],
                  ),
                _Group(
                  title: 'Gênero',
                  children: [
                    for (final MapEntry(key: genre, value: count)
                        in options.genres.entries)
                      _Option(
                        label: genreFilterLabel(genre),
                        count: count,
                        selected: _filter.genres.contains(genre),
                        onTap: () => _change(_filter.toggleGenre(genre)),
                      ),
                  ],
                ),
                if (tags.isNotEmpty)
                  _Group(
                    title: 'Tags',
                    children: [
                      for (final tag in tags)
                        _Option(
                          label: tag,
                          count: options.tags[tag]!,
                          selected: _filter.tags.contains(tag),
                          onTap: () => _change(_filter.toggleTag(tag)),
                        ),
                      if (tags.length < options.tags.length)
                        TextButton(
                          onPressed: () => setState(() => _showAllTags = true),
                          child: Text('Ver todas (${options.tags.length})'),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(switch (count) {
              0 => 'Nenhum jogo',
              1 => 'Ver 1 jogo',
              _ => 'Ver $count jogos',
            }),
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.fieldLabel),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: count == 1 ? '$label, 1 jogo' : '$label, $count jogos',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? AppColors.accentContainer : AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: selected
                          ? AppColors.accentText
                          : AppColors.textSoft,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 13,
                    color: selected
                        ? AppColors.accentText
                        : AppColors.textMuted,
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

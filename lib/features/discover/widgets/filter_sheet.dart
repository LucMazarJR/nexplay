import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/widgets/filters.dart';
import 'package:nexplay/features/discover/discover_filter.dart';
import 'package:nexplay/features/library/models/game_options.dart';

/// Folha de filtros dos cards. Fecha devolvendo o [DiscoverFilter] escolhido,
/// ou nada se a pessoa desistir.
class FilterSheet extends StatefulWidget {
  const FilterSheet({
    super.key,
    required this.initial,
    required this.genres,
    required this.forQueue,
    this.lastGame,
  });

  final DiscoverFilter initial;

  /// Gêneros que existem na biblioteca.
  final List<String> genres;

  /// O que entra, última vez e "já tem" só fazem sentido para jogos da
  /// biblioteca.
  final bool forQueue;

  /// O último jogo jogado, para explicar do que o app está variando.
  final String? lastGame;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late Set<DeckGroup> _groups = widget.initial.groups;
  late LastPlayed _lastPlayed = widget.initial.lastPlayed;
  late bool? _owned = widget.initial.owned;
  late String? _platform = widget.initial.platform;
  late String? _genre = widget.initial.genre;
  late bool _vary = widget.initial.vary;

  DiscoverFilter get _filter => DiscoverFilter(
    groups: _groups,
    lastPlayed: _lastPlayed,
    owned: _owned,
    platform: _platform,
    genre: _genre,
    vary: _vary,
  );

  /// Liga ou desliga um grupo. Sem nenhum o baralho ficaria vazio, então o
  /// último ligado não sai.
  void _toggleGroup(DeckGroup group) => setState(() {
    if (!_groups.contains(group)) {
      _groups = {..._groups, group};
    } else if (_groups.length > 1) {
      _groups = _groups.difference({group});
    }
  });

  /// Limpa o que esta folha mostra.
  void _clear() => setState(() {
    _platform = null;
    _genre = null;
    _vary = true;
    if (widget.forQueue) {
      _groups = DiscoverFilter.allGroups;
      _lastPlayed = LastPlayed.qualquer;
      _owned = null;
    }
  });

  @override
  Widget build(BuildContext context) {
    final active = widget.forQueue ? _filter.labels : _filter.catalogLabels;
    final lastGame = widget.lastGame;
    return FilterSheetLayout(
      onClear: active.isEmpty ? null : _clear,
      action: FilledButton(
        onPressed: () => Navigator.of(context).pop(_filter),
        child: const Text('Aplicar'),
      ),
      children: [
        if (widget.forQueue) ...[
          FilterSegments<DeckGroup>(
            title: 'O que entra',
            options: [
              for (final group in DeckGroup.values) (group, group.label),
            ],
            selected: _groups,
            onTap: _toggleGroup,
            exclusive: false,
          ),
          FilterSegments<bool?>(
            title: 'Você já tem?',
            options: const [
              (null, 'Tanto faz'),
              (true, 'Já tenho'),
              (false, 'Não tenho'),
            ],
            selected: {_owned},
            onTap: (value) => setState(() => _owned = value),
          ),
          if (_filter.onlyStarted)
            FilterPicker<LastPlayed>(
              title: 'Última vez que jogou',
              options: [
                for (final option in LastPlayed.values.skip(1))
                  (option, option.label, null),
              ],
              selected: {_lastPlayed},
              // Tocar no que já está escolhido volta para "Qualquer".
              onTap: (value) => setState(
                () => _lastPlayed = value == _lastPlayed
                    ? LastPlayed.qualquer
                    : value,
              ),
              exclusive: true,
            ),
        ],
        FilterPicker<String>(
          title: 'Plataforma',
          options: [
            for (final platform in GameOptions.platforms)
              (platform, platform, null),
          ],
          selected: {?_platform},
          onTap: (value) =>
              setState(() => _platform = value == _platform ? null : value),
          exclusive: true,
        ),
        if (widget.genres.isNotEmpty)
          FilterPicker<String>(
            title: 'Gênero',
            options: [for (final genre in widget.genres) (genre, genre, null)],
            selected: {?_genre},
            onTap: (value) =>
                setState(() => _genre = value == _genre ? null : value),
            exclusive: true,
          ),
        FilterSwitch(
          title: 'Variar do último jogo',
          subtitle: lastGame == null
              ? 'Evita jogos parecidos com o que você acabou de jogar.'
              : 'Evita jogos parecidos com $lastGame.',
          value: _vary,
          onChanged: (value) => setState(() => _vary = value),
        ),
      ],
    );
  }
}

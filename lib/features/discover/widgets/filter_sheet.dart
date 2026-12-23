import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/discover/discover_filter.dart';
import 'package:nexplay/features/library/models/game_options.dart';

/// Folha de filtros do Descobrir. Fecha devolvendo o [DiscoverFilter]
/// escolhido, ou nada se a pessoa desistir.
class FilterSheet extends StatefulWidget {
  const FilterSheet({
    super.key,
    required this.initial,
    required this.genres,
    required this.forQueue,
  });

  final DiscoverFilter initial;

  /// Gêneros que existem na biblioteca.
  final List<String> genres;

  /// Situação e última vez só fazem sentido para jogos da biblioteca.
  final bool forQueue;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late String? _platform = widget.initial.platform;
  late String? _genre = widget.initial.genre;
  late bool _started = widget.initial.started;
  late LastPlayed _lastPlayed = widget.initial.lastPlayed;

  DiscoverFilter get _filter => DiscoverFilter(
    platform: _platform,
    genre: _genre,
    started: _started,
    lastPlayed: _lastPlayed,
  );

  /// Limpa o que esta folha mostra.
  void _clear() => setState(() {
    _platform = null;
    _genre = null;
    if (widget.forQueue) {
      _started = false;
      _lastPlayed = LastPlayed.qualquer;
    }
  });

  @override
  Widget build(BuildContext context) {
    final active = widget.forQueue ? _filter.labels : _filter.catalogLabels;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.forQueue) ...[
                    _Options<bool>(
                      title: 'Situação',
                      options: const [
                        (false, 'Na fila'),
                        (true, 'Já começados'),
                      ],
                      value: _started,
                      onChanged: (value) => setState(() => _started = value),
                    ),
                    if (_started)
                      _Options<LastPlayed>(
                        title: 'Última vez que jogou',
                        options: [
                          for (final option in LastPlayed.values)
                            (option, option.label),
                        ],
                        value: _lastPlayed,
                        onChanged: (value) =>
                            setState(() => _lastPlayed = value),
                      ),
                  ],
                  _Options<String?>(
                    title: 'Plataforma',
                    options: [
                      (null, 'Todas'),
                      for (final platform in GameOptions.platforms)
                        (platform, platform),
                    ],
                    value: _platform,
                    onChanged: (value) => setState(() => _platform = value),
                  ),
                  if (widget.genres.isEmpty) ...[
                    const SectionLabel('Gênero'),
                    const SizedBox(height: 8),
                    const Text(
                      'Nenhum jogo da biblioteca tem gênero ainda.',
                      style: AppText.subtitle,
                    ),
                    const SizedBox(height: 20),
                  ] else
                    _Options<String?>(
                      title: 'Gênero',
                      options: [
                        (null, 'Todos'),
                        for (final genre in widget.genres) (genre, genre),
                      ],
                      value: _genre,
                      onChanged: (value) => setState(() => _genre = value),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Row(
              children: [
                TextButton(
                  onPressed: active.isEmpty ? null : _clear,
                  child: const Text('Limpar'),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_filter),
                    child: const Text('Aplicar'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Um grupo de opções em que só uma fica escolhida.
class _Options<T> extends StatelessWidget {
  const _Options({
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (option, label) in options)
              _Option(
                label: label,
                selected: option == value,
                onTap: () => onChanged(option),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? AppColors.accentContainer : AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            // widthFactor evita que cada opção ocupe a linha inteira.
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: selected ? AppColors.accentText : AppColors.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/filters.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';

/// Abre a folha de filtros. Devolve nulo se a pessoa fechar sem aplicar.
///
/// [initial] são os filtros de quando nada foi mexido: é para eles que o
/// "Limpar" volta.
Future<CatalogFilters?> showCatalogFilters(
  BuildContext context,
  CatalogFilters current, {
  CatalogFilters initial = const CatalogFilters(),
}) {
  return showModalBottomSheet<CatalogFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FilterSheet(current: current, initial: initial),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.current, required this.initial});

  final CatalogFilters current;
  final CatalogFilters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _platform = widget.current.platform;
  late String? _genre = widget.current.genre;
  late ReleasePeriod? _period = widget.current.period;

  CatalogFilters get _filters =>
      CatalogFilters(platform: _platform, genre: _genre, period: _period);

  @override
  Widget build(BuildContext context) {
    return FilterSheetLayout(
      onClear: _filters == widget.initial
          ? null
          : () => Navigator.of(context).pop(widget.initial),
      action: FilledButton(
        onPressed: () => Navigator.of(context).pop(_filters),
        child: const Text('Ver jogos'),
      ),
      children: [
        _picker('Lançamento', _period, {
          for (final period in ReleasePeriod.values) period: period.label,
        }, (value) => _period = value),
        _picker('Gênero', _genre, {
          for (final name in RawgMappings.genres.values) name: name,
        }, (value) => _genre = value),
        _picker('Plataforma', _platform, {
          // No RAWG o Switch fica junto dos outros consoles da Nintendo.
          for (final name in RawgMappings.platformIds.keys)
            if (name != 'Switch') name: name,
        }, (value) => _platform = value),
      ],
    );
  }

  /// Só uma opção vale por vez; tocar nela de novo volta para "Qualquer".
  Widget _picker<T extends Object>(
    String title,
    T? current,
    Map<T, String> options,
    ValueChanged<T?> onChanged,
  ) {
    return FilterPicker<T>(
      title: title,
      options: [
        for (final MapEntry(key: value, value: label) in options.entries)
          (value, label, null),
      ],
      selected: {?current},
      exclusive: true,
      onTap: (value) =>
          setState(() => onChanged(value == current ? null : value)),
    );
  }
}

/// Botão que abre os filtros. Ganha a cor de destaque quando há algum ativo.
class CatalogFilterButton extends StatelessWidget {
  const CatalogFilterButton({
    super.key,
    required this.active,
    required this.onPressed,
  });

  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: active ? 'Filtros (em uso)' : 'Filtros',
      onPressed: onPressed,
      icon: Icon(
        Icons.tune_rounded,
        color: active ? AppColors.accent : AppColors.text,
      ),
    );
  }
}

/// Linha com os filtros em uso e um atalho para tirar todos.
class ActiveFiltersBar extends StatelessWidget {
  const ActiveFiltersBar({
    super.key,
    required this.filters,
    required this.onClear,
  });

  final CatalogFilters filters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              filters.isEmpty ? 'Sem filtros' : filters.summary,
              style: AppText.subtitle,
            ),
          ),
          TextButton(onPressed: onClear, child: const Text('Limpar filtros')),
        ],
      ),
    );
  }
}

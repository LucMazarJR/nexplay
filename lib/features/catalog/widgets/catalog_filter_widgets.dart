import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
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

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Options<String>(
                  title: 'Plataforma',
                  options: {
                    // No RAWG o Switch fica junto dos outros consoles da Nintendo.
                    for (final name in RawgMappings.platformIds.keys)
                      if (name != 'Switch') name: name,
                  },
                  value: _platform,
                  onChanged: (value) => setState(() => _platform = value),
                ),
                _Options<ReleasePeriod>(
                  title: 'Lançamento',
                  options: {
                    for (final period in ReleasePeriod.values)
                      period: period.label,
                  },
                  value: _period,
                  onChanged: (value) => setState(() => _period = value),
                ),
                _Options<String>(
                  title: 'Gênero',
                  options: {
                    for (final name in RawgMappings.genres.values) name: name,
                  },
                  value: _genre,
                  onChanged: (value) => setState(() => _genre = value),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Row(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(widget.initial),
                child: const Text('Limpar'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    CatalogFilters(
                      platform: _platform,
                      genre: _genre,
                      period: _period,
                    ),
                  ),
                  child: const Text('Ver jogos'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Um grupo de opções em que só uma vale por vez. Nulo é "Qualquer".
class _Options<T extends Object> extends StatelessWidget {
  const _Options({
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String title;

  /// Valor de cada opção e o nome mostrado.
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(title),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              _chip(null, 'Qualquer'),
              for (final entry in options.entries)
                _chip(entry.key, entry.value),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(T? option, String label) {
    final selected = option == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onChanged(option),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: selected ? AppColors.accentText : AppColors.textSoft,
      ),
      backgroundColor: AppColors.surfaceHigh,
      selectedColor: AppColors.accentContainer,
      side: BorderSide.none,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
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

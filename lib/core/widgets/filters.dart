import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';

/// Peças das folhas de filtro. Todas as telas usam as mesmas, para os filtros
/// serem iguais no app inteiro.

/// Uma opção: o valor, o nome e em quantos jogos aparece (se souber).
typedef FilterOption<T> = (T value, String label, int? count);

/// Título e "Limpar" em cima, grupos rolando no meio e o botão fixo embaixo.
class FilterSheetLayout extends StatelessWidget {
  const FilterSheetLayout({
    super.key,
    required this.onClear,
    required this.action,
    required this.children,
  });

  /// Nulo quando não há nada para limpar.
  final VoidCallback? onClear;
  final Widget action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Filtros',
                        style: AppText.pageTitle.copyWith(fontSize: 22),
                      ),
                    ),
                  ),
                  if (onClear != null)
                    TextButton(onPressed: onClear, child: const Text('Limpar')),
                ],
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: action,
          ),
        ],
      ),
    );
  }
}

/// Poucas opções lado a lado, todas da mesma largura.
class FilterSegments<T> extends StatelessWidget {
  const FilterSegments({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onTap,
    this.exclusive = true,
  });

  final String title;
  final List<(T, String)> options;
  final Set<T> selected;
  final ValueChanged<T> onTap;

  /// Só uma vale por vez?
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _titleStyle),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              spacing: 4,
              children: [
                for (final (option, label) in options)
                  Expanded(child: _segment(option, label)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(T option, String label) {
    final isSelected = selected.contains(option);
    return _Tappable(
      label: label,
      selected: isSelected,
      exclusive: exclusive,
      color: isSelected ? AppColors.accentContainer : Colors.transparent,
      onTap: () => onTap(option),
      // Com fonte grande o nome encolhe em vez de ser cortado.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: _optionStyle(isSelected)),
      ),
    );
  }
}

/// Muitas opções, fechadas em uma linha que diz o que está escolhido. Ao tocar,
/// abre uma grade alinhada.
class FilterPicker<T> extends StatefulWidget {
  const FilterPicker({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onTap,
    this.exclusive = false,
    this.initiallyOpen = false,
  });

  final String title;
  final List<FilterOption<T>> options;
  final Set<T> selected;
  final ValueChanged<T> onTap;
  final bool exclusive;
  final bool initiallyOpen;

  @override
  State<FilterPicker<T>> createState() => _FilterPickerState<T>();
}

class _FilterPickerState<T> extends State<FilterPicker<T>> {
  static const _firstOptions = 12;

  late bool _open = widget.initiallyOpen;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final chosen = [
      for (final (value, label, _) in widget.options)
        if (widget.selected.contains(value)) label,
    ];
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(chosen),
          if (_open) ...[_buildGrid(), const SizedBox(height: 16)],
        ],
      ),
    );
  }

  Widget _buildHeader(List<String> chosen) {
    final summary = chosen.isEmpty ? 'Qualquer' : chosen.join(', ');
    void toggle() => setState(() => _open = !_open);
    return Semantics(
      button: true,
      expanded: _open,
      label: '${widget.title}: $summary',
      excludeSemantics: true,
      onTap: toggle,
      child: InkWell(
        onTap: toggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: Text(widget.title, style: _titleStyle)),
                    const SizedBox(width: 16),
                    Flexible(
                      child: Text(
                        summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color: chosen.isEmpty
                              ? AppColors.textMuted
                              : AppColors.accentText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 22,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    // As primeiras e, para não sumirem, as que já estão escolhidas.
    final visible = [
      for (final (index, option) in widget.options.indexed)
        if (_showAll ||
            index < _firstOptions ||
            widget.selected.contains(option.$1))
          option,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // Com fonte grande os nomes não cabem em duas colunas.
        final room = MediaQuery.textScalerOf(context).scale(130);
        final columns = constraints.maxWidth >= 2 * room + 8 ? 2 : 1;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in visible)
              SizedBox(width: width, child: _cell(option)),
            if (visible.length < widget.options.length)
              TextButton(
                onPressed: () => setState(() => _showAll = true),
                child: Text(
                  'Ver mais ${widget.options.length - visible.length}',
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _cell(FilterOption<T> option) {
    final (value, label, count) = option;
    final selected = widget.selected.contains(value);
    return _Tappable(
      label: switch (count) {
        null => label,
        1 => '$label, 1 jogo',
        _ => '$label, $count jogos',
      },
      selected: selected,
      exclusive: widget.exclusive,
      color: selected ? AppColors.accentContainer : AppColors.surfaceHigh,
      onTap: () => widget.onTap(value),
      child: Row(
        children: [
          Expanded(child: Text(label, style: _optionStyle(selected))),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 13,
                color: selected ? AppColors.accentText : AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Um filtro de liga e desliga.
class FilterSwitch extends StatelessWidget {
  const FilterSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      // O toque desenha neste Material; sem ele, a linha do Container cobriria.
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: value,
          onChanged: onChanged,
          title: Text(title, style: _titleStyle),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textMuted,
                  ),
                ),
        ),
      ),
    );
  }
}

const _titleStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w600,
  color: AppColors.textSoft,
);

TextStyle _optionStyle(bool selected) => TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w500,
  color: selected ? AppColors.accentText : AppColors.textSoft,
);

/// A área de toque comum às opções, com pelo menos 44 de altura.
class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.label,
    required this.selected,
    required this.exclusive,
    required this.color,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final bool exclusive;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

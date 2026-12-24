import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/add_game/pages/add_game_manual_page.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/widgets/catalog_filter_widgets.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/play_flow.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/status_selector.dart';

/// Adicionar jogo buscando no RAWG.
class AddGameSearchPage extends StatefulWidget {
  const AddGameSearchPage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<AddGameSearchPage> createState() => _AddGameSearchPageState();
}

class _AddGameSearchPageState extends State<AddGameSearchPage> {
  late final TextEditingController _queryController;
  final _focusNode = FocusNode();
  Timer? _debounce;

  /// Cada busca ganha um número; respostas de buscas antigas são ignoradas.
  int _requestId = 0;

  CatalogFilters _filters = const CatalogFilters();
  List<CatalogGame> _results = [];
  bool _loading = false;
  String? _error;
  int? _selected;
  GameStatus _status = GameStatus.novo;
  String? _platform;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery.trim());
    if (_queryController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _search(_queryController.text),
      );
    } else {
      _focusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(value));
    setState(() {});
  }

  Future<void> _search(String query) async {
    _debounce?.cancel();
    final client = CatalogScope.of(context);
    final text = query.trim();
    final id = ++_requestId;
    if (text.isEmpty) {
      setState(() {
        _results = [];
        _loading = false;
        _error = null;
        _selected = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final found = await client.search(text, filters: _filters);
      if (!mounted || id != _requestId) return;
      final results = await client.withoutDlc(found);
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = results;
        _loading = false;
        _selected = results.isEmpty ? null : 0;
        _platform = null;
      });
    } on RawgException catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = [];
        _selected = null;
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _chooseFilters() async {
    _focusNode.unfocus();
    final picked = await showCatalogFilters(context, _filters);
    if (picked != null && mounted) _applyFilters(picked);
  }

  void _applyFilters(CatalogFilters filters) {
    if (filters == _filters) return;
    // Os resultados na tela são do filtro anterior: some com eles já.
    setState(() {
      _filters = filters;
      _results = [];
      _selected = null;
    });
    _search(_queryController.text);
  }

  void _select(int index) {
    _focusNode.unfocus();
    setState(() {
      _selected = index;
      _platform = null;
    });
  }

  void _clear() {
    _queryController.clear();
    _onQueryChanged('');
    _focusNode.requestFocus();
  }

  void _openManual() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            AddGameManualPage(initialName: _queryController.text.trim()),
      ),
    );
  }

  Future<void> _add(CatalogGame game) async {
    if (_status == GameStatus.jogando && !await settleCurrentGame(context)) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final added = await addCatalogGame(
      context,
      game,
      status: _status,
      platform: _platform,
    );
    if (!mounted) return;
    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      SnackBar(content: Text('${added.name} entrou na sua biblioteca.')),
    );
  }

  Future<void> _review(CatalogGame game) async {
    setState(() => _busy = true);
    final client = CatalogScope.of(context);
    final navigator = Navigator.of(context);
    final full = await withDetails(client, game);
    if (!mounted) return;
    setState(() => _busy = false);
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => AddGameManualPage(
          draft: full.toGame(status: _status, platform: _platform),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final configured = CatalogScope.of(context).isConfigured;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final selected = _selected != null && _selected! < _results.length
        ? _results[_selected!]
        : null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        toolbarHeight: 76,
        title: Padding(
          padding: EdgeInsets.only(right: configured ? 4 : 16),
          child: TextField(
            controller: _queryController,
            focusNode: _focusNode,
            enabled: configured,
            onChanged: _onQueryChanged,
            onSubmitted: _search,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Nome do jogo',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.accentSoft,
                size: 20,
              ),
              suffixIcon: _queryController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: _clear,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.accent,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          if (configured)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CatalogFilterButton(
                active: !_filters.isEmpty,
                onPressed: _chooseFilters,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (!_filters.isEmpty)
            ActiveFiltersBar(
              filters: _filters,
              onClear: () => _applyFilters(const CatalogFilters()),
            ),
          Expanded(
            child: configured ? _buildResults(library) : _buildNotConfigured(),
          ),
          if (selected != null && !keyboardOpen)
            _SelectedPanel(
              game: selected,
              inLibrary: library.contains(
                rawgId: selected.id,
                name: selected.name,
              ),
              status: _status,
              platform: _platform,
              busy: _busy,
              onStatus: (status) => setState(() => _status = status),
              onPlatform: (platform) => setState(
                () => _platform = platform == _platform ? null : platform,
              ),
              onAdd: () => _add(selected),
              onReview: () => _review(selected),
            ),
        ],
      ),
    );
  }

  Widget _buildNotConfigured() {
    return Center(
      child: SingleChildScrollView(
        child: EmptyMessage(
          icon: Icons.cloud_off_rounded,
          title: 'Busca online desligada',
          message:
              'Para buscar jogos no RAWG, rode o app com a chave da API '
              '(veja o README). Enquanto isso, dá para adicionar à mão.',
          action: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: _openManual,
            child: const Text('Adicionar manualmente'),
          ),
        ),
      ),
    );
  }

  Widget _buildResults(LibraryController library) {
    final manualLink = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _openManual,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Não achou? Adicionar manualmente'),
        ),
      ),
    );

    if (_queryController.text.trim().isEmpty) {
      return ListView(
        children: [
          const EmptyMessage(
            icon: Icons.travel_explore_rounded,
            title: 'Qual jogo você quer adicionar?',
            message:
                'Digite o nome e a gente preenche capa, gênero e plataformas.',
          ),
          manualLink,
        ],
      );
    }
    if (_loading && _results.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ListView(
        children: [
          EmptyMessage(
            icon: Icons.wifi_off_rounded,
            title: 'Não deu para buscar',
            message: _error!,
            action: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => _search(_queryController.text),
              child: const Text('Tentar de novo'),
            ),
          ),
          manualLink,
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _loading
                      ? 'Buscando…'
                      : _results.length == 1
                      ? '1 resultado'
                      : '${_results.length} resultados',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              const RawgCredit(),
            ],
          ),
        ),
        if (_results.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Text(
              _filters.isEmpty
                  ? 'Nenhum jogo encontrado com esse nome.'
                  : 'Nenhum jogo encontrado com esse nome e esses filtros.',
              style: const TextStyle(fontSize: 14.5, color: AppColors.textBody),
            ),
          ),
        for (final (index, game) in _results.indexed)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            child: _ResultRow(
              game: game,
              selected: index == _selected,
              inLibrary: library.contains(rawgId: game.id, name: game.name),
              onTap: () => _select(index),
            ),
          ),
        const SizedBox(height: 6),
        manualLink,
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.game,
    required this.selected,
    required this.inLibrary,
    required this.onTap,
  });

  final CatalogGame game;
  final bool selected;
  final bool inLibrary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.accentSurface : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 64,
                  child: CoverArt(
                    title: game.name,
                    imageUrl: game.imageUrl,
                    radius: 10,
                    monoSize: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        inLibrary
                            ? 'Já está na sua biblioteca'
                            : (game.meta.isEmpty ? '—' : game.meta),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: inLibrary
                              ? AppColors.accentText
                              : AppColors.textMuted,
                        ),
                      ),
                      if (game.platforms.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          game.platforms.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textFaint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.accentSoft,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedPanel extends StatelessWidget {
  const _SelectedPanel({
    required this.game,
    required this.inLibrary,
    required this.status,
    required this.platform,
    required this.busy,
    required this.onStatus,
    required this.onPlatform,
    required this.onAdd,
    required this.onReview,
  });

  final CatalogGame game;
  final bool inLibrary;
  final GameStatus status;
  final String? platform;
  final bool busy;
  final ValueChanged<GameStatus> onStatus;
  final ValueChanged<String> onPlatform;
  final VoidCallback onAdd;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final autoFilled = [
      if (game.imageUrl != null) 'Capa',
      if (game.genre != null) 'Gênero',
      if (game.platforms.isNotEmpty) 'Plataformas',
      'Descrição',
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.62,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 34,
            offset: Offset(0, -14),
          ),
        ],
      ),
      // Os botões ficam fora da rolagem, para estarem sempre à vista.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: _buildDetails(autoFilled)),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + bottom),
            child: _buildActions(),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(List<String> autoFilled) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 86,
                child: CoverArt(
                  title: game.name,
                  imageUrl: game.imageUrl,
                  radius: 10,
                  monoSize: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        height: 1.15,
                      ),
                    ),
                    if (game.meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        game.meta,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Vamos preencher automaticamente',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Text(autoFilled.join(' · '), style: const TextStyle(fontSize: 15)),
          if (game.platforms.length > 1) ...[
            const SizedBox(height: 18),
            const Text(
              'Onde você joga?',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in game.platforms)
                  ChoiceChip(
                    label: Text(option),
                    selected: option == platform,
                    onSelected: (_) => onPlatform(option),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: option == platform
                          ? AppColors.accentText
                          : AppColors.textSoft,
                    ),
                    backgroundColor: AppColors.background,
                    selectedColor: AppColors.accentContainer,
                    side: BorderSide(
                      color: option == platform
                          ? AppColors.accentBorderStrong
                          : AppColors.border,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          const Text(
            'Como está esse jogo pra você?',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          StatusSelector(
            value: status,
            onChanged: onStatus,
            background: AppColors.background,
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: busy || inLibrary ? null : onAdd,
          icon: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AppColors.onAccent,
                  ),
                )
              : Icon(
                  inLibrary ? Icons.check_rounded : Icons.add_rounded,
                  size: 22,
                ),
          label: Text(
            inLibrary ? 'Já está na biblioteca' : 'Adicionar à biblioteca',
          ),
        ),
        const SizedBox(height: 2),
        TextButton(
          onPressed: busy || inLibrary ? null : onReview,
          child: const Text('Revisar detalhes antes de salvar'),
        ),
      ],
    );
  }
}

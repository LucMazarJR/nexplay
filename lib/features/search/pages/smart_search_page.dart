import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/state/catalog_feed.dart';
import 'package:nexplay/features/catalog/widgets/catalog_preview_sheet.dart';
import 'package:nexplay/features/catalog/widgets/catalog_shelf.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/search/query_parser.dart';

const List<String> _examples = [
  'algo curto e tranquilo pra jogar no Switch antes de dormir',
  'RPG longo com história forte',
  'jogo difícil pra PC',
  'multiplayer pra jogar com os amigos',
];

/// Busca descrevendo o que a pessoa quer jogar.
class SmartSearchPage extends StatefulWidget {
  const SmartSearchPage({super.key, this.visible = true});

  /// A aba está aberta? O HomeShell constrói todas as abas de uma vez, e as
  /// fileiras do RAWG só devem carregar quando esta aparecer.
  final bool visible;

  @override
  State<SmartSearchPage> createState() => _SmartSearchPageState();
}

class _SmartSearchPageState extends State<SmartSearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  /// Texto da última busca feita (nulo antes da primeira).
  String? _query;
  List<Criterion> _criteria = [];

  List<CatalogGame> _discover = [];
  bool _loadingDiscover = false;
  String? _discoverError;
  int _requestId = 0;
  final Set<int> _adding = {};

  /// Vira true quando a aba é aberta pela primeira vez e não volta atrás.
  late bool _opened = widget.visible;

  // Ficam aqui, e não nas fileiras, para durar a sessão inteira.
  late final _trending = CatalogFeed(
    CatalogScope.of(context),
    const CatalogFilters(period: ReleasePeriod.ultimos12Meses),
  );
  late final _releases = CatalogFeed(
    CatalogScope.of(context),
    const CatalogFilters(period: ReleasePeriod.ultimos60Dias),
  );

  @override
  void didUpdateWidget(SmartSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) _opened = true;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _run([String? text]) {
    if (text != null) _controller.text = text;
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    _focusNode.unfocus();
    setState(() {
      _query = query;
      _criteria = parseQuery(query);
    });
    _fetchDiscover();
  }

  /// Volta para o começo, com os exemplos e as fileiras.
  void _clear() {
    _requestId++; // Ignora a busca que ainda estiver no caminho.
    _controller.clear();
    setState(() {
      _query = null;
      _criteria = [];
      _discover = [];
    });
  }

  void _removeCriterion(Criterion criterion) {
    setState(() => _criteria = _criteria.where((c) => c != criterion).toList());
    _fetchDiscover();
  }

  Future<void> _fetchDiscover() async {
    final client = CatalogScope.of(context);
    final query = _query;
    if (!client.isConfigured || query == null) return;

    final id = ++_requestId;
    final filters = toRawgFilters(_criteria);
    final useText =
        filters.genres.isEmpty &&
        filters.tags.isEmpty &&
        filters.platform == null;
    setState(() {
      _loadingDiscover = true;
      _discoverError = null;
    });
    try {
      final results = useText
          ? await client.search(query, pageSize: 8)
          : await client.browse(
              genreSlugs: filters.genres,
              tagSlugs: filters.tags,
              platformFamily: filters.platform,
              pageSize: 8,
            );
      if (!mounted || id != _requestId) return;
      setState(() {
        _discover = results;
        _loadingDiscover = false;
      });
    } on RawgException catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _discover = [];
        _loadingDiscover = false;
        _discoverError = e.message;
      });
    }
  }

  Future<void> _add(CatalogGame game) async {
    setState(() => _adding.add(game.id));
    final messenger = ScaffoldMessenger.of(context);
    final added = await addCatalogGame(context, game);
    if (!mounted) return;
    setState(() => _adding.remove(game.id));
    messenger.showSnackBar(
      SnackBar(
        content: Text('${added.name} entrou na sua biblioteca como Novo.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final configured = CatalogScope.of(context).isConfigured;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 24, bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Semantics(
                        header: true,
                        child: const Text('Buscar', style: AppText.pageTitle),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Beta',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textFaint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Descreva o que você está a fim de jogar',
                    style: AppText.subtitle,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _QueryBox(
              controller: _controller,
              focusNode: _focusNode,
              onSubmit: _run,
              onClear: _query == null ? null : _clear,
            ),
            if (_query == null) ...[
              _Section(
                title: 'Experimente',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final example in _examples)
                      ActionChip(
                        label: Text(example),
                        onPressed: () => _run(example),
                        labelStyle: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSoft,
                        ),
                        backgroundColor: AppColors.surface,
                        side: BorderSide.none,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                      ),
                  ],
                ),
              ),
              if (configured && _opened) ...[
                CatalogShelf(title: 'Em alta', feed: _trending),
                CatalogShelf(title: 'Lançamentos', feed: _releases),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: RawgCredit(),
                ),
              ],
            ] else ...[
              _Section(
                title: 'Entendi assim',
                child: _criteria.isEmpty
                    ? const Text(
                        'Não reconheci filtros nessa frase, então busquei pelo nome.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textMuted,
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in _criteria)
                            _CriterionChip(
                              criterion: c,
                              onRemove: () => _removeCriterion(c),
                            ),
                        ],
                      ),
              ),
              _buildLibrarySection(library),
              if (configured) _buildDiscoverSection(library),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLibrarySection(LibraryController library) {
    final matches = searchLibrary(library.games, _criteria, text: _query ?? '');
    return _Section(
      title: 'Na sua biblioteca',
      child: matches.isEmpty
          ? const Text(
              'Nenhum jogo da sua biblioteca combina com isso.',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            )
          : Column(
              children: [
                for (final match in matches.take(10))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ResultTile(
                      title: match.game.name,
                      subtitle: [
                        match.game.status.label,
                        match.game.meta,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      badge: match.matched.isEmpty
                          ? null
                          : match.matched.map((c) => c.display).join(' · '),
                      imageUrl: match.game.coverUrl,
                      imagePath: match.game.coverPath,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => GameDetailPage(gameId: match.game.id),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildDiscoverSection(LibraryController library) {
    final fresh = _discover
        .where((g) => !library.contains(rawgId: g.id, name: g.name))
        .toList();
    Widget child;
    if (_loadingDiscover) {
      child = const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_discoverError != null) {
      child = Text(
        _discoverError!,
        style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
      );
    } else if (fresh.isEmpty) {
      child = const Text(
        'Nenhuma sugestão nova para esses filtros.',
        style: TextStyle(fontSize: 14, color: AppColors.textMuted),
      );
    } else {
      child = Column(
        children: [
          for (final game in fresh)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ResultTile(
                title: game.name,
                subtitle: [
                  game.meta,
                  game.platforms.take(2).join(' · '),
                ].where((s) => s.isNotEmpty).join(' · '),
                badge: game.tags.isEmpty ? null : game.tags.take(2).join(' · '),
                imageUrl: game.imageUrl,
                onTap: () => showCatalogPreview(context, game),
                trailing: _adding.contains(game.id)
                    ? const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        ),
                      )
                    : RoundIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Adicionar ${game.name} à biblioteca',
                        onPressed: () => _add(game),
                        background: AppColors.surface,
                      ),
              ),
            ),
        ],
      );
    }
    return _Section(
      title: 'Para descobrir',
      trailing: const RawgCredit(),
      child: child,
    );
  }
}

class _QueryBox extends StatelessWidget {
  const _QueryBox({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String?> onSubmit;

  /// Nulo quando não há busca para limpar.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            minLines: 2,
            maxLines: 4,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => onSubmit(null),
            style: const TextStyle(fontSize: 16, height: 1.45),
            // O tema dá borda e fundo aos campos; aqui a caixa externa já faz isso.
            decoration: const InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.only(right: 8),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: 'Ex.: algo curto e tranquilo pra jogar no Switch',
              hintStyle: TextStyle(color: AppColors.textFaint),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onClear != null)
                TextButton(
                  onPressed: onClear,
                  child: const Text('Limpar busca'),
                ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                child: Tooltip(
                  message: 'Buscar',
                  child: Material(
                    color: AppColors.accent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onSubmit(null),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: AppColors.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(title, trailing: trailing),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _CriterionChip extends StatelessWidget {
  const _CriterionChip({required this.criterion, required this.onRemove});

  final Criterion criterion;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Remover filtro ${criterion.label} ${criterion.display}',
      onTap: onRemove,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onRemove,
          child: Container(
            height: 40,
            padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  criterion.label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  criterion.display,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.imageUrl,
    this.imagePath,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String? badge;
  final String? imageUrl;
  final String? imagePath;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 64,
                child: CoverArt(
                  title: title,
                  imageUrl: imageUrl,
                  imagePath: imagePath,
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
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        badge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.accentText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/pages/add_game_manual_page.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/status_selector.dart';

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({super.key, required this.gameId});

  final String gameId;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  final _notesController = TextEditingController();
  LibraryController? _library;
  Timer? _notesTimer;
  Game? _lastSeen;
  bool _aboutExpanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_library == null) {
      _library = LibraryScope.read(context);
      _notesController.text = _library!.byId(widget.gameId)?.notes ?? '';
    }
  }

  @override
  void dispose() {
    // Salva o que faltou das anotações antes de sair da tela.
    if (_notesTimer?.isActive ?? false) {
      _notesTimer!.cancel();
      _library?.setNotes(widget.gameId, _notesController.text);
    }
    _notesController.dispose();
    super.dispose();
  }

  void _onNotesChanged(String text) {
    _notesTimer?.cancel();
    _notesTimer = Timer(
      const Duration(milliseconds: 600),
      () => _library?.setNotes(widget.gameId, text),
    );
  }

  Future<void> _edit(Game game) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AddGameManualPage(editing: game)),
    );
  }

  Future<void> _confirmRemove(Game game) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover jogo?'),
        content: Text(
          '${game.name} sai da sua biblioteca, junto com a nota e as anotações.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _notesTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await _library!.remove(game.id);
    final path = game.coverPath;
    if (path != null) {
      try {
        await File(path).delete();
      } on FileSystemException {
        // A imagem já não existia; nada a fazer.
      }
    }
    messenger.showSnackBar(
      SnackBar(content: Text('${game.name} foi removido da biblioteca.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    // Guarda a última versão para a tela não "piscar" enquanto fecha
    // depois de o jogo ser removido.
    final game = library.byId(widget.gameId) ?? _lastSeen;
    _lastSeen = game;
    if (game == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Text('Esse jogo não está mais na biblioteca.'),
        ),
      );
    }

    final padding = MediaQuery.paddingOf(context);
    final heroHeight = 210 + padding.top;
    final subtitle = [
      game.developer,
      game.releaseYear?.toString(),
    ].whereType<String>().join(' · ');

    return Scaffold(
      body: SingleChildScrollView(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: heroHeight,
                  child: _Hero(game: game),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 84),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(148, 14, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            game.name,
                            style: const TextStyle(
                              fontFamily: AppTheme.displayFont,
                              fontWeight: FontWeight.w700,
                              fontSize: 26,
                              height: 1.1,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(subtitle, style: AppText.subtitle),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 24, 20, 32 + padding.bottom),
                  child: _buildSections(library, game),
                ),
              ],
            ),
            Positioned(
              left: 20,
              top: heroHeight - 78,
              width: 108,
              height: 144,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.background, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x80000000),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: CoverArt(
                  title: game.name,
                  imageUrl: game.coverUrl,
                  imagePath: game.coverPath,
                  radius: 11,
                  monoSize: 42,
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: padding.top + 16,
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Voltar',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  RoundIconButton(
                    icon: Icons.edit_outlined,
                    iconSize: 18,
                    tooltip: 'Editar jogo',
                    onPressed: () => _edit(game),
                  ),
                  const SizedBox(width: 8),
                  _MoreButton(onRemove: () => _confirmRemove(game)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSections(LibraryController library, Game game) {
    final isDone = game.status == GameStatus.finalizado;
    final description = game.description;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Status'),
        const SizedBox(height: 10),
        StatusSelector(
          value: game.status,
          onChanged: (status) => library.setStatus(game.id, status),
        ),
        if (!isDone) ...[
          const SizedBox(height: 10),
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'A nota aparece quando você marcar como Finalizado.',
                  style: TextStyle(fontSize: 13.5, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ],
        if (isDone) ...[
          const SizedBox(height: 24),
          _RatingCard(
            rating: game.rating ?? 0,
            onRate: (value) => library.setRating(game.id, value),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _InfoTile(
                label: 'Plataforma',
                value: game.displayPlatform ?? '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _InfoTile(label: 'Gênero', value: game.genre ?? '—'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _InfoTile(
                label: 'Adicionado',
                value: formatShortDate(game.addedAt),
              ),
            ),
          ],
        ),
        if (game.tags.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SectionLabel('Tags'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in game.tags) TagPill(tag)],
          ),
        ],
        if (description != null && description.isNotEmpty) ...[
          const SizedBox(height: 24),
          SectionLabel(
            'Sobre',
            trailing: game.rawgId != null ? const RawgCredit() : null,
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: AppText.body,
            maxLines: _aboutExpanded ? null : 6,
            overflow: _aboutExpanded
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
          ),
          if (description.length > 280)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () =>
                    setState(() => _aboutExpanded = !_aboutExpanded),
                child: Text(_aboutExpanded ? 'Mostrar menos' : 'Ler mais'),
              ),
            ),
        ],
        const SizedBox(height: 24),
        const SectionLabel('Anotações'),
        const SizedBox(height: 10),
        TextField(
          controller: _notesController,
          onChanged: _onNotesChanged,
          minLines: 2,
          maxLines: null,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(
            fontSize: 15,
            height: 1.5,
            color: AppColors.textBody,
          ),
          decoration: InputDecoration(
            hintText: 'Onde você parou, dicas, impressões…',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        (game.coverUrl?.isNotEmpty ?? false) ||
        (game.coverPath?.isNotEmpty ?? false);
    if (hasImage) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CoverArt(
            title: game.name,
            imageUrl: game.coverUrl,
            imagePath: game.coverPath,
            radius: 0,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x660F1014),
                  Color(0x330F1014),
                  Color(0xCC0F1014),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final colors = coverColorsFor(game.name);
    return ClipRect(
      child: ColoredBox(
        color: colors.background,
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -90,
              child: Container(
                width: 280,
                height: 280,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x0FFFFFFF),
                ),
              ),
            ),
            Positioned(
              right: 14,
              bottom: -40,
              child: ExcludeSemantics(
                child: Text(
                  monogramFor(game.name),
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 170,
                    height: 1,
                    letterSpacing: -6,
                    color: colors.foreground.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onRemove});

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x990F1014),
      shape: const CircleBorder(),
      child: PopupMenuButton<String>(
        tooltip: 'Mais opções',
        icon: const Icon(
          Icons.more_vert_rounded,
          size: 20,
          color: AppColors.text,
        ),
        onSelected: (value) {
          if (value == 'remove') onRemove();
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'remove',
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.danger,
                ),
                SizedBox(width: 12),
                Flexible(
                  child: Text(
                    'Remover da biblioteca',
                    style: TextStyle(color: AppColors.danger),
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

class _RatingCard extends StatelessWidget {
  const _RatingCard({required this.rating, required this.onRate});

  final int rating;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    return SurfaceBox(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            'Sua nota',
            trailing: Text(
              rating > 0 ? '$rating de 5' : 'Toque para avaliar',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.star,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: Row(
              children: [
                for (var n = 1; n <= 5; n++)
                  IconButton(
                    tooltip: 'Nota $n de 5',
                    onPressed: () => onRate(n),
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: Icon(
                      n <= rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 32,
                      color: n <= rating ? AppColors.star : AppColors.starOff,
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

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SurfaceBox(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

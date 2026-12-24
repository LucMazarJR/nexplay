import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/pages/add_game_manual_page.dart';
import 'package:nexplay/features/franchises/pages/franchise_page.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/play_flow.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/endless_switch.dart';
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
      final library = _library;
      final id = widget.gameId;
      final text = _notesController.text;
      // Depois do frame: avisar as outras telas durante o dispose dá erro.
      Future.microtask(() => library?.setNotes(id, text));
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

  Future<void> _changeStatus(Game game, GameStatus status) async {
    if (status == game.status) return;
    final starting = status == GameStatus.jogando;
    if (starting && !await settleCurrentGame(context, startingId: game.id)) {
      return;
    }
    await _library!.setStatus(game.id, status);
  }

  Future<void> _edit(Game game) async {
    // Salva a anotação pendente antes, senão o formulário usaria a antiga.
    if (_notesTimer?.isActive ?? false) {
      _notesTimer!.cancel();
      unawaited(_library!.setNotes(game.id, _notesController.text));
    }
    final current = _library!.byId(game.id) ?? game;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddGameManualPage(editing: current),
      ),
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
    final heroHeight = 170 + padding.top;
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
                              fontSize: 30,
                              height: 1.05,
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
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.background, width: 3),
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
          onChanged: (status) => _changeStatus(game, status),
        ),
        if (isDone) ...[
          const SizedBox(height: 8),
          EndlessSwitch(
            value: game.endless,
            onChanged: (value) => library.setEndless(game.id, value),
          ),
        ],
        if (game.isPlayable || game.upNextAt != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  library.setUpNext(game.id, game.upNextAt == null),
              icon: Icon(
                game.upNextAt == null
                    ? Icons.playlist_add_rounded
                    : Icons.playlist_remove_rounded,
                size: 22,
              ),
              label: Text(
                game.upNextAt == null ? 'Pôr em Próximos' : 'Tirar de Próximos',
              ),
            ),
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
            rating: game.rating,
            onRate: (value) => library.setRating(game.id, value),
          ),
        ],
        const SizedBox(height: 24),
        _InfoRow(
          'Plataforma',
          game.displayPlatform ?? game.platforms.join(', '),
        ),
        _InfoRow('Gênero', game.genre ?? ''),
        if (game.isUpcoming())
          _InfoRow(
            'Lançamento',
            formatRelease(game.releaseDate),
            action: TextButton(
              onPressed: () => library.markReleased(game.id),
              child: const Text('Já saiu'),
            ),
          ),
        _InfoRow(
          'Onde',
          game.stores.isEmpty ? 'Ainda não tenho' : game.stores.join(', '),
        ),
        if (library.franchises.of(game) case final franchise?)
          _InfoRow(
            'Franquia',
            franchise.name,
            action: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FranchisePage(name: franchise.name),
                ),
              ),
              child: const Text('Ver jogos'),
            ),
          ),
        _InfoRow('Adicionado', formatShortDate(game.addedAt)),
        // Na fila e sem registro, a linha não teria o que dizer.
        if (game.status != GameStatus.novo || game.lastPlayedAt != null)
          _LastPlayedRow(
            game: game,
            onPlayed: () => library.markPlayed(game.id),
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
            hintText: game.status == GameStatus.continuar
                ? 'O que falta? O final, uma DLC…'
                : 'Onde você parou, dicas, impressões…',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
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
      child: SizedBox.square(
        dimension: 44,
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
      ),
    );
  }
}

/// As cinco estrelas. Tocar em uma dá a nota cheia; arrastar o dedo por elas
/// dá as notas quebradas.
class _RatingCard extends StatefulWidget {
  const _RatingCard({required this.rating, required this.onRate});

  /// Nulo enquanto a pessoa não avaliou.
  final double? rating;
  final ValueChanged<double> onRate;

  @override
  State<_RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<_RatingCard> {
  static const double _starWidth = 48;

  /// A nota embaixo do dedo. Só é salva quando ele solta.
  double? _dragging;

  void _drag(double x) => setState(
    () => _dragging = ((x / _starWidth).clamp(1, 5) * 10).round() / 10,
  );

  void _endDrag() {
    final rating = _dragging;
    if (rating == null) return;
    setState(() => _dragging = null);
    widget.onRate(rating);
  }

  @override
  Widget build(BuildContext context) {
    final rating = _dragging ?? widget.rating;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(
          'Sua nota',
          trailing: Text(
            rating == null
                ? 'Toque ou arraste'
                : '${formatRating(rating)} de 5',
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
          // Sem o Align, daria para arrastar no espaço vazio ao lado.
          child: Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onHorizontalDragStart: (d) => _drag(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => _drag(d.localPosition.dx),
              onHorizontalDragEnd: (_) => _endDrag(),
              onHorizontalDragCancel: _endDrag,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var n = 1; n <= 5; n++)
                    IconButton(
                      tooltip: 'Nota $n de 5',
                      onPressed: () => widget.onRate(n.toDouble()),
                      constraints: const BoxConstraints.tightFor(
                        width: _starWidth,
                        height: 48,
                      ),
                      icon: _Star(fill: (rating ?? 0) - (n - 1)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Uma estrela preenchida da esquerda para a direita. [fill] vai de 0 a 1.
class _Star extends StatelessWidget {
  const _Star({required this.fill});

  final double fill;

  @override
  Widget build(BuildContext context) {
    const size = 32.0;
    if (fill >= 1) {
      return const Icon(Icons.star_rounded, size: size, color: AppColors.star);
    }
    const empty = Icon(
      Icons.star_outline_rounded,
      size: size,
      color: AppColors.starOff,
    );
    if (fill <= 0) return empty;
    return Stack(
      children: [
        empty,
        ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            // O desenho não encosta nas bordas do ícone.
            widthFactor: 0.1 + 0.8 * fill,
            heightFactor: 1,
            child: const Icon(
              Icons.star_rounded,
              size: size,
              color: AppColors.star,
            ),
          ),
        ),
      ],
    );
  }
}

/// "Última vez      12 set.      Joguei hoje".
class _LastPlayedRow extends StatelessWidget {
  const _LastPlayedRow({required this.game, required this.onPlayed});

  final Game game;
  final VoidCallback onPlayed;

  @override
  Widget build(BuildContext context) {
    final days = game.daysSincePlayed();
    final playedToday = days != null && days <= 0;
    final value = switch (days) {
      null => 'Sem registro',
      <= 0 => 'Hoje',
      1 => 'Ontem',
      _ => formatShortDate(game.lastPlayedAt!),
    };
    return _InfoRow(
      'Última vez',
      value,
      action: playedToday
          ? null
          : TextButton(onPressed: onPlayed, child: const Text('Joguei hoje')),
    );
  }
}

/// "Plataforma      PC". Some quando não há valor.
class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.action});

  final String label;
  final String value;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      // O botão já tem a altura de toque; o respiro extra sobraria.
      padding: EdgeInsets.symmetric(vertical: action == null ? 5 : 0),
      child: Row(
        crossAxisAlignment: action == null
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, color: AppColors.textMuted),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 15))),
          ?action,
        ],
      ),
    );
  }
}

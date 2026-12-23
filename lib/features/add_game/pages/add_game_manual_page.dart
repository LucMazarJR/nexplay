import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/pages/add_game_search_page.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/game_options.dart';
import 'package:nexplay/features/library/play_flow.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/endless_switch.dart';
import 'package:nexplay/features/library/widgets/status_selector.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Formulário para adicionar ou editar um jogo.
///
/// - Sem parâmetros: jogo novo, preenchido à mão.
/// - [editing]: edita um jogo que já está na biblioteca.
/// - [draft]: jogo vindo da busca online, para revisar antes de salvar.
class AddGameManualPage extends StatefulWidget {
  const AddGameManualPage({
    super.key,
    this.editing,
    this.draft,
    this.initialName,
  });

  final Game? editing;
  final Game? draft;
  final String? initialName;

  @override
  State<AddGameManualPage> createState() => _AddGameManualPageState();
}

class _AddGameManualPageState extends State<AddGameManualPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _franchiseController;

  String? _category;
  String? _platform;
  GameStatus _status = GameStatus.novo;
  bool _endless = false;
  List<String> _stores = [];
  List<String> _tags = [];
  String? _coverPath;
  String? _coverUrl;
  bool _saving = false;
  String? _duplicateError;

  bool get _isEditing => widget.editing != null;
  Game? get _source => widget.editing ?? widget.draft;

  @override
  void initState() {
    super.initState();
    final source = _source;
    _nameController = TextEditingController(
      text: source?.name ?? widget.initialName ?? '',
    );
    _franchiseController = TextEditingController(text: source?.franchise);
    if (source != null) {
      _category = source.genre;
      _platform = source.platform;
      _status = source.status;
      _endless = source.endless;
      _stores = [...source.stores];
      _tags = [...source.tags];
      _coverPath = source.coverPath;
      _coverUrl = source.coverUrl;
    } else {
      _tags = [];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _franchiseController.dispose();
    super.dispose();
  }

  List<String> _withCurrent(List<String> options, String? current) =>
      current == null || options.contains(current)
      ? options
      : [...options, current];

  Future<void> _onCoverTap() async {
    final hasCover = _coverPath != null || _coverUrl != null;
    if (!hasCover) return _pickCover();

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher outra imagem'),
              onTap: () => Navigator.of(context).pop('pick'),
            ),
            ListTile(
              leading: const Icon(
                Icons.hide_image_outlined,
                color: AppColors.danger,
              ),
              title: const Text(
                'Usar capa gerada',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () => Navigator.of(context).pop('remove'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == 'pick') await _pickCover();
    if (action == 'remove') {
      setState(() {
        _coverPath = null;
        _coverUrl = null;
      });
    }
  }

  Future<void> _pickCover() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 85,
      );
      if (file == null) return;
      // Copia para a pasta do app: o arquivo original pode sumir depois.
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, 'covers'));
      await dir.create(recursive: true);
      final extension = p.extension(file.path).isEmpty
          ? '.jpg'
          : p.extension(file.path);
      final target = p.join(dir.path, '${Game.newId()}$extension');
      await file.saveTo(target);
      if (!mounted) return;
      setState(() => _coverPath = target);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir a galeria.')),
      );
    }
  }

  Future<void> _addCustomTag() async {
    var typed = '';
    final tag = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nova tag'),
        content: TextField(
          onChanged: (value) => typed = value,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Ex.: Coop local'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(typed),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    final clean = tag?.trim() ?? '';
    if (clean.isEmpty || _tags.contains(clean)) return;
    setState(() => _tags = [..._tags, clean]);
  }

  void _toggleTag(String tag) => setState(() => _tags = _toggled(_tags, tag));

  void _toggleStore(String store) =>
      setState(() => _stores = _toggled(_stores, store));

  static List<String> _toggled(List<String> values, String value) =>
      values.contains(value)
      ? values.where((v) => v != value).toList()
      : [...values, value];

  Future<void> _save() async {
    final library = LibraryScope.read(context);
    final name = _nameController.text.trim();

    final duplicate =
        !_isEditing &&
        library.contains(rawgId: widget.draft?.rawgId, name: name);
    setState(
      () => _duplicateError = duplicate
          ? 'Esse jogo já está na sua biblioteca.'
          : null,
    );
    if (!_formKey.currentState!.validate() || duplicate) return;

    final starting =
        _status == GameStatus.jogando &&
        widget.editing?.status != GameStatus.jogando;
    if (starting &&
        !await settleCurrentGame(context, startingId: widget.editing?.id)) {
      return;
    }
    if (!mounted) return;

    setState(() => _saving = true);
    final source = _source;
    final franchise = _franchiseController.text.trim();
    final game = Game(
      id: widget.editing?.id ?? Game.newId(),
      name: name,
      status: _status,
      addedAt: widget.editing?.addedAt ?? DateTime.now(),
      genre: _category,
      platform: _platform,
      platforms: source?.platforms ?? const [],
      tags: _tags,
      rating: source?.rating,
      notes: source?.notes ?? '',
      description: source?.description,
      developer: source?.developer,
      releaseYear: source?.releaseYear,
      coverUrl: _coverPath != null ? null : _coverUrl,
      coverPath: _coverPath,
      rawgId: source?.rawgId,
      playtimeHours: source?.playtimeHours,
      lastPlayedAt: source?.lastPlayedAt,
      stores: _stores,
      endless: _endless,
      upNextAt: source?.upNextAt,
      statusAt: source?.statusAt,
      franchise: franchise.isEmpty ? null : franchise,
    );

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (_isEditing) {
      await library.update(game);
      final oldPath = widget.editing!.coverPath;
      if (oldPath != null && oldPath != _coverPath) _deleteQuietly(oldPath);
      navigator.pop();
    } else {
      await library.add(game);
      navigator.popUntil((route) => route.isFirst);
      messenger.showSnackBar(
        SnackBar(content: Text('${game.name} entrou na sua biblioteca.')),
      );
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Sem problema se o arquivo já não existir.
    }
  }

  void _openOnlineSearch() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => AddGameSearchPage(initialQuery: _nameController.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final showOnlineSearch =
        !_isEditing &&
        widget.draft == null &&
        CatalogScope.of(context).isConfigured;
    final tagOptions = <String>{
      ...GameOptions.presetTags,
      ...library.popularTags(),
      ..._tags,
    }.toList();
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          _isEditing ? 'Editar jogo' : 'Adicionar jogo',
          style: const TextStyle(
            fontFamily: AppTheme.displayFont,
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        decoration: const BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.surfaceHigh)),
        ),
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          icon: const Icon(Icons.save_outlined, size: 22),
          label: Text(_isEditing ? 'Salvar alterações' : 'Salvar jogo'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            if (showOnlineSearch) ...[
              _OnlineSearchCard(onTap: _openOnlineSearch),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: Divider(color: AppColors.border, height: 1)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'ou preencha à mão',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.border, height: 1)),
                ],
              ),
              const SizedBox(height: 20),
            ],
            Row(
              children: [
                _CoverPicker(
                  title: _nameController.text,
                  imagePath: _coverPath,
                  imageUrl: _coverUrl,
                  onTap: _onCoverTap,
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Capa do jogo',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Toque para escolher uma imagem. Sem capa, o app gera uma com as iniciais e uma cor.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Nome do jogo', style: AppText.fieldLabel),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _duplicateError = null),
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Ex.: Hollow Knight',
                errorText: _duplicateError,
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Digite o nome do jogo.'
                  : null,
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Dropdown(
                    label: 'Categoria',
                    value: _category,
                    options: _withCurrent(GameOptions.categories, _category),
                    onChanged: (value) => setState(() => _category = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Dropdown(
                    label: 'Plataforma',
                    value: _platform,
                    options: _withCurrent(
                      <String>{
                        ...GameOptions.platforms,
                        ...?_source?.platforms,
                      }.toList(),
                      _platform,
                    ),
                    onChanged: (value) => setState(() => _platform = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Status', style: AppText.fieldLabel),
            const SizedBox(height: 8),
            StatusSelector(
              value: _status,
              idleColor: AppColors.textSoft,
              onChanged: (status) => setState(() => _status = status),
            ),
            if (_status == GameStatus.finalizado) ...[
              const SizedBox(height: 8),
              EndlessSwitch(
                value: _endless,
                onChanged: (value) => setState(() => _endless = value),
              ),
            ],
            const SizedBox(height: 20),
            const Text('Onde', style: AppText.fieldLabel),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final store in {...GameOptions.stores, ..._stores})
                  _TagToggle(
                    label: store,
                    selected: _stores.contains(store),
                    onTap: () => _toggleStore(store),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Tags', style: AppText.fieldLabel),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tagOptions)
                  _TagToggle(
                    label: tag,
                    selected: _tags.contains(tag),
                    onTap: () => _toggleTag(tag),
                  ),
                _NewTagButton(onTap: _addCustomTag),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Franquia', style: AppText.fieldLabel),
            const SizedBox(height: 6),
            TextField(
              controller: _franchiseController,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                hintText: 'Descoberta pelo nome',
                helperText:
                    'Só preencha se o app juntar o jogo com a série errada.',
                helperMaxLines: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineSearchCard extends StatelessWidget {
  const _OnlineSearchCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.accentSoft),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Buscar jogo online',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Capa, gênero e plataformas preenchidos para você',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColors.accentMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.accentSoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPicker extends StatelessWidget {
  const _CoverPicker({
    required this.title,
    required this.onTap,
    this.imagePath,
    this.imageUrl,
  });

  final String title;
  final String? imagePath;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasCover = imagePath != null || imageUrl != null;
    return Semantics(
      button: true,
      label: hasCover ? 'Trocar capa do jogo' : 'Escolher capa do jogo',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 96,
          height: 128,
          child: hasCover
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArt(
                      title: title.isEmpty ? '?' : title,
                      imagePath: imagePath,
                      imageUrl: imageUrl,
                      monoSize: 34,
                    ),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Color(0xCC0F1014),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          size: 15,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                )
              : CustomPaint(
                  foregroundPainter: const DashedBorderPainter(radius: 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          color: AppColors.accentSoft,
                          size: 26,
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Capa',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppText.fieldLabel),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          hint: const Text(
            'Selecione',
            style: TextStyle(color: AppColors.textFaint),
          ),
          dropdownColor: AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textMuted,
          ),
          style: const TextStyle(
            fontFamily: AppTheme.bodyFont,
            fontSize: 15,
            color: AppColors.text,
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(option, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _TagToggle extends StatelessWidget {
  const _TagToggle({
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
      child: Material(
        color: selected ? AppColors.accentContainer : AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppColors.accentText,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: selected ? AppColors.accentText : AppColors.textSoft,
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

class _NewTagButton extends StatelessWidget {
  const _NewTagButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: CustomPaint(
        painter: const DashedBorderPainter(radius: 12, strokeWidth: 1),
        child: Material(
          color: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: AppColors.accentSoft,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Nova tag',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

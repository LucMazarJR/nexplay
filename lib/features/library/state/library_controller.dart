import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/franchises.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/models/game_options.dart';

/// Estado da biblioteca. As telas escutam este objeto e se redesenham
/// quando ele chama [notifyListeners].
class LibraryController extends ChangeNotifier {
  LibraryController(this._store);

  final GameStore _store;

  List<Game> _games = [];
  List<SwipeSignal> _signals = [];

  List<Game> get games => List.unmodifiable(_games);
  List<SwipeSignal> get signals => List.unmodifiable(_signals);

  /// As franquias da biblioteca. São refeitas só quando ela muda.
  Franchises get franchises => _franchises ??= Franchises(_games);
  Franchises? _franchises;

  Future<void> load() async {
    _games = await _store.loadGames();
    _signals = await _store.loadSignals();
    _franchises = null;
    notifyListeners();
  }

  Game? byId(String id) {
    for (final game in _games) {
      if (game.id == id) return game;
    }
    return null;
  }

  /// Já existe na biblioteca? Compara pelo id do RAWG ou pelo nome.
  bool contains({int? rawgId, required String name}) {
    final lower = name.trim().toLowerCase();
    return _games.any(
      (g) =>
          (rawgId != null && g.rawgId == rawgId) ||
          g.name.trim().toLowerCase() == lower,
    );
  }

  /// O que está sendo jogado agora.
  List<Game> get playing =>
      _games.where((g) => g.status == GameStatus.jogando).toList();

  /// A lista de Próximos, na ordem em que os jogos entraram.
  List<Game> get upNext =>
      _games.where((g) => g.upNextAt != null).toList()
        ..sort((a, b) => a.upNextAt!.compareTo(b.upNextAt!));

  /// Os que ainda não saíram, por data. Os sem data vão para o fim.
  List<Game> get upcoming {
    final never = DateTime(9999);
    return _games.where((g) => g.isUpcoming()).toList()..sort((a, b) {
      final byDate = (a.releaseDate ?? never).compareTo(b.releaseDate ?? never);
      return byDate != 0
          ? byDate
          : withoutAccents(a.name).compareTo(withoutAccents(b.name));
    });
  }

  /// Tags mais usadas na biblioteca que não estão entre as sugeridas.
  List<String> popularTags({int limit = 4}) {
    final counts = <String, int>{};
    for (final game in _games) {
      for (final tag in game.tags) {
        if (!GameOptions.presetTags.contains(tag)) {
          counts[tag] = (counts[tag] ?? 0) + 1;
        }
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(limit).map((e) => e.key).toList();
  }

  Future<void> add(Game game) async {
    _games = [_afterStatusChange(GameStatus.novo, game), ..._games];
    await _persist();
  }

  Future<void> update(Game game) async {
    final before = byId(game.id)?.status;
    final updated = _afterStatusChange(before, game);
    _games = [for (final g in _games) g.id == game.id ? updated : g];
    await _persist();
    if (updated.status == GameStatus.jogando && updated.status != before) {
      await _markPlayed(updated);
    }
  }

  /// Anota, no gesto que curtiu [game], que ele começou a ser jogado.
  Future<void> _markPlayed(Game game) async {
    final index = _signals.lastIndexWhere(
      (s) =>
          s.liked &&
          (s.gameId == game.id ||
              (s.rawgId != null && s.rawgId == game.rawgId)),
    );
    if (index == -1 || _signals[index].playedAt != null) return;
    _signals = [..._signals]..[index] = _signals[index].played(DateTime.now());
    await _store.saveSignals(_signals);
  }

  /// O que muda junto com o status, venha a mudança do detalhe, do formulário
  /// ou do Escolher.
  Game _afterStatusChange(GameStatus? before, Game game) {
    if (game.status == before) return game;
    // Começar conta como ter jogado hoje. Parar também: até agora era ele que
    // a pessoa jogava. Voltar para Novo é só desfazer um engano.
    final played =
        game.status == GameStatus.jogando ||
        (before == GameStatus.jogando && game.status != GameStatus.novo);
    final now = DateTime.now();
    return game.copyWith(
      statusAt: now,
      lastPlayedAt: played ? now : null,
      leaveUpNext: true,
    );
  }

  Future<void> remove(String id) async {
    _games = _games.where((g) => g.id != id).toList();
    await _persist();
  }

  Future<void> setStatus(String id, GameStatus status) async {
    final game = byId(id);
    if (game == null || game.status == status) return;
    await update(game.copyWith(status: status));
  }

  /// Registra que a pessoa jogou hoje, sem mexer no status.
  Future<void> markPlayed(String id) async {
    final game = byId(id);
    if (game == null) return;
    await update(game.copyWith(lastPlayedAt: DateTime.now()));
  }

  /// O jogo saiu: ele passa a aparecer no Escolher.
  Future<void> markReleased(String id) async {
    final game = byId(id);
    if (game == null) return;
    final now = DateTime.now();
    await update(
      game.copyWith(releaseDate: now, releaseYear: now.year, comingSoon: false),
    );
  }

  Future<void> setEndless(String id, bool endless) async {
    final game = byId(id);
    if (game == null || game.endless == endless) return;
    await update(game.copyWith(endless: endless));
  }

  /// Põe na lista de Próximos (no fim) ou tira dela.
  Future<void> setUpNext(String id, bool upNext) async {
    final game = byId(id);
    if (game == null || (game.upNextAt != null) == upNext) return;
    await update(
      upNext
          ? game.copyWith(upNextAt: DateTime.now())
          : game.copyWith(leaveUpNext: true),
    );
  }

  /// Tira todos da lista de Próximos.
  Future<void> clearUpNext() async {
    _games = [
      for (final game in _games)
        game.upNextAt == null ? game : game.copyWith(leaveUpNext: true),
    ];
    await _persist();
  }

  /// Põe os jogos na franquia [name]. Vazio tira de qualquer uma, e nulo volta
  /// a deixar o app descobrir pelo nome do jogo.
  Future<void> setFranchise(Set<String> ids, String? name) async {
    _games = [
      for (final game in _games)
        ids.contains(game.id) ? game.copyWith(franchise: () => name) : game,
    ];
    await _persist();
  }

  /// Guarda a nota com uma casa decimal, de 1 a 5.
  Future<void> setRating(String id, double rating) async {
    final game = byId(id);
    if (game == null) return;
    final rounded = (rating.clamp(1, 5) * 10).round() / 10;
    await update(game.copyWith(rating: rounded));
  }

  Future<void> setNotes(String id, String notes) async {
    final game = byId(id);
    if (game == null || game.notes == notes) return;
    await update(game.copyWith(notes: notes));
  }

  /// Troca tudo de uma vez, ao restaurar um backup.
  Future<void> replaceAll(List<Game> games, List<SwipeSignal> signals) async {
    _games = [...games];
    _signals = [...signals];
    await _persist();
    await _store.saveSignals(_signals);
  }

  Future<void> recordSignal(SwipeSignal signal) async {
    _signals = [..._signals, signal];
    // Guarda só os últimos 1000 gestos para não crescer sem limite.
    if (_signals.length > 1000) {
      _signals = _signals.sublist(_signals.length - 1000);
    }
    await _store.saveSignals(_signals);
  }

  /// Apaga um gesto que a pessoa desfez.
  Future<void> forgetSignal(SwipeSignal signal) async {
    _signals = _signals.where((s) => !identical(s, signal)).toList();
    await _store.saveSignals(_signals);
  }

  Future<void> _persist() async {
    _franchises = null;
    notifyListeners();
    await _store.saveGames(_games);
  }
}

/// Deixa o [LibraryController] disponível para qualquer tela abaixo dele.
class LibraryScope extends InheritedNotifier<LibraryController> {
  const LibraryScope({
    super.key,
    required LibraryController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Lê o controller e redesenha o widget quando a biblioteca mudar.
  static LibraryController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LibraryScope>()!.notifier!;

  /// Lê o controller sem se inscrever (use dentro de callbacks).
  static LibraryController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LibraryScope>()!.notifier!;
}

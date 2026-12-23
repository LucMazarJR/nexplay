import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/data/game_store.dart';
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

  Future<void> load() async {
    _games = await _store.loadGames();
    _signals = await _store.loadSignals();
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

  int countByStatus(GameStatus status) =>
      _games.where((g) => g.status == status).length;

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
    _games = [game, ..._games];
    await _persist();
  }

  Future<void> update(Game game) async {
    // Passar para Jogando conta como ter jogado hoje, venha a mudança do
    // detalhe, do formulário ou do Descobrir.
    final started =
        game.status == GameStatus.jogando &&
        byId(game.id)?.status != GameStatus.jogando;
    final updated = started
        ? game.copyWith(lastPlayedAt: DateTime.now())
        : game;
    _games = [for (final g in _games) g.id == game.id ? updated : g];
    await _persist();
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

  /// "Jogar agora": vai para Jogando (se já não estiver) e marca o dia.
  Future<void> playNow(String id) async {
    final game = byId(id);
    if (game == null) return;
    await update(
      game.copyWith(status: GameStatus.jogando, lastPlayedAt: DateTime.now()),
    );
  }

  Future<void> setRating(String id, int rating) async {
    final game = byId(id);
    if (game == null) return;
    await update(game.copyWith(rating: rating.clamp(1, 5)));
  }

  Future<void> setNotes(String id, String notes) async {
    final game = byId(id);
    if (game == null || game.notes == notes) return;
    await update(game.copyWith(notes: notes));
  }

  Future<void> recordSignal(SwipeSignal signal) async {
    _signals = [..._signals, signal];
    // Guarda só os últimos 500 gestos para não crescer sem limite.
    if (_signals.length > 500) {
      _signals = _signals.sublist(_signals.length - 500);
    }
    await _store.saveSignals(_signals);
  }

  Future<void> _persist() async {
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

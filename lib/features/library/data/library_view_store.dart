import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/library_filter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Como a pessoa deixou a Biblioteca: ordenação e filtros.
typedef LibraryView = ({LibrarySort sort, LibraryFilter filter});

/// Lembra a ordenação e os filtros entre aberturas do app.
class LibraryViewStore {
  const LibraryViewStore(this._prefs);

  final SharedPreferences _prefs;

  static const _key = 'library.view.v1';
  static const LibraryView _initial = (
    sort: LibrarySort.recentes,
    filter: LibraryFilter(),
  );

  /// Dado salvo inválido vira o padrão, em vez de erro.
  LibraryView load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return _initial;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return _initial;
      return (
        sort: LibrarySort.values.asNameMap()[json['sort']] ?? _initial.sort,
        filter: LibraryFilter.fromJson(json),
      );
    } on FormatException {
      return _initial;
    }
  }

  Future<void> save(LibraryView view) => _prefs.setString(
    _key,
    jsonEncode({'sort': view.sort.name, ...view.filter.toJson()}),
  );
}

/// Entrega o [LibraryViewStore] para a Biblioteca. Sem ele (nos testes, por
/// exemplo) a tela funciona igual, só não lembra as escolhas.
class LibraryViewScope extends InheritedWidget {
  const LibraryViewScope({
    super.key,
    required this.store,
    required super.child,
  });

  final LibraryViewStore? store;

  /// Lê sem se inscrever, porque o store não muda durante o uso.
  static LibraryViewStore? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LibraryViewScope>()?.store;

  @override
  bool updateShouldNotify(LibraryViewScope oldWidget) =>
      store != oldWidget.store;
}

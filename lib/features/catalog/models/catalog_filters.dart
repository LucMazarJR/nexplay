import 'package:material_ui/material_ui.dart';

/// Época de lançamento usada nos filtros.
enum ReleasePeriod {
  ultimos60Dias('Últimos 60 dias'),
  ultimos12Meses('Últimos 12 meses'),
  ultimos5Anos('Últimos 5 anos'),
  antesDe2010('Antes de 2010');

  const ReleasePeriod(this.label);

  final String label;

  /// Intervalo no formato da API: "2025-12-23,2026-12-23".
  String dates(DateTime today) {
    final DateTime(:year, :month, :day) = today;
    // DateTime ajusta sozinho dias negativos: 10 de março - 60 dias funciona.
    return switch (this) {
      ultimos60Dias => _range(DateTime(year, month, day - 60), today),
      ultimos12Meses => _range(DateTime(year - 1, month, day), today),
      ultimos5Anos => _range(DateTime(year - 5, month, day), today),
      antesDe2010 => _range(DateTime(1950), DateTime(2009, 12, 31)),
    };
  }

  static String _range(DateTime from, DateTime to) =>
      '${_isoDay(from)},${_isoDay(to)}';

  static String _isoDay(DateTime date) =>
      date.toIso8601String().substring(0, 10);
}

/// Filtros da busca online. Um campo nulo quer dizer "qualquer".
@immutable
class CatalogFilters {
  const CatalogFilters({this.platform, this.genre, this.period});

  /// Família de plataforma, como em `RawgMappings.platformIds`.
  final String? platform;

  /// Gênero em português, como em `RawgMappings.genres`.
  final String? genre;

  final ReleasePeriod? period;

  bool get isEmpty => platform == null && genre == null && period == null;

  /// "PC · RPG · Últimos 5 anos"
  String get summary =>
      [platform, genre, period?.label].whereType<String>().join(' · ');

  @override
  bool operator ==(Object other) =>
      other is CatalogFilters &&
      other.platform == platform &&
      other.genre == genre &&
      other.period == period;

  @override
  int get hashCode => Object.hash(platform, genre, period);
}

const List<String> _months = [
  'jan.',
  'fev.',
  'mar.',
  'abr.',
  'mai.',
  'jun.',
  'jul.',
  'ago.',
  'set.',
  'out.',
  'nov.',
  'dez.',
];

/// "12 set." (ou "12 set. 2025" se não for do ano atual).
String formatShortDate(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final base = '${date.day} ${_months[date.month - 1]}';
  return date.year == today.year ? base : '$base ${date.year}';
}

/// "18 fev. 2027", "Em 2027" ou "Ainda sem data", para o que não saiu.
String formatRelease(DateTime? date) {
  if (date == null) return 'Ainda sem data';
  // O RAWG põe o último dia do ano quando só o ano foi anunciado.
  final onlyYear = date.month == 12 && date.day == 31;
  return onlyYear ? 'Em ${date.year}' : formatShortDate(date);
}

/// "há 3 semanas", "há 2 meses"... usado no Escolher.
String formatTimeAgo(DateTime date, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(date);
  final days = diff.inDays;
  if (days < 1) return 'desde hoje';
  if (days == 1) return 'há 1 dia';
  if (days < 7) return 'há $days dias';
  if (days < 30) {
    final weeks = days ~/ 7;
    return weeks == 1 ? 'há 1 semana' : 'há $weeks semanas';
  }
  if (days < 365) {
    final months = days ~/ 30;
    return months == 1 ? 'há 1 mês' : 'há $months meses';
  }
  final years = days ~/ 365;
  return years == 1 ? 'há 1 ano' : 'há $years anos';
}

/// Nota com uma casa: "4,0", "3,2".
String formatRating(double rating) =>
    rating.toStringAsFixed(1).replaceAll('.', ',');

/// Minúsculas e sem acentos, para comparar sem se preocupar com digitação.
String withoutAccents(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}

/// "Hades", "Hades e Celeste", "Hades, Celeste e Tunic".
String joinNames(List<String> names) => names.length == 1
    ? names.single
    : '${names.take(names.length - 1).join(', ')} e ${names.last}';

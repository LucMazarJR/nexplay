/// Um número que parece sorteado, mas é sempre o mesmo para o mesmo texto.
/// O `hashCode` do Dart não promete ser igual entre execuções.
int stableHash(String text) {
  // FNV-1a.
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash;
}

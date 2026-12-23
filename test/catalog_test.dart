import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';

void main() {
  group('capa do RAWG', () {
    String? cover(Object? url) => RawgClient.parseGame({
      'id': 1,
      'name': 'Hollow Knight',
      'background_image': url,
    }).imageUrl;

    test('pede a versão reduzida, uma vez só', () {
      const small = 'https://media.rawg.io/media/resize/640/-/games/a/b.jpg';
      expect(cover('https://media.rawg.io/media/games/a/b.jpg'), small);
      expect(cover(small), small);
    });

    test('aceita URL ausente ou de outro formato', () {
      expect(cover(null), isNull);
      expect(cover(''), isNull);
      expect(cover(42), isNull);
      expect(
        cover('https://media.rawg.io/media/screenshots/a.jpg'),
        'https://media.rawg.io/media/screenshots/a.jpg',
      );
    });
  });
}

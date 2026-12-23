import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/response_cache.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('nexplay_cache'));
  tearDown(() => folder.deleteSync(recursive: true));

  const releases = CatalogFilters(period: ReleasePeriod.ultimos60Dias);

  group('RawgClient com cache', () {
    late List<Uri> calls;
    late DateTime today;
    http.Response Function() answer = () => http.Response('{}', 200);

    RawgClient client() => RawgClient(
      apiKey: 'segredo',
      cache: ResponseCache(folder),
      now: () => today,
      httpClient: MockClient((request) async {
        calls.add(request.url);
        return answer();
      }),
    );

    setUp(() {
      calls = [];
      today = DateTime.now();
      answer = () => http.Response(
        jsonEncode({
          'results': [
            {'id': 1, 'name': 'Pokémon', 'background_image': 'https://a/b.jpg'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    test('não repete o pedido por alguns dias, nem ao abrir de novo', () async {
      await client().popular(releases);
      // No outro dia o intervalo de datas é outro, mas a lista ainda serve.
      today = today.add(const Duration(days: 1));
      final page = await client().popular(releases);
      expect(page.games.single.name, 'Pokémon');
      expect(calls, hasLength(1));

      today = today.add(const Duration(days: 3));
      await client().popular(releases);
      expect(calls, hasLength(2));
    });

    test('outra página ou outro filtro é outro pedido', () async {
      await client().popular(releases);
      await client().popular(releases, page: 2);
      await client().popular(const CatalogFilters());
      await client().search('Pokémon');
      expect(calls, hasLength(4));
    });

    test('sem internet ou sem cota, usa a resposta vencida', () async {
      await client().popular(releases);
      today = today.add(const Duration(days: 30));

      answer = () => throw const SocketException('sem rede');
      expect((await client().popular(releases)).games, hasLength(1));
      answer = () => http.Response('{"error": "API limit reached"}', 401);
      expect((await client().popular(releases)).games, hasLength(1));

      // Sem nada guardado, explica o que houve.
      expect(
        client().search('celeste'),
        throwsA(
          isA<RawgException>().having(
            (e) => e.message,
            'aviso',
            contains('limite'),
          ),
        ),
      );
    });

    test('erro não fica guardado, e a chave não vai para o disco', () async {
      answer = () => http.Response('ops', 200);
      await expectLater(
        client().popular(releases),
        throwsA(isA<RawgException>()),
      );
      expect(folder.listSync(), isEmpty);

      answer = () => http.Response('{"results": []}', 200);
      await client().popular(releases);
      final file = folder.listSync().single as File;
      expect(
        utf8.decode(gzip.decode(file.readAsBytesSync())),
        '{"results": []}',
      );
      expect(file.path, isNot(contains('segredo')));
    });
  });

  test('arquivo estragado conta como não ter', () async {
    final cache = ResponseCache(folder);
    await cache.write('a', 'oi');
    (folder.listSync().single as File).writeAsStringSync('lixo');
    expect(await cache.read('a'), isNull);
  });

  test('passou do limite, apaga os mais antigos', () async {
    final cache = ResponseCache(folder, maxFiles: 2);
    for (final (index, key) in ['a', 'b', 'c'].indexed) {
      await cache.write(key, key);
      final newest = folder.listSync().whereType<File>().last;
      // Garante datas diferentes sem esperar.
      if (index == 0) {
        newest.setLastModifiedSync(
          DateTime.now().subtract(const Duration(days: 1)),
        );
      }
    }
    expect(await cache.read('a'), isNull);
    expect((await cache.read('b'))?.body, 'b');
    expect((await cache.read('c'))?.body, 'c');
  });
}

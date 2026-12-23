import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';

import 'helpers.dart';

/// Um jogo no formato da resposta do RAWG.
Map<String, dynamic> rawgGame(int id, String name, {String genre = 'action'}) =>
    {
      'id': id,
      'name': name,
      'genres': [
        {'slug': genre},
      ],
    };

http.Response rawgResponse(List<Map<String, dynamic>> games) => http.Response(
  jsonEncode({'results': games}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> openDiscover(WidgetTester tester) async {
  await tester.tap(find.text('Descobrir'));
  await tester.pumpAndSettle();
}

void main() {
  group('jogos novos', () {
    testWidgets('trocar o filtro no meio da carga ignora a resposta antiga', (
      tester,
    ) async {
      final slow = Completer<http.Response>();
      final catalog = RawgClient(
        apiKey: 'teste',
        httpClient: MockClient((request) async {
          final platform = request.url.queryParameters['parent_platforms'];
          if (platform == null) return slow.future;
          return rawgResponse([rawgGame(2, 'Jogo do Switch')]);
        }),
      );
      await pumpApp(tester, catalog: catalog);
      await openDiscover(tester);
      await tester.tap(find.text('Jogos novos'));
      await tester.pump();

      // Ainda carregando sem filtro: escolhe Switch.
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);

      slow.complete(rawgResponse([rawgGame(1, 'Jogo sem filtro')]));
      await tester.pumpAndSettle();
      expect(find.text('Jogo do Switch'), findsOneWidget);
      expect(find.text('Jogo sem filtro'), findsNothing);
    });
  });
}

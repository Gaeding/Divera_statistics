import 'dart:io';

import 'package:divera_stats/services/divera_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final body = File('test/fixtures/pull_all_response.json').readAsStringSync();

  test('ruft pull/all mit Accesskey auf und parst die Antwort', () async {
    late Uri requested;
    final service = DiveraService(
      accessKey: 'geheim',
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(body, 200);
      }),
    );

    String? raw;
    final result = await service.fetchPull(onRawBody: (b) => raw = b);

    expect(requested.path, '/api/v2/pull/all');
    expect(requested.queryParameters['accesskey'], 'geheim');
    expect(result.alarms, hasLength(3));
    expect(raw, body);
  });

  test('ungültiger Key ergibt eine verständliche Fehlermeldung', () async {
    final service = DiveraService(
      accessKey: 'falsch',
      client: MockClient((_) async => http.Response('{}', 403)),
    );
    await expectLater(
      service.fetchPull(),
      throwsA(isA<DiveraApiException>()
          .having((e) => e.statusCode, 'statusCode', 403)
          .having((e) => e.message, 'message', 'API-Key ungültig oder abgelaufen')),
    );
  });

  test('Fehlermeldungen enthalten nie den Accesskey', () async {
    final service = DiveraService(
      accessKey: 'super-geheim',
      client: MockClient((request) async => throw http.ClientException('boom', request.url)),
    );
    try {
      await service.fetchPull();
      fail('Exception erwartet');
    } on DiveraApiException catch (e) {
      expect(e.toString(), isNot(contains('super-geheim')));
    }
  });

  test('success=false wird als Fehler gemeldet', () async {
    final service = DiveraService(
      accessKey: 'k',
      client: MockClient((_) async => http.Response('{"success": false}', 200)),
    );
    await expectLater(service.fetchPull(), throwsA(isA<DiveraApiException>()));
  });

  test('kein JSON wird als Fehler gemeldet', () async {
    final service = DiveraService(
      accessKey: 'k',
      client: MockClient((_) async => http.Response('<html>', 200)),
    );
    await expectLater(service.fetchPull(), throwsA(isA<DiveraApiException>()));
  });

  test('onRawBody wird ohne Debug-Modus nicht benötigt', () async {
    final service = DiveraService(
      accessKey: 'k',
      client: MockClient((_) async => http.Response(body, 200)),
    );
    expect((await service.fetchPull()).alarms, isNotEmpty);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:divera_stats/services/divera_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixture = jsonDecode(File('test/fixtures/pull_all_response.json').readAsStringSync());

  test('liest gültige Alarme, neueste zuerst', () {
    final result = parsePullResponse(fixture);
    expect(result.alarms.map((a) => a.id), [9003, 9002, 9001]);
    expect(result.alarms.last.title, 'FEU 2 - Zimmerbrand');
    expect(result.alarms.last.myStatusId, 501);
  });

  test('ordnet Alarme und Status der Einheit zu', () {
    final result = parsePullResponse(fixture);
    expect(result.unit, 'Feuerwehr Musterstadt');
    expect(result.alarms.map((a) => a.unit).toSet(), {'Feuerwehr Musterstadt'});
    expect(result.statuses.map((s) => s.unit).toSet(), {'Feuerwehr Musterstadt'});
  });

  test('zählt verworfene Einträge (ohne Datum oder kein Objekt)', () {
    expect(parsePullResponse(fixture).skippedAlarms, 2);
  });

  test('liest Status-Definitionen der Einheit inklusive Sortierung', () {
    final statuses = parsePullResponse(fixture).statuses;
    final byId = {for (final s in statuses) s.id: s};
    expect(byId.keys, unorderedEquals([501, 502, 503]));
    expect(byId[501]!.name, '3 Min');
    expect(byId[501]!.colorHex, '4CAF50', reason: '# wird entfernt');
    expect(byId[502]!.sorting, 0);
    expect(byId[501]!.sorting, 1);
    expect(byId[503]!.sorting, 2);
  });

  test('übersteht leere oder unerwartete Antworten', () {
    for (final input in [
      null,
      'text',
      <String, dynamic>{},
      {'data': []},
      {
        'data': {
          'alarm': {'items': []}
        }
      }
    ]) {
      final result = parsePullResponse(input);
      expect(result.alarms, isEmpty);
      expect(result.statuses, isEmpty);
    }
  });
}

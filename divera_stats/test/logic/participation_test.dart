import 'package:divera_stats/logic/participation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  final alarms = [
    alarm(id: 1, status: 501, date: DateTime(2025, 12, 1)),
    alarm(id: 2, status: 0, date: DateTime(2025, 12, 2)),
    alarm(id: 3, status: 502, date: DateTime(2026, 2, 1)),
    alarm(id: 4, status: 503, date: DateTime(2026, 3, 1)),
  ];

  test('Quote über alle Einsätze, fehlende Rückmeldung zählt nicht als Zusage', () {
    final p = Participation.of(alarms, {501, 502});
    expect([p.attended, p.total, p.percent], [2, 4, 50]);
    expect(Participation.of([], {501}).percent, 0);
  });

  test('je Monat chronologisch, Monate ohne Einsätze fehlen', () {
    final months = Participation.byMonth(alarms, {501, 502});
    expect(months.keys.map((m) => m.shortLabel), ['12/25', '02/26', '03/26']);
    expect(months.values.map((p) => p.percent), [50, 100, 0]);
    expect(Participation.byMonth(alarms, {501}, last: 2).keys.map((m) => m.shortLabel), ['02/26', '03/26']);
  });
}

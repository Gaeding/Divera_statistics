import 'package:divera_stats/logic/alarm_filter.dart';
import 'package:divera_stats/logic/keyword_category.dart';
import 'package:divera_stats/logic/timeframe.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  final now = DateTime(2026, 6, 10, 12);
  final alarms = [
    alarm(id: 1, title: 'FEU 2', date: DateTime(2026, 6, 9), status: 501),
    alarm(id: 2, title: 'FEU BMA', date: DateTime(2026, 6, 1), status: 502),
    alarm(id: 3, title: 'TH 1', date: DateTime(2025, 1, 1), status: 0),
    alarm(id: 4, title: 'MITHILFE RD', date: DateTime(2026, 6, 10), status: 72063),
  ];

  List<int> ids(AlarmFilter f) => f.apply(alarms, now).map((a) => a.id).toList();

  test('ohne Filter werden alle Alarme geliefert, auch unbekannte Status', () {
    expect(ids(const AlarmFilter()), [1, 2, 3, 4]);
  });

  test('Zeitraum', () {
    expect(ids(const AlarmFilter(timeframe: Timeframe.week)), [1, 4]);
    expect(ids(const AlarmFilter(timeframe: Timeframe.month)), [1, 2, 4]);
  });

  test('Kategorie-Filter zählt wie das Diagramm', () {
    expect(ids(const AlarmFilter(keyword: KeywordSelection.category(KeywordCategory.feu))), [1]);
    expect(ids(const AlarmFilter(keyword: KeywordSelection.category(KeywordCategory.bma))), [2]);
    expect(ids(const AlarmFilter(keyword: KeywordSelection.category(KeywordCategory.th))), [3]);
  });

  test('exaktes Stichwort', () {
    expect(ids(const AlarmFilter(keyword: KeywordSelection.exact('TH 1'))), [3]);
  });

  test('Status-Filter schließt nur abgewählte IDs aus', () {
    expect(ids(const AlarmFilter(excludedStatusIds: {0, 501})), [2, 4]);
  });

  test('Filter lassen sich kombinieren', () {
    expect(
      ids(const AlarmFilter(
        timeframe: Timeframe.month,
        keyword: KeywordSelection.category(KeywordCategory.other),
        excludedStatusIds: {0},
      )),
      [4],
    );
  });

  test('availableKeywords: Alle, Kategorien, dann Stichworte alphabetisch', () {
    final labels = AlarmFilter.availableKeywords(alarms).map((k) => k.label).toList();
    expect(labels, ['Alle Stichworte', 'FEU', 'TH', 'BMA', 'FEU 2', 'FEU BMA', 'MITHILFE RD', 'TH 1']);
  });
}

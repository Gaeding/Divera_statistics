import 'package:divera_stats/logic/timeframe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromKey liest gespeicherte Werte und fällt auf Woche zurück', () {
    expect(Timeframe.fromKey('month'), Timeframe.month);
    expect(Timeframe.fromKey('all'), Timeframe.all);
    expect(Timeframe.fromKey(null), Timeframe.week);
    expect(Timeframe.fromKey('quatsch'), Timeframe.week);
  });

  test('Monat ist kalendarisch statt pauschal 30 Tage', () {
    expect(Timeframe.month.start(DateTime(2026, 3, 15, 10)), DateTime(2026, 2, 15, 10));
    expect(Timeframe.month.start(DateTime(2026, 1, 10)), DateTime(2025, 12, 10));
  });

  test('Monatsende wird auf den letzten Tag des Vormonats begrenzt', () {
    expect(Timeframe.month.start(DateTime(2026, 3, 31)), DateTime(2026, 2, 28));
    expect(Timeframe.month.start(DateTime(2028, 3, 31)), DateTime(2028, 2, 29));
  });

  test('Jahr berücksichtigt Schaltjahre', () {
    expect(Timeframe.year.start(DateTime(2028, 2, 29)), DateTime(2027, 2, 28));
    expect(Timeframe.year.start(DateTime(2026, 7, 1)), DateTime(2025, 7, 1));
  });

  test('contains', () {
    final now = DateTime(2026, 6, 10, 12);
    expect(Timeframe.last24h.contains(DateTime(2026, 6, 9, 13), now), isTrue);
    expect(Timeframe.last24h.contains(DateTime(2026, 6, 9, 11), now), isFalse);
    expect(Timeframe.week.contains(DateTime(2026, 6, 4), now), isTrue);
    expect(Timeframe.week.contains(DateTime(2026, 6, 2), now), isFalse);
    expect(Timeframe.all.contains(DateTime(1990), now), isTrue);
  });
}

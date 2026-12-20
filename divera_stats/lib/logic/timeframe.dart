/// Zeiträume für die Einsatzliste und die Statistik.
enum Timeframe {
  last24h('24h', 'Letzte 24 Stunden', 'Letzte 24h'),
  week('week', 'Letzte 7 Tage', 'Letzte Woche'),
  month('month', 'Letzter Monat', 'Letzter Monat'),
  year('year', 'Letztes Jahr', 'Letztes Jahr'),
  all('all', 'Alle Einsätze', 'Alle');

  /// Schlüssel, unter dem der Zeitraum in SharedPreferences gespeichert wird.
  final String key;
  final String label;
  final String shortLabel;

  const Timeframe(this.key, this.label, this.shortLabel);

  static Timeframe fromKey(String? key, {Timeframe fallback = Timeframe.week}) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return fallback;
  }

  /// Beginn des Zeitraums relativ zu [now], oder `null` für „alle“.
  ///
  /// Monat und Jahr sind kalendarisch (z. B. 15.03. → ab 15.02.), nicht pauschal
  /// 30 bzw. 365 Tage. Ein Tag, den es im Vormonat nicht gibt, wird auf dessen
  /// letzten Tag begrenzt (31.03. → 28./29.02.).
  DateTime? start(DateTime now) {
    switch (this) {
      case Timeframe.last24h:
        return now.subtract(const Duration(hours: 24));
      case Timeframe.week:
        return now.subtract(const Duration(days: 7));
      case Timeframe.month:
        return _shiftMonths(now, -1);
      case Timeframe.year:
        return _shiftMonths(now, -12);
      case Timeframe.all:
        return null;
    }
  }

  bool contains(DateTime date, DateTime now) {
    final from = start(now);
    return from == null || date.isAfter(from);
  }

  static DateTime _shiftMonths(DateTime d, int months) {
    final firstOfTarget = DateTime(d.year, d.month + months, 1);
    final lastDay = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
    final day = d.day > lastDay ? lastDay : d.day;
    return DateTime(firstOfTarget.year, firstOfTarget.month, day, d.hour, d.minute, d.second, d.millisecond);
  }
}

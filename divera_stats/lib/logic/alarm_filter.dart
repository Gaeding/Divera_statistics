import '../models/alarm_model.dart';
import 'keyword_category.dart';
import 'timeframe.dart';

/// Auswahl im Stichwort-Filter: entweder eine Kategorie oder ein exaktes Stichwort.
class KeywordSelection {
  final KeywordCategory? category;
  final String? exactTitle;

  const KeywordSelection.all()
      : category = null,
        exactTitle = null;
  const KeywordSelection.category(KeywordCategory this.category) : exactTitle = null;
  const KeywordSelection.exact(String this.exactTitle) : category = null;

  bool get isAll => category == null && exactTitle == null;

  bool matches(Alarm alarm, KeywordCatalog catalog) {
    if (category != null) return catalog.categoryOf(alarm.title) == category;
    if (exactTitle != null) return alarm.title.trim() == exactTitle;
    return true;
  }

  String get label => category?.label ?? exactTitle ?? 'Alle Stichworte';

  @override
  bool operator ==(Object other) =>
      other is KeywordSelection && other.category == category && other.exactTitle == exactTitle;

  @override
  int get hashCode => Object.hash(category, exactTitle);
}

/// Kombinierter Filter aus Zeitraum, Stichwort und Status.
///
/// Der Status-Filter speichert die *ausgeschlossenen* IDs. So bleiben Einsätze
/// mit unbekannten oder neuen Status-IDs standardmäßig sichtbar.
class AlarmFilter {
  final Timeframe timeframe;
  final KeywordSelection keyword;
  final Set<int> excludedStatusIds;

  /// Name der Einheit, `''` für Einsätze ohne Zuordnung, `null` für alle.
  final String? unit;

  /// Kategorien, nach denen [keyword] zuordnet.
  final KeywordCatalog catalog;

  const AlarmFilter({
    this.timeframe = Timeframe.all,
    this.keyword = const KeywordSelection.all(),
    this.excludedStatusIds = const {},
    this.unit,
    this.catalog = KeywordCatalog.defaults,
  });

  AlarmFilter copyWith({
    Timeframe? timeframe,
    KeywordSelection? keyword,
    Set<int>? excludedStatusIds,
    KeywordCatalog? catalog,
  }) {
    return AlarmFilter(
      timeframe: timeframe ?? this.timeframe,
      keyword: keyword ?? this.keyword,
      excludedStatusIds: excludedStatusIds ?? this.excludedStatusIds,
      unit: unit,
      catalog: catalog ?? this.catalog,
    );
  }

  bool matches(Alarm alarm, DateTime now) {
    return (unit == null || alarm.unit == unit) &&
        timeframe.contains(alarm.date, now) &&
        keyword.matches(alarm, catalog) &&
        !excludedStatusIds.contains(alarm.myStatusId);
  }

  List<Alarm> apply(Iterable<Alarm> alarms, DateTime now) => alarms.where((a) => matches(a, now)).toList();

  /// Auswählbare Einheiten, alphabetisch und zuletzt `''` für Einsätze ohne
  /// Zuordnung. Leer, solange es nur eine Einheit gibt und nichts zu trennen ist.
  static List<String> availableUnits(Iterable<Alarm> alarms) {
    final units = alarms.map((a) => a.unit).toSet();
    final named = units.where((u) => u.isNotEmpty).toList()..sort();
    if (named.length < 2) return const [];
    return [...named, if (units.contains('')) ''];
  }

  /// Verfügbare Stichwort-Auswahlen: Kategorien zuerst, dann alle vorkommenden
  /// Stichworte alphabetisch.
  static List<KeywordSelection> availableKeywords(
    Iterable<Alarm> alarms, [
    KeywordCatalog catalog = KeywordCatalog.defaults,
  ]) {
    final titles = alarms.map((a) => a.title.trim()).where((t) => t.isNotEmpty).toSet().toList()..sort();
    return [
      const KeywordSelection.all(),
      for (final c in catalog.categories) KeywordSelection.category(c),
      for (final t in titles) KeywordSelection.exact(t),
    ];
  }
}

/// Repräsentiert einen einzelnen DIVERA 24/7 Einsatz/Alarm.
///
/// Die Klasse ist bewusst frei von Flutter-Abhängigkeiten, damit Parsing und
/// Statistik ohne Widget-Umgebung getestet werden können. Farben und Labels für
/// den eigenen Status liefert der [StatusCatalog].
class Alarm {
  /// Status-ID für „keine Rückmeldung“ (DIVERA liefert dann 0 oder nichts).
  static const int noResponseStatusId = 0;

  final int id;
  final String title;
  final String text;
  final DateTime date;
  final String address;

  /// Eigene Rückmeldung/Status-ID aus DIVERA (`ucr_self_status_id`).
  final int myStatusId;

  /// Name der DIVERA-Einheit, aus der der Alarm stammt. Leer, wenn unbekannt
  /// (z. B. Einsätze aus älteren App-Versionen oder Backups).
  final String unit;

  const Alarm({
    required this.id,
    required this.title,
    required this.text,
    required this.date,
    required this.address,
    required this.myStatusId,
    this.unit = '',
  });

  /// Erstellt einen Alarm aus einem Eintrag der DIVERA API (`data.alarm.items`).
  ///
  /// Gibt `null` zurück, wenn ID oder Zeitstempel fehlen oder ungültig sind.
  /// Früher wurde in diesem Fall `DateTime.now()` eingesetzt, was die
  /// Statistik still verfälscht hat.
  static Alarm? fromDiveraJson(Map<String, dynamic> json) {
    final id = _parseInt(json['id']);
    final dateSeconds = _parseInt(json['date']);
    if (id <= 0 || dateSeconds <= 0) return null;

    return Alarm(
      id: id,
      title: _parseString(json['title'], fallback: 'Kein Stichwort'),
      text: _parseString(json['text']),
      date: DateTime.fromMillisecondsSinceEpoch(dateSeconds * 1000),
      address: _parseString(json['address']),
      myStatusId: _parseInt(json['ucr_self_status_id']),
    );
  }

  /// Wandelt das Objekt in ein Map-Format für die SQLite-Datenbank um.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'text': text,
      'date': date.millisecondsSinceEpoch,
      'address': address,
      'myStatusId': myStatusId,
      'unit': unit,
    };
  }

  /// Erstellt ein `Alarm`-Objekt aus einem SQLite-Eintrag.
  factory Alarm.fromMap(Map<String, dynamic> map) {
    return Alarm(
      id: map['id'] as int,
      title: (map['title'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      address: (map['address'] as String?) ?? '',
      myStatusId: (map['myStatusId'] as int?) ?? noResponseStatusId,
      unit: (map['unit'] as String?) ?? '',
    );
  }

  Alarm copyWith({String? text, String? address, String? unit}) {
    return Alarm(
      id: id,
      title: title,
      text: text ?? this.text,
      date: date,
      address: address ?? this.address,
      myStatusId: myStatusId,
      unit: unit ?? this.unit,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Alarm &&
      other.id == id &&
      other.title == title &&
      other.text == text &&
      other.date == date &&
      other.address == address &&
      other.myStatusId == myStatusId &&
      other.unit == unit;

  @override
  int get hashCode => Object.hash(id, title, text, date, address, myStatusId, unit);

  @override
  String toString() => 'Alarm($id, $title, $date, status: $myStatusId)';

  static int _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _parseString(Object? value, {String fallback = ''}) {
    if (value == null) return fallback;
    final s = value.toString();
    return s.isEmpty ? fallback : s;
  }
}

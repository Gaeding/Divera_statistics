import 'package:divera_stats/models/alarm_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Alarm.fromDiveraJson', () {
    test('liest Zeitstempel in Sekunden und alle Felder', () {
      final a = Alarm.fromDiveraJson({
        'id': 42,
        'title': 'FEU 2',
        'text': 'Text',
        'address': 'Weg 1',
        'date': 1735725600,
        'ucr_self_status_id': 501,
      })!;
      expect(a.id, 42);
      expect(a.title, 'FEU 2');
      expect(a.text, 'Text');
      expect(a.address, 'Weg 1');
      expect(a.date, DateTime.fromMillisecondsSinceEpoch(1735725600 * 1000));
      expect(a.myStatusId, 501);
    });

    test('akzeptiert Zahlen als Strings', () {
      final a = Alarm.fromDiveraJson({'id': '7', 'date': '1735725600', 'ucr_self_status_id': '3'})!;
      expect(a.id, 7);
      expect(a.myStatusId, 3);
    });

    test('setzt Standardwerte für fehlende Texte', () {
      final a = Alarm.fromDiveraJson({'id': 1, 'date': 1735725600, 'title': null})!;
      expect(a.title, 'Kein Stichwort');
      expect(a.text, '');
      expect(a.address, '');
      expect(a.myStatusId, Alarm.noResponseStatusId);
    });

    test('verwirft Einträge ohne Datum statt DateTime.now() einzusetzen', () {
      expect(Alarm.fromDiveraJson({'id': 1}), isNull);
      expect(Alarm.fromDiveraJson({'id': 1, 'date': 0}), isNull);
      expect(Alarm.fromDiveraJson({'id': 1, 'date': 'abc'}), isNull);
    });

    test('verwirft Einträge ohne gültige ID', () {
      expect(Alarm.fromDiveraJson({'date': 1735725600}), isNull);
      expect(Alarm.fromDiveraJson({'id': 0, 'date': 1735725600}), isNull);
    });
  });

  test('toMap und fromMap sind verlustfrei', () {
    final a = Alarm(
      id: 5,
      title: 'TH 1',
      text: 'x',
      date: DateTime(2026, 3, 4, 5, 6),
      address: 'y',
      myStatusId: 9,
    );
    expect(Alarm.fromMap(a.toMap()), a);
  });

  test('fromMap verträgt NULL-Werte aus alten Datenbankversionen', () {
    final a = Alarm.fromMap({
      'id': 1,
      'title': null,
      'text': null,
      'date': 0,
      'address': null,
      'myStatusId': null,
    });
    expect(a.title, '');
    expect(a.myStatusId, 0);
  });
}

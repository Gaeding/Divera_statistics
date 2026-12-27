import 'dart:convert';

import 'package:divera_stats/models/status_definition.dart';
import 'package:divera_stats/services/backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  test('Status-Definitionen überstehen Export und Import, ältere Backups haben keine', () {
    const statuses = [StatusDefinition(id: 501, name: '3 Min', colorHex: '4CAF50', sorting: 2, unit: 'FF')];
    expect(BackupCodec.decodeStatuses(BackupCodec.encode([alarm(id: 1)], statuses: statuses)), statuses);
    expect(BackupCodec.decodeStatuses('[{"id": 1, "date": 1700000000000}]'), isEmpty);
  });

  test('Einheit übersteht Export und Import', () {
    final decoded = BackupCodec.decode(BackupCodec.encode([alarm(id: 1, unit: 'THW'), alarm(id: 2)]));
    expect(decoded.map((a) => a.unit), ['THW', '']);
  });

  final date = DateTime(2026, 5, 17, 14, 30);

  test('Export enthält weder Adresse noch Einsatztext', () {
    final json = BackupCodec.encode([
      alarm(id: 1, date: date, text: 'Patient Max Mustermann, Hauptstr. 5', address: 'Hauptstr. 5'),
    ]);
    expect(json, isNot(contains('Hauptstr')));
    expect(json, isNot(contains('Mustermann')));
    final entry = ((jsonDecode(json) as Map)['alarms'] as List).single as Map;
    expect(entry.keys, unorderedEquals(['id', 'title', 'date', 'statusId']));
  });

  test('Export → Import ergibt dieselben Daten (ohne Text/Adresse)', () {
    final original = [alarm(id: 1, date: date, status: 501, text: 'x', address: 'y')];
    final restored = BackupCodec.decode(BackupCodec.encode(original));
    expect(restored.single, original.single.copyWith(text: '', address: ''));
  });

  test('Import des alten Formats (v1) liest das Datum korrekt in Millisekunden', () {
    // Bis v1.1.0 wurde `date` in Millisekunden exportiert, beim Import aber als
    // Sekunden interpretiert – die Einsätze landeten im Jahr ~58000.
    final v1 = jsonEncode([
      {
        'id': 7,
        'title': 'BMA',
        'text': 'alt',
        'date': date.millisecondsSinceEpoch,
        'address': '',
        'ucr_self_status_id': 501,
      },
    ]);
    final restored = BackupCodec.decode(v1).single;
    expect(restored.date, date);
    expect(restored.myStatusId, 501);
    expect(restored.text, '', reason: 'Text aus alten Backups wird nicht übernommen');
  });

  test('ungültige Einträge werden übersprungen', () {
    final content = jsonEncode({
      'format': BackupCodec.formatName,
      'version': 2,
      'alarms': [
        {'id': 0, 'date': 1},
        {'id': 1},
        'kaputt',
        {'id': 2, 'title': 'TH', 'date': date.millisecondsSinceEpoch, 'statusId': 0},
      ],
    });
    expect(BackupCodec.decode(content).map((a) => a.id), [2]);
  });

  test('fremde oder kaputte Dateien ergeben eine verständliche Fehlermeldung', () {
    expect(() => BackupCodec.decode('nope'), throwsA(isA<BackupFormatException>()));
    expect(() => BackupCodec.decode('{"foo": 1}'), throwsA(isA<BackupFormatException>()));
    expect(
      () => BackupCodec.decode(jsonEncode({'format': BackupCodec.formatName, 'version': 99, 'alarms': []})),
      throwsA(isA<BackupFormatException>()),
    );
  });
}

import 'package:divera_stats/models/status_definition.dart';
import 'package:divera_stats/services/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test_helpers.dart';

void main() {
  sqfliteFfiInit();
  late DatabaseHelper db;

  setUp(() {
    db = DatabaseHelper.forTesting(databaseFactoryFfi, inMemoryDatabasePath);
  });

  tearDown(() => db.close());

  test('speichert Alarme und liefert sie neueste zuerst', () async {
    await db.insertAlarms([
      alarm(id: 1, date: DateTime(2026, 1, 1)),
      alarm(id: 2, date: DateTime(2026, 2, 1)),
    ]);
    expect((await db.getAllAlarms()).map((a) => a.id), [2, 1]);
  });

  test('Sync ersetzt vorhandene Alarme (z. B. nachträgliche Statusänderung)', () async {
    await db.insertAlarms([alarm(id: 1, status: 0)]);
    await db.insertAlarms([alarm(id: 1, status: 501)]);
    final all = await db.getAllAlarms();
    expect(all.single.myStatusId, 501);
  });

  test('Backup-Import überschreibt keine vollständigeren lokalen Daten', () async {
    await db.insertAlarms([alarm(id: 1, text: 'Volltext', address: 'Adresse')]);
    final added = await db.insertAlarmsIfAbsent([
      alarm(id: 1),
      alarm(id: 2, date: DateTime(2026, 3, 1)),
    ]);
    expect(added, 1);
    final byId = {for (final a in await db.getAllAlarms()) a.id: a};
    expect(byId[1]!.text, 'Volltext');
    expect(byId[1]!.address, 'Adresse');
    expect(byId.containsKey(2), isTrue);
  });

  test('löscht einzelne Alarme', () async {
    await db.insertAlarms([alarm(id: 1), alarm(id: 2)]);
    expect(await db.deleteAlarm(1), 1);
    expect((await db.getAllAlarms()).map((a) => a.id), [2]);
  });

  test('Status-Definitionen werden ersetzt, leere Liste ändert nichts', () async {
    await db.replaceStatuses(const [StatusDefinition(id: 1, name: 'A', sorting: 1)]);
    await db.replaceStatuses(const [
      StatusDefinition(id: 2, name: 'B', colorHex: 'FF0000', sorting: 0),
      StatusDefinition(id: 3, name: 'C', sorting: 1),
    ]);
    await db.replaceStatuses(const []);
    final statuses = await db.getStatuses();
    expect(statuses.map((s) => s.id), [2, 3]);
    expect(statuses.first.colorHex, 'FF0000');
  });

  test('Status aus einem Backup ergänzen nur, abgerufene bleiben aktuell', () async {
    await db
        .insertStatusesIfAbsent(const [StatusDefinition(id: 501, name: 'alt'), StatusDefinition(id: 502, name: 'B')]);
    expect((await db.getStatuses()).map((s) => s.name), ['alt', 'B']);
    await db.replaceStatuses(const [StatusDefinition(id: 501, name: 'neu')]);
    await db.insertStatusesIfAbsent(const [StatusDefinition(id: 501, name: 'alt')]);
    expect((await db.getStatuses()).map((s) => s.name), ['neu']);
  });

  group('mehrere Einheiten', () {
    const ff = [StatusDefinition(id: 501, name: '3 Min', unit: 'FF')];
    const thw = [StatusDefinition(id: 900, name: 'Komme', unit: 'THW')];
    Future<Map<int, String>> units() async => {for (final a in await db.getAllAlarms()) a.id: a.unit};

    test('Wechsel der Stammeinheit behält die Status der alten Einheit', () async {
      await db.replaceStatuses(thw, unit: 'THW');
      await db.replaceStatuses(ff, unit: 'FF');
      expect((await db.getStatuses()).map((s) => s.name), unorderedEquals(['Komme', '3 Min']));
    });

    test('alte Status ohne Einheit: gleiche Einheit wird ersetzt, fremde bleibt', () async {
      await db.replaceStatuses(const [StatusDefinition(id: 501, name: 'alt'), StatusDefinition(id: 502, name: 'weg')]);
      await db.replaceStatuses(thw, unit: 'THW');
      expect((await db.getStatuses()).map((s) => s.id), unorderedEquals([501, 502, 900]));
      await db.replaceStatuses(ff, unit: 'FF');
      expect((await db.getStatuses()).map((s) => s.name), unorderedEquals(['3 Min', 'Komme']));
    });

    test('Bestand einer einzigen Einheit wird vollständig zugeordnet', () async {
      await db.insertAlarms([alarm(id: 1, status: 501), alarm(id: 2)]);
      await db.assignUnit('FF', ff);
      expect(await units(), {1: 'FF', 2: 'FF'});
    });

    test('bei Hinweisen auf eine zweite Einheit nur das Eindeutige', () async {
      await db.insertAlarms([alarm(id: 1, status: 501), alarm(id: 2), alarm(id: 3, status: 900)]);
      await db.assignUnit('FF', ff);
      expect(await units(), {1: 'FF', 2: '', 3: ''});
      await db.assignUnit('THW', thw);
      expect(await units(), {1: 'FF', 2: '', 3: 'THW'});
    });
  });

  test('Migration v3 → v4 behält Einsätze und Status', () async {
    final factory = databaseFactoryFfi;
    final path = '${await factory.getDatabasesPath()}/migration4_${DateTime.now().microsecondsSinceEpoch}.db';
    final legacy = await factory.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (d, v) async {
            await d.execute('CREATE TABLE alarms (id INTEGER PRIMARY KEY, title TEXT, text TEXT, '
                'date INTEGER, address TEXT, myStatusId INTEGER DEFAULT 0)');
            await d
                .execute('CREATE TABLE statuses (id INTEGER PRIMARY KEY, name TEXT, colorHex TEXT, sorting INTEGER)');
          },
        ));
    await legacy.insert('alarms', {'id': 1, 'title': 'ok', 'date': 1000, 'myStatusId': 501});
    await legacy.insert('statuses', {'id': 501, 'name': '3 Min', 'colorHex': '', 'sorting': 0});
    await legacy.close();

    final helper = DatabaseHelper.forTesting(factory, path);
    try {
      expect((await helper.getAllAlarms()).single.unit, '');
      expect((await helper.getStatuses()).single.name, '3 Min');
    } finally {
      await helper.close();
      await factory.deleteDatabase(path);
    }
  });

  test('Migration v2 → v3 legt Status-Tabelle an und repariert Import-Datumswerte', () async {
    final factory = databaseFactoryFfi;
    final dir = await factory.getDatabasesPath();
    final path = '$dir/migration_test_${DateTime.now().microsecondsSinceEpoch}.db';

    final legacy = await factory.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (d, v) async {
            await d.execute('CREATE TABLE alarms (id INTEGER PRIMARY KEY, title TEXT, text TEXT, '
                'date INTEGER, address TEXT, myStatusId INTEGER)');
          },
        ));
    final good = DateTime(2026, 4, 1, 8).millisecondsSinceEpoch;
    await legacy.insert('alarms', {'id': 1, 'title': 'ok', 'date': good, 'myStatusId': 0});
    await legacy.insert('alarms', {'id': 2, 'title': 'kaputt', 'date': good * 1000, 'myStatusId': 0});
    await legacy.close();

    final helper = DatabaseHelper.forTesting(factory, path);
    try {
      final alarms = await helper.getAllAlarms();
      expect(alarms.map((a) => a.date.millisecondsSinceEpoch), everyElement(good));
      expect(await helper.getStatuses(), isEmpty);
    } finally {
      await helper.close();
      await factory.deleteDatabase(path);
    }
  });
}

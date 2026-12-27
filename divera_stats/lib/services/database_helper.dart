import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/alarm_model.dart';
import '../models/status_definition.dart';

/// Verwaltung der lokalen SQLite-Datenbank (`divera_alarms.db`).
///
/// Schema-Versionen:
/// * v1: Tabelle `alarms`
/// * v2: Spalte `myStatusId`
/// * v3: Tabelle `statuses` (Status-Definitionen der Einheit) und Reparatur
///   von Datumswerten, die durch den fehlerhaften Backup-Import vor v1.2.0
///   um den Faktor 1000 zu groß gespeichert wurden.
/// * v4: Spalte `unit` (Name der Einheit) in `alarms` und `statuses`
class DatabaseHelper {
  static const int schemaVersion = 4;

  /// Datumswerte oberhalb dieser Grenze (Jahr 3000 in ms) sind fehlerhaft.
  static const int corruptDateThresholdMs = 32503680000000;

  static final DatabaseHelper instance = DatabaseHelper._(databaseFactory, null);

  final DatabaseFactory _factory;
  final String? _path;
  Database? _database;

  DatabaseHelper._(this._factory, this._path);

  /// Für Tests: eigene Factory (z. B. `databaseFactoryFfi`) und Pfad,
  /// typischerweise `inMemoryDatabasePath`.
  DatabaseHelper.forTesting(DatabaseFactory factory, String path) : this._(factory, path);

  Future<Database> get database async {
    return _database ??= await _open();
  }

  Future<Database> _open() async {
    final path = _path ?? join(await _factory.getDatabasesPath(), 'divera_alarms.db');
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  static Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE alarms (
        id INTEGER PRIMARY KEY,
        title TEXT,
        text TEXT,
        date INTEGER,
        address TEXT,
        myStatusId INTEGER DEFAULT 0,
        unit TEXT NOT NULL DEFAULT ''
      )
    ''');
    await _createStatusTable(db);
  }

  static Future<void> _createStatusTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS statuses (
        id INTEGER PRIMARY KEY,
        name TEXT,
        colorHex TEXT,
        sorting INTEGER,
        unit TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE alarms ADD COLUMN myStatusId INTEGER DEFAULT 0');
    }
    if (oldVersion < 3) {
      await _createStatusTable(db);
      await db.rawUpdate(
        'UPDATE alarms SET date = date / 1000 WHERE date > ?',
        [corruptDateThresholdMs],
      );
    }
    if (oldVersion < 4) {
      await db.execute("ALTER TABLE alarms ADD COLUMN unit TEXT NOT NULL DEFAULT ''");
      // Unter v3 wurde die Status-Tabelle gerade erst mit der Spalte angelegt.
      if (oldVersion == 3) {
        await db.execute("ALTER TABLE statuses ADD COLUMN unit TEXT NOT NULL DEFAULT ''");
      }
    }
  }

  /// Speichert Alarme. Vorhandene Datensätze werden bei gleicher ID ersetzt,
  /// so dass nachträgliche Statusänderungen übernommen werden.
  Future<void> insertAlarms(List<Alarm> alarms) async {
    if (alarms.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final alarm in alarms) {
      batch.insert('alarms', alarm.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Fügt Alarme aus einem Backup ein, ohne vorhandene Datensätze zu
  /// überschreiben (die lokalen Daten sind vollständiger als das Backup).
  /// Gibt die Anzahl neu eingefügter Alarme zurück.
  Future<int> insertAlarmsIfAbsent(List<Alarm> alarms) async {
    if (alarms.isEmpty) return 0;
    final db = await database;
    final batch = db.batch();
    for (final alarm in alarms) {
      batch.insert('alarms', alarm.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    final results = await batch.commit();
    return results.whereType<int>().where((rowId) => rowId > 0).length;
  }

  /// Alle Alarme, neueste zuerst.
  Future<List<Alarm>> getAllAlarms() async {
    final db = await database;
    final result = await db.query('alarms', orderBy: 'date DESC');
    return result.map(Alarm.fromMap).toList();
  }

  Future<int> deleteAlarm(int id) async {
    final db = await database;
    return db.delete('alarms', where: 'id = ?', whereArgs: [id]);
  }

  /// Ordnet Einsätze ohne Einheit (ältere App-Versionen, Backups) der Einheit
  /// [unit] zu, soweit das sicher ist.
  ///
  /// Status-IDs gehören immer zu genau einer Einheit: Einsätze mit einem Status
  /// aus [statuses] stammen also aus [unit]. Einsätze ohne Rückmeldung werden nur
  /// zugeordnet, wenn nichts auf eine zweite Einheit hindeutet.
  Future<void> assignUnit(String unit, List<StatusDefinition> statuses) async {
    if (unit.isEmpty || statuses.isEmpty) return;
    final db = await database;
    final ids = statuses.map((s) => s.id).join(',');
    await db.transaction((txn) async {
      await txn.rawUpdate("UPDATE alarms SET unit = ? WHERE unit = '' AND myStatusId IN ($ids)", [unit]);
      final foreign = await txn.rawQuery(
        "SELECT 1 FROM alarms WHERE (unit = '' AND myStatusId <> 0) OR (unit <> '' AND unit <> ?) LIMIT 1",
        [unit],
      );
      if (foreign.isEmpty) {
        await txn.rawUpdate("UPDATE alarms SET unit = ? WHERE unit = ''", [unit]);
      }
    });
  }

  /// Ersetzt die gespeicherten Status-Definitionen der Einheit [unit]. Die
  /// Definitionen anderer Einheiten bleiben erhalten, damit deren Einsätze nach
  /// einem Wechsel der Stammeinheit ihre Statusnamen behalten.
  /// Eine leere Liste lässt den Bestand unverändert (z. B. bei Teilantworten).
  Future<void> replaceStatuses(List<StatusDefinition> statuses, {String unit = ''}) async {
    if (statuses.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('statuses', where: 'unit = ?', whereArgs: [unit]);
      // Definitionen aus Versionen ohne Einheit: Teilen sie IDs mit den neuen,
      // stammen sie aus derselben Einheit und sind damit überholt.
      final ids = statuses.map((s) => s.id).join(',');
      final sameUnit = await txn.rawQuery("SELECT 1 FROM statuses WHERE unit = '' AND id IN ($ids) LIMIT 1");
      if (sameUnit.isNotEmpty) await txn.delete('statuses', where: "unit = ''");
      final batch = txn.batch();
      for (final s in statuses) {
        batch.insert('statuses', s.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Ergänzt Status-Definitionen aus einem Backup. Bereits aus DIVERA
  /// abgerufene Definitionen sind aktueller und bleiben unverändert.
  Future<void> insertStatusesIfAbsent(List<StatusDefinition> statuses) async {
    if (statuses.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final s in statuses) {
      batch.insert('statuses', s.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  Future<List<StatusDefinition>> getStatuses() async {
    final db = await database;
    final result = await db.query('statuses', orderBy: 'sorting ASC, id ASC');
    return result.map(StatusDefinition.fromMap).toList();
  }
}

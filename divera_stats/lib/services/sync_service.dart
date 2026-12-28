import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_key_store.dart';
import 'database_helper.dart';
import 'divera_parser.dart';
import 'divera_service.dart';
import 'sync_log.dart';

/// Einheitlicher Ablauf für Vordergrund- und Hintergrund-Synchronisation:
/// Key lesen → DIVERA abrufen → Alarme und Status speichern → protokollieren.
class SyncService {
  static const String rawResponseFileName = 'divera_raw_response.json';

  static const String prefLastSyncTime = 'last_sync_time';
  static const String prefLastSyncSuccess = 'last_sync_success';
  static const String prefLastSyncSource = 'last_sync_source';

  /// Zeitpunkt des letzten erfolgreichen Abrufs und Grund des letzten Fehlers.
  static const String prefLastSuccessTime = 'last_success_time';
  static const String prefLastSyncError = 'last_sync_error';

  /// Name der Einheit beim letzten erfolgreichen Abruf.
  static const String prefLastSyncUnit = 'last_sync_unit';

  /// Zeitpunkt des ersten erfolgreichen Syncs: ab hier ist die Historie lückenlos,
  /// sofern danach regelmäßig synchronisiert wurde.
  static const String prefFirstSyncTime = 'first_sync_time';

  final ApiKeyStore keyStore;
  final DatabaseHelper database;
  final SyncLog log;

  SyncService({
    this.keyStore = const ApiKeyStore(),
    DatabaseHelper? database,
    SyncLog? log,
  })  : database = database ?? DatabaseHelper.instance,
        log = log ?? SyncLog();

  /// Führt einen Sync aus. Gibt `null` zurück, wenn kein Key hinterlegt ist.
  ///
  /// [saveRawResponse] speichert die komplette API-Antwort unverschlüsselt.
  /// Das sollte nur im Debug-Modus passieren, weil sie personenbezogene Daten
  /// der gesamten Einheit enthält.
  Future<PullResult?> sync({required String source, bool saveRawResponse = false}) async {
    final key = await keyStore.read();
    if (key.isEmpty) return null;

    try {
      final result = await DiveraService(accessKey: key).fetchPull(
        onRawBody: saveRawResponse ? _saveRawResponse : null,
      );
      await database.insertAlarms(result.alarms);
      await database.assignUnit(result.unit, result.statuses);
      await database.replaceStatuses(result.statuses, unit: result.unit);
      await (await SharedPreferences.getInstance()).setString(prefLastSyncUnit, result.unit);
      await _recordStatus(true, source);
      await log.append(source, true, detail: '${result.alarms.length} Alarme');
      return result;
    } catch (e) {
      await _recordStatus(false, source, error: e.toString());
      await log.append(source, false, detail: e.toString());
      rethrow;
    }
  }

  Future<void> _recordStatus(bool success, String source, {String error = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toIso8601String();
    await prefs.setString(prefLastSyncTime, now);
    await prefs.setBool(prefLastSyncSuccess, success);
    await prefs.setString(prefLastSyncSource, source);
    await prefs.setString(prefLastSyncError, error);
    if (success) await prefs.setString(prefLastSuccessTime, now);
    if (success && !prefs.containsKey(prefFirstSyncTime)) {
      await prefs.setString(prefFirstSyncTime, now);
    }
  }

  static Future<File> rawResponseFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$rawResponseFileName');
  }

  static Future<void> _saveRawResponse(String body) async {
    await (await rawResponseFile()).writeAsString(body);
  }

  /// Löscht gespeicherte Rohdaten (z. B. aus älteren Versionen, die sie immer
  /// gespeichert haben).
  static Future<void> deleteRawResponse() async {
    final file = await rawResponseFile();
    if (await file.exists()) await file.delete();
  }
}

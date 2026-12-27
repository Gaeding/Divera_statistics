import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/timeframe.dart';
import '../models/alarm_model.dart';
import '../models/status_definition.dart';
import '../services/api_key_store.dart';
import '../services/backup_helper.dart';
import '../services/backup_reminder.dart';
import '../services/database_helper.dart';
import '../services/sync_log.dart';
import '../services/sync_service.dart';
import '../ui/colors.dart';
import 'debug_db_screen.dart';
import 'settings_screen.dart';
import 'setup_guide_screen.dart';
import 'stats_screen.dart';
import 'fire_game_dialog.dart'; // Import für das Feuerwehr-Minispiel (Easter Egg)

/// Hauptbildschirm der Anwendung ("Divera Stats").
/// Zeigt die Einsatzliste basierend auf dem gewählten Zeitfilter an,
/// steuert die Synchronisation und bietet Zugriff auf Navigation, Statistiken und das Easter Egg.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Lokaler State für Alarme, Ladeanzeige und Benutzereinstellungen
  List<Alarm> _allAlarms = [];
  StatusCatalog _statusCatalog = const StatusCatalog.empty();
  DateTime? _syncedSince;
  bool _isLoading = false;
  bool _hasApiKey = false;
  bool _keyChecked = false;
  bool _isDebugMode = false;
  bool _backupDue = false;
  Timeframe _timeframe = Timeframe.week;
  final SyncService _syncService = SyncService();

  // Zähler für das Easter-Egg (3-maliges Tippen auf den Titel öffnet das Minispiel)
  int _titleTapCount = 0;

  @override
  void initState() {
    super.initState();
    _loadLocalAlarmsAndSync(); // Beim Initialisieren lokale Daten laden & bei Key-Existenz syncen
  }

  /// Lädt die gespeicherten Einsätze aus SQLite sowie Schlüssel & Zeitfilter aus SharedPreferences.
  Future<void> _loadLocalAlarmsAndSync() async {
    await _reloadLocalData();
    final key = await const ApiKeyStore().read();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      _hasApiKey = key.isNotEmpty;
      _keyChecked = true;
      _timeframe = Timeframe.fromKey(prefs.getString('home_timeframe'));
    });

    // Beim allerersten Start die Anleitung zeigen, mit Key synchronisieren
    final firstStart = await SetupGuideScreen.claimFirstStart(hasApiKey: _hasApiKey);
    if (!mounted) return;
    if (_hasApiKey) {
      await _syncWithDivera();
    } else if (firstStart) {
      await _openSetupGuide();
    }
  }

  /// Zeigt die Einrichtungsanleitung und führt auf Wunsch direkt zur Key-Eingabe.
  Future<void> _openSetupGuide() async {
    final enterKey = await SetupGuideScreen.open(context);
    if (enterKey && mounted) await _openSettings();
  }

  /// Lädt Alarme, Status-Definitionen und Sync-Beginn aus dem lokalen Speicher.
  Future<void> _reloadLocalData() async {
    final alarms = await DatabaseHelper.instance.getAllAlarms();
    final statuses = await DatabaseHelper.instance.getStatuses();
    final prefs = await SharedPreferences.getInstance();
    final since = DateTime.tryParse(prefs.getString(SyncService.prefFirstSyncTime) ?? '');
    if (!mounted) return;
    setState(() {
      _allAlarms = alarms;
      _statusCatalog = StatusCatalog(statuses);
      _syncedSince = since;
      _backupDue = BackupReminder(prefs).isDue(alarms, DateTime.now());
    });
  }

  /// Backup direkt aus der Erinnerung heraus erstellen.
  Future<void> _createBackup() async {
    String message;
    try {
      final shared = await BackupHelper.export(context);
      message = shared ? 'Backup erstellt.' : 'Backup abgebrochen.';
      if (shared && mounted) setState(() => _backupDue = false);
    } catch (e) {
      message = 'Fehler beim Exportieren: $e';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _snoozeBackupReminder() async {
    setState(() => _backupDue = false);
    await (await BackupReminder.load()).snooze(DateTime.now());
  }

  /// Getter: Filtert die gesamte Alarmliste dynamisch basierend auf dem eingestellten Zeitraum (`_timeframe`).
  List<Alarm> get _filteredAlarms {
    final now = DateTime.now();
    return _allAlarms.where((alarm) => _timeframe.contains(alarm.date, now)).toList();
  }

  String get _timeframeLabel => _timeframe.shortLabel;

  /// Manuelle/Programmatische Synchronisation mit der DIVERA 24/7 API.
  Future<void> _syncWithDivera() async {
    // Abbruch, falls kein API-Key konfiguriert wurde
    if (!_hasApiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kein Accesskey hinterlegt. Bitte öffne die Einstellungen.'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // API-Anfrage durchführen & neue Daten in SQLite erfassen/aktualisieren.
      // Rohdaten werden nur im Debug-Modus gespeichert.
      final result = await _syncService.sync(
        source: 'Vordergrund (App-Start/Manuell)',
        saveRawResponse: _isDebugMode,
      );
      await _reloadLocalData();

      if (mounted && result != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${result.alarms.length} Alarme aktualisiert.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler beim Abrufen: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Navigiert zum Einstellungs-Screen und aktualisiert den UI-State nach Rückkehr.
  Future<void> _openSettings() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          isDebugMode: _isDebugMode,
          onDebugModeChanged: (newMode) {
            setState(() {
              _isDebugMode = newMode;
            });
          },
        ),
      ),
    );

    // Falls Einstellungen geändert wurden (Rückgabewert true), Daten neu laden
    // Key geändert → neu synchronisieren. Sonst nur lokale Daten und Zeitraum
    // neu laden (Import oder Zeitraum-Wechsel in den Einstellungen).
    if (result == true) {
      await _loadLocalAlarmsAndSync();
    } else {
      final prefs = await SharedPreferences.getInstance();
      final key = await const ApiKeyStore().read();
      await _reloadLocalData();
      if (mounted) {
        setState(() {
          _hasApiKey = key.isNotEmpty; // Key kann dort gelöscht worden sein
          _timeframe = Timeframe.fromKey(prefs.getString('home_timeframe'));
        });
      }
    }
  }

  /// Debug-Feature: Liest die lokal gespeicherte JSON-Antwort der letzten API-Anfrage aus
  /// und zeigt sie in einem dialogbasierten Textfeld inkl. Kopierfunktion an.
  Future<void> _showRawJsonDialog() async {
    try {
      final file = await SyncService.rawResponseFile();

      if (!await file.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Noch keine Rohdaten vorhanden. Im Debug-Modus einmal aktualisieren.')),
          );
        }
        return;
      }

      final rawContent = await file.readAsString();

      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Debug: JSON-Rohdaten'),
            content: SingleChildScrollView(
              child: SelectableText(
                rawContent,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: rawContent));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('In Zwischenablage kopiert!')),
                  );
                },
                child: const Text('Kopieren'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schließen'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler beim Lesen: $e')),
        );
      }
    }
  }

  /// Debug-Feature: Liest die app_activity.log aus, filtert auf die letzten 72 Stunden
  /// und zeigt sie in einem Dialog an.
  Future<void> _showActivityLogDialog() async {
    try {
      final filteredLines = await SyncLog().readRecent();

      final logContent = filteredLines.isNotEmpty
          ? filteredLines.join('\n')
          : 'Keine Aktionen in den letzten 72 Stunden aufgezeichnet.';

      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Debug: App Aktivitäten (72h)'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: SelectableText(
                  logContent,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: logContent));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Logs in Zwischenablage kopiert!')),
                  );
                },
                child: const Text('Kopieren'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schließen'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler beim Lesen der Logs: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy HH:mm');
    final displayedAlarms = _filteredAlarms; // Gefilterte Liste für die Anzeige

    return Scaffold(
      appBar: AppBar(
        // Easter Egg: 3x antippen des Titels startet das Feuerwehr-Minispiel
        title: GestureDetector(
          onTap: () {
            setState(() {
              _titleTapCount++;
            });
            if (_titleTapCount >= 3) {
              _titleTapCount = 0; // Zähler zurücksetzen
              showDialog(
                context: context,
                builder: (context) => const FireGameDialog(),
              );
            }
          },
          child: const Text('Divera Stats'),
        ),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
        actions: [
          // Exklusive Icons für den aktiven Debug-Modus
          if (_isDebugMode) ...[
            IconButton(
              icon: const Icon(Icons.storage),
              tooltip: 'Debug: DB Tabelle',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DebugDbScreen(),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.code),
              tooltip: 'Debug: Raw JSON',
              onPressed: _showRawJsonDialog,
            ),
            // --- NEU: Log-Datei Button ---
            IconButton(
              icon: const Icon(Icons.history_edu), // Icon für Protokolle
              tooltip: 'Debug: Aktivitäts-Log',
              onPressed: _showActivityLogDialog,
            ),
          ],
          // Allgemeine App-Aktionen
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Statistik',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => StatsScreen(
                    alarms: _allAlarms,
                    statusCatalog: _statusCatalog,
                    syncedSince: _syncedSince,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Aktualisieren',
            onPressed: _isLoading ? null : _syncWithDivera,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Einstellungen',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          // Oberer Info-Balken mit Angaben zum Filter und Ladeindikator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade900 : Colors.grey.shade200,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Einsätze ($_timeframeLabel): ${displayedAlarms.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                if (_isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),

          if (_backupDue)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.save_alt, color: Colors.redAccent),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text('Zeit für ein Backup', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'DIVERA liefert archivierte Einsätze nicht noch einmal. Mit einem Backup bleibt deine '
                      'Historie auch bei einem Handywechsel erhalten.',
                      style: TextStyle(fontSize: 13),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        children: [
                          TextButton(onPressed: _snoozeBackupReminder, child: const Text('Später')),
                          TextButton(onPressed: _createBackup, child: const Text('Jetzt sichern')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Einsatzliste oder Leermeldung
          Expanded(
            child: displayedAlarms.isEmpty && _keyChecked && !_hasApiKey
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('Es ist noch kein Accesskey hinterlegt.'),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _openSetupGuide,
                          icon: const Icon(Icons.menu_book),
                          label: const Text('Einrichtungsanleitung öffnen'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _openSettings,
                          child: const Text('Accesskey eintragen'),
                        ),
                      ],
                    ),
                  )
                : displayedAlarms.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Keine Alarme für Zeitraum "$_timeframeLabel" vorhanden.'),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: _openSettings,
                              icon: const Icon(Icons.settings),
                              label: const Text('Zeitraum oder Key anpassen'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _syncWithDivera, // Pull-to-Refresh Unterstützung
                        child: ListView.builder(
                          itemCount: displayedAlarms.length,
                          itemBuilder: (context, index) {
                            final alarm = displayedAlarms[index];
                            final statusColor = _statusCatalog.colorFor(alarm.myStatusId);
                            final statusLabel = _statusCatalog.labelFor(alarm.myStatusId);

                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              clipBehavior: Clip.antiAlias,
                              child: ExpansionTile(
                                // Icon-Badge mit Farbe des eigenen Status
                                leading: CircleAvatar(
                                  backgroundColor: statusColor,
                                  child: const Icon(Icons.warning, color: Colors.white),
                                ),
                                // Alarm-Titel und kompakter Status-Chip
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        alarm.title,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusColor,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: readableTextColor(statusColor),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // Ausrückedatum formatiert
                                subtitle: Text(
                                  dateFormat.format(alarm.date),
                                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                                ),
                                // Ausklappbare Detailansicht für Adresse (nur Debug) & Einsatztext
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Divider(),

                                        // Sensible Adressdaten werden strikt nur im Debug-Modus eingeblendet
                                        if (_isDebugMode && alarm.address.isNotEmpty) ...[
                                          Row(
                                            children: [
                                              const Icon(Icons.location_on, size: 16, color: Colors.orange),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  alarm.address,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    color: Colors.orange,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                        ],

                                        // Sachverhalt/Einsatztext
                                        if (alarm.text.isNotEmpty) ...[
                                          Text(
                                            alarm.text,
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

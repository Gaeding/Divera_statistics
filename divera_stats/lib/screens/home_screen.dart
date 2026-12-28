import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/keyword_category.dart';
import '../logic/timeframe.dart';
import '../models/alarm_model.dart';
import '../models/status_definition.dart';
import '../services/api_key_store.dart';
import '../services/backup_helper.dart';
import '../services/backup_reminder.dart';
import '../services/database_helper.dart';
import '../services/keyword_catalog_store.dart';
import '../services/sync_log.dart';
import '../services/sync_service.dart';
import '../services/sync_status.dart';
import '../ui/colors.dart';
import '../ui/format.dart';
import '../ui/theme.dart';
import 'api_key_dialog.dart';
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

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Alarm> _allAlarms = [];
  StatusCatalog _statusCatalog = const StatusCatalog.empty();
  KeywordCatalog _keywordCatalog = KeywordCatalog.defaults;
  DateTime? _syncedSince;
  SyncStatus _syncStatus = const SyncStatus();
  bool _isLoading = false;
  bool _hasApiKey = false;
  bool _keyChecked = false;
  bool _isDebugMode = false;
  bool _backupDue = false;
  Timeframe _timeframe = Timeframe.week;
  final SyncService _syncService = SyncService();

  /// Zählt neu geladene Daten, damit eine offene Statistik sich mit aktualisiert.
  final ValueNotifier<int> _dataVersion = ValueNotifier(0);

  // Zähler für das Easter-Egg (3-maliges Tippen auf den Titel öffnet das Minispiel)
  int _titleTapCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalAlarmsAndSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dataVersion.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _keyChecked) _refreshAfterResume();
  }

  /// Übernimmt, was der Hintergrund-Abruf inzwischen gespeichert hat, und ruft
  /// selbst ab, wenn der letzte Versuch schon länger her ist.
  Future<void> _refreshAfterResume() async {
    // Der Hintergrund-Abruf schreibt aus einem eigenen Isolate.
    await (await SharedPreferences.getInstance()).reload();
    await _reloadLocalData();
    if (!mounted || !_hasApiKey || _isLoading) return;
    if (_syncStatus.isStale(DateTime.now())) await _syncWithDivera(manual: false);
  }

  /// Lädt die gespeicherten Einsätze und ruft neue ab, wenn ein Key hinterlegt ist.
  Future<void> _loadLocalAlarmsAndSync() async {
    await _reloadLocalData();
    final key = await const ApiKeyStore().read();
    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _keyChecked = true;
    });

    // Beim allerersten Start die Anleitung zeigen, mit Key synchronisieren
    final firstStart = await SetupGuideScreen.claimFirstStart(hasApiKey: _hasApiKey);
    if (!mounted) return;
    if (_hasApiKey) {
      await _syncWithDivera(manual: false);
    } else if (firstStart) {
      await _openSetupGuide();
    }
  }

  /// Zeigt die Einrichtungsanleitung und führt auf Wunsch direkt zur Key-Eingabe.
  Future<void> _openSetupGuide() async {
    final enterKey = await SetupGuideScreen.open(context);
    if (enterKey && mounted) await _enterApiKey();
  }

  Future<void> _enterApiKey() async {
    final saved = await showApiKeyDialog(context);
    if (saved && mounted) await _loadLocalAlarmsAndSync();
  }

  /// Lädt alles, was die Hauptseite anzeigt, aus dem lokalen Speicher.
  Future<void> _reloadLocalData() async {
    final alarms = await DatabaseHelper.instance.getAllAlarms();
    final statuses = await DatabaseHelper.instance.getStatuses();
    final keywords = await const KeywordCatalogStore().read();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _allAlarms = alarms;
      _statusCatalog = StatusCatalog(statuses);
      _keywordCatalog = keywords;
      _syncedSince = DateTime.tryParse(prefs.getString(SyncService.prefFirstSyncTime) ?? '');
      _syncStatus = SyncStatus.read(prefs);
      _timeframe = Timeframe.fromKey(prefs.getString('home_timeframe'));
      _backupDue = BackupReminder(prefs).isDue(alarms, DateTime.now());
    });
    _dataVersion.value++;
  }

  Future<void> _setTimeframe(Timeframe timeframe) async {
    setState(() => _timeframe = timeframe);
    await (await SharedPreferences.getInstance()).setString('home_timeframe', timeframe.key);
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Backup direkt aus der Erinnerung heraus erstellen.
  Future<void> _createBackup() async {
    try {
      final shared = await BackupHelper.export();
      if (shared && mounted) setState(() => _backupDue = false);
      _showMessage(shared ? 'Backup erstellt.' : 'Backup abgebrochen.');
    } catch (e) {
      _showMessage('Fehler beim Exportieren: $e');
    }
  }

  Future<void> _snoozeBackupReminder() async {
    setState(() => _backupDue = false);
    await (await BackupReminder.load()).snooze(DateTime.now());
  }

  /// Ruft Einsätze von DIVERA ab. Automatische Abrufe ([manual] = `false`)
  /// melden sich nur, wenn es neue Einsätze gibt; Fehler zeigt das Banner.
  Future<void> _syncWithDivera({bool manual = true}) async {
    if (!_hasApiKey) {
      _showMessage('Es ist noch kein API-Key hinterlegt.');
      return;
    }
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final knownIds = _allAlarms.map((a) => a.id).toSet();
      // Rohdaten werden nur im Debug-Modus gespeichert.
      final result = await _syncService.sync(
        source: 'Vordergrund (App-Start/Manuell)',
        saveRawResponse: _isDebugMode,
      );
      await _reloadLocalData();
      final added = result?.alarms.where((a) => !knownIds.contains(a.id)).length ?? 0;
      if (added > 0) {
        _showMessage(added == 1 ? '1 neuer Einsatz.' : '$added neue Einsätze.');
      } else if (manual) {
        _showMessage('Keine neuen Einsätze.');
      }
    } catch (e) {
      await _reloadLocalData();
      if (manual) _showMessage('Fehler beim Abrufen: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openSettings() async {
    final keyChanged = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          isDebugMode: _isDebugMode,
          onDebugModeChanged: (newMode) => setState(() => _isDebugMode = newMode),
        ),
      ),
    );
    if (keyChanged == true) {
      await _loadLocalAlarmsAndSync();
      return;
    }
    // Dort können Einsätze importiert, Kategorien geändert oder der Key gelöscht worden sein.
    final key = await const ApiKeyStore().read();
    await _reloadLocalData();
    if (mounted) setState(() => _hasApiKey = key.isNotEmpty);
  }

  void _openStats() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ValueListenableBuilder<int>(
          valueListenable: _dataVersion,
          builder: (context, _, __) => StatsScreen(
            alarms: _allAlarms,
            statusCatalog: _statusCatalog,
            syncedSince: _syncedSince,
          ),
        ),
      ),
    );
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
    final now = DateTime.now();
    final alarms = _allAlarms.where((a) => _timeframe.contains(a.date, now)).toList();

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
            onPressed: _openStats,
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 4, child: _isLoading ? const LinearProgressIndicator() : null),
          _buildTimeframeBar(alarms.length),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _syncWithDivera,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverList.list(children: [
                    if (_hasApiKey && _syncStatus.failed && !_isLoading) _buildSyncWarning(),
                    if (_backupDue) _buildBackupReminder(),
                  ]),
                  if (alarms.isEmpty)
                    SliverFillRemaining(hasScrollBody: false, child: _buildEmptyState())
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 16),
                      sliver: SliverList.builder(
                        itemCount: alarms.length,
                        itemBuilder: (context, index) => _buildAlarmCard(alarms[index]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeframeBar(int count) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              for (final t in Timeframe.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: ChoiceChip(
                    label: Text(t.shortLabel),
                    tooltip: t.label,
                    showCheckmark: false,
                    selected: t == _timeframe,
                    onSelected: (_) => _setTimeframe(t),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(alarmCount(count), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ),
      ],
    );
  }

  Widget _buildSyncWarning() {
    final scheme = Theme.of(context).colorScheme;
    final since = _syncStatus.lastSuccess;
    return _Notice(
      icon: Icons.sync_problem,
      title: 'Letzter Abruf fehlgeschlagen',
      text: [
        if (_syncStatus.error.isNotEmpty) '${_syncStatus.error}.',
        if (since != null) 'Zuletzt erfolgreich: ${formatDateTime(since)}.',
        'Was DIVERA bis zum nächsten Abruf archiviert, fehlt in deiner Statistik.',
      ].join(' '),
      background: scheme.errorContainer,
      foreground: scheme.onErrorContainer,
      actions: {'API-Key ändern': _enterApiKey, 'Erneut versuchen': _syncWithDivera},
    );
  }

  Widget _buildBackupReminder() {
    return _Notice(
      icon: Icons.save_alt,
      title: 'Zeit für ein Backup',
      text: 'DIVERA liefert archivierte Einsätze nicht noch einmal. Mit einem Backup bleibt deine '
          'Historie auch bei einem Handywechsel erhalten.',
      actions: {'Später': _snoozeBackupReminder, 'Jetzt sichern': _createBackup},
    );
  }

  Widget _buildEmptyState() {
    final noKey = _keyChecked && !_hasApiKey;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            noKey
                ? 'Es ist noch kein API-Key hinterlegt.'
                : _allAlarms.isEmpty
                    ? 'Noch keine Einsätze gespeichert.'
                    : 'Keine Einsätze im Zeitraum „${_timeframe.label}“.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          if (noKey) ...[
            FilledButton.icon(
              onPressed: _openSetupGuide,
              icon: const Icon(Icons.menu_book),
              label: const Text('Einrichtungsanleitung öffnen'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _enterApiKey, child: const Text('API-Key eintragen')),
          ] else if (_allAlarms.isNotEmpty)
            TextButton(
              onPressed: () => _setTimeframe(Timeframe.all),
              child: const Text('Alle Einsätze anzeigen'),
            ),
        ],
      ),
    );
  }

  Widget _buildAlarmCard(Alarm alarm) {
    final statusColor = _statusCatalog.colorFor(alarm.myStatusId);
    final category = _keywordCatalog.categoryOf(alarm.title);
    final categoryColor = keywordColor(category);

    final leading = CircleAvatar(
      backgroundColor: categoryColor,
      child: Icon(keywordIcon(category), color: readableTextColor(categoryColor), semanticLabel: category.label),
    );
    final title = Text(alarm.title, style: const TextStyle(fontWeight: FontWeight.bold));
    // Umbruch statt fester Zeile, damit bei großer Schrift nichts überlappt
    final subtitle = Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(formatDateTime(alarm.date), style: hintStyle(context)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: statusColor, borderRadius: BorderRadius.circular(12)),
            child: Text(
              _statusCatalog.labelFor(alarm.myStatusId),
              style: TextStyle(color: readableTextColor(statusColor), fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    // Sensible Adressdaten werden strikt nur im Debug-Modus eingeblendet
    final address = _isDebugMode ? alarm.address : '';
    final hasDetails = alarm.text.isNotEmpty || address.isNotEmpty;

    return Card(
      key: ValueKey(alarm.id),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: !hasDetails
          ? ListTile(leading: leading, title: title, subtitle: subtitle)
          : ExpansionTile(
              // Ohne eigenen Rahmen, sonst liegen Linien über den runden Ecken
              shape: const Border(),
              leading: leading,
              title: title,
              subtitle: subtitle,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                if (address.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('📍 $address', style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                if (alarm.text.isNotEmpty) Text(alarm.text, style: const TextStyle(fontSize: 13)),
              ],
            ),
    );
  }
}

/// Hinweiskarte über der Einsatzliste mit Aktionen am unteren Rand.
class _Notice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final Map<String, VoidCallback> actions;
  final Color? background;
  final Color? foreground;

  const _Notice({
    required this.icon,
    required this.title,
    required this.text,
    required this.actions,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: background,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: foreground),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: foreground),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
              const SizedBox(height: 4),
              Text(text, style: const TextStyle(fontSize: 13)),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  children: [
                    for (final MapEntry(:key, :value) in actions.entries)
                      TextButton(
                        onPressed: value,
                        style: TextButton.styleFrom(foregroundColor: foreground),
                        child: Text(key),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

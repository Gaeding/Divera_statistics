import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart'; // Zugriff auf den globalen themeNotifier
import '../services/api_key_store.dart';
import '../services/backup_codec.dart';
import '../services/backup_helper.dart';
import '../services/backup_reminder.dart';
import '../services/sync_status.dart';
import '../ui/format.dart';
import '../ui/theme.dart';
import 'api_key_dialog.dart';
import 'keyword_categories_screen.dart';
import 'setup_guide_screen.dart';

/// Einstellungen in drei Gruppen: Abruf, Anzeige und Backup.
///
/// Schließt sich mit `true`, wenn ein neuer API-Key gespeichert wurde und die
/// Hauptseite neu abrufen soll.
class SettingsScreen extends StatefulWidget {
  final bool isDebugMode;
  final ValueChanged<bool> onDebugModeChanged;

  const SettingsScreen({
    super.key,
    required this.isDebugMode,
    required this.onDebugModeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// 10-mal auf die Fußzeile tippen schaltet den Debug-Modus ein.
  int _debugClickCount = 0;
  late bool _debugMode = widget.isDebugMode;

  bool _hasApiKey = false;
  SyncStatus? _syncStatus;
  String _versionText = '';
  bool _backupReminder = true;
  DateTime? _lastBackup;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await const ApiKeyStore().read();
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _syncStatus = SyncStatus.read(prefs);
      _backupReminder = BackupReminder(prefs).enabled;
      _lastBackup = BackupReminder(prefs).lastBackup;
      // „Build 112“ ist Absicht (Notruf). Die echte, steigende Buildnummer steht
      // in pubspec.yaml, sonst verweigert Android Updates.
      _versionText = 'v${info.version} • Build 112';
    });
  }

  void _showMessage(String text, {Duration duration = const Duration(seconds: 4)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: duration));
  }

  Future<void> _editApiKey() async {
    final saved = await showApiKeyDialog(context);
    if (saved && mounted) Navigator.pop(context, true);
  }

  Future<void> _deleteApiKey() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('API-Key löschen?'),
        content: const Text(
          'Die App ruft dann keine neuen Einsätze mehr ab. Gespeicherte Einsätze bleiben erhalten. '
          'DIVERA zeigt einen Key nur einmal vollständig an, du brauchst danach eventuell einen neuen.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    await const ApiKeyStore().delete();
    if (!mounted) return;
    setState(() => _hasApiKey = false);
    _showMessage('API-Key gelöscht.');
  }

  Future<void> _openGuide() async {
    final enterKey = await SetupGuideScreen.open(context);
    if (enterKey && mounted) await _editApiKey();
  }

  Future<void> _openBatterySettings() async {
    try {
      await const AndroidIntent(action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS').launch();
    } catch (_) {
      _showMessage('Einstellungen konnten nicht geöffnet werden.');
    }
  }

  /// „System“ löscht die gespeicherte Wahl, die App folgt dann wieder Android.
  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => themeNotifier.value = mode);
    final prefs = await SharedPreferences.getInstance();
    if (mode == ThemeMode.system) {
      await prefs.remove('is_dark_mode');
    } else {
      await prefs.setBool('is_dark_mode', mode == ThemeMode.dark);
    }
  }

  Future<void> _export() async {
    try {
      final shared = await BackupHelper.export();
      final reminder = await BackupReminder.load();
      if (mounted) setState(() => _lastBackup = reminder.lastBackup);
      _showMessage(shared ? 'Backup erstellt.' : 'Backup abgebrochen.');
    } catch (e) {
      _showMessage('Fehler beim Exportieren: $e');
    }
  }

  Future<void> _import() async {
    try {
      final result = await BackupHelper.import();
      _showMessage(result == null
          ? 'Kein Backup ausgewählt.'
          : '${alarmCount(result.read)} gelesen, ${result.added} neu hinzugefügt.');
    } on BackupFormatException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('Fehler beim Einlesen der Datei: $e');
    }
  }

  void _handleFooterTap() {
    const short = Duration(seconds: 1);
    if (_debugMode) {
      _showMessage('Debug-Modus ist bereits aktiv!', duration: short);
      return;
    }
    _debugClickCount++;
    final remaining = 10 - _debugClickCount;
    if (remaining <= 0) {
      setState(() => _debugMode = true);
      widget.onDebugModeChanged(true);
      _showMessage('🚀 Debug-Modus aktiviert! (Gültig bis App-Neustart)');
    } else if (remaining <= 5) {
      _showMessage('Noch $remaining-mal tippen für Debug-Modus!', duration: short);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          _Group(title: 'Abruf', children: [
            _syncTile(),
            _apiKeyTile(),
            if (Platform.isAndroid)
              ListTile(
                leading: const Icon(Icons.battery_saver),
                title: const Text('Akku-Einstellungen öffnen'),
                subtitle: const Text(
                  'Die App ruft etwa alle 3 Stunden ab. Damit Android das nicht stoppt, wähle für Divera Stats '
                  '„Unbeschränkt“.',
                ),
                trailing: const Icon(Icons.open_in_new, size: 20),
                onTap: _openBatterySettings,
              ),
            ListTile(
              leading: const Icon(Icons.menu_book),
              title: const Text('Einrichtungsanleitung'),
              subtitle: const Text('API-Key erstellen, mehrere Einheiten'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openGuide,
            ),
          ]),
          _Group(title: 'Anzeige', children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Design', style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('System')),
                        ButtonSegment(value: ThemeMode.light, label: Text('Hell')),
                        ButtonSegment(value: ThemeMode.dark, label: Text('Dunkel')),
                      ],
                      selected: {themeNotifier.value},
                      onSelectionChanged: (s) => _setThemeMode(s.first),
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: const Text('Stichwort-Kategorien'),
              subtitle: const Text('Eigene Kürzel für Liste, Filter und Statistik'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (context) => const KeywordCategoriesScreen()),
              ),
            ),
          ]),
          _Group(title: 'Backup', children: [
            ListTile(
              leading: const Icon(Icons.upload),
              title: const Text('Backup erstellen'),
              subtitle: Text(
                _lastBackup == null ? 'Noch kein Backup erstellt' : 'Letztes Backup: ${formatDate(_lastBackup!)}',
              ),
              onTap: _export,
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Backup einspielen'),
              subtitle: const Text('Ergänzt fehlende Einsätze, vorhandene bleiben unverändert'),
              onTap: _import,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_none),
              title: const Text('An Backup erinnern'),
              value: _backupReminder,
              onChanged: (value) async {
                setState(() => _backupReminder = value);
                await (await BackupReminder.load()).setEnabled(value);
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                'Das Backup enthält Stichwort, Zeitpunkt, deinen Status und die Einheit, aber keine Adressen und '
                'keine Einsatztexte.',
                style: hintStyle(context),
              ),
            ),
          ]),
          if (_debugMode)
            const ListTile(
              leading: Icon(Icons.bug_report, color: Colors.orange),
              title: Text('Debug-Modus ist aktiv'),
              subtitle: Text('Gültig bis zum Neustart der App'),
            ),
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleFooterTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(
                      'Divera Stats $_versionText',
                      style: hintStyle(context, fontSize: 14).copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text('© Marcel Gäding', style: hintStyle(context)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _syncTile() {
    final status = _syncStatus;
    final time = status?.lastAttempt;
    if (status == null || time == null) {
      return const ListTile(leading: Icon(Icons.sync), title: Text('Noch kein Abruf erfolgt'));
    }
    final error = Theme.of(context).colorScheme.error;
    final success = status.lastSuccess;
    return ListTile(
      leading: status.failed ? Icon(Icons.error, color: error) : const Icon(Icons.check_circle, color: Colors.green),
      title: Text(status.failed ? 'Letzter Abruf fehlgeschlagen' : 'Letzter Abruf erfolgreich'),
      subtitle: Text([
        formatDateTime(time),
        if (status.failed && status.error.isNotEmpty) status.error,
        if (status.failed && success != null) 'Zuletzt erfolgreich: ${formatDateTime(success)}',
        if (status.unit.isNotEmpty) 'Einheit: ${status.unit}',
      ].join('\n')),
    );
  }

  Widget _apiKeyTile() {
    return ListTile(
      leading: const Icon(Icons.key),
      title: const Text('API-Key'),
      subtitle: Text(_hasApiKey ? 'Hinterlegt. Tippen zum Ersetzen.' : 'Noch nicht hinterlegt. Tippen zum Eintragen.'),
      trailing: _hasApiKey
          ? IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'API-Key löschen',
              onPressed: _deleteApiKey,
            )
          : const Icon(Icons.chevron_right),
      onTap: _editApiKey,
    );
  }
}

/// Überschrift mit einer Karte, in der die Einträge untereinander stehen.
class _Group extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Group({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

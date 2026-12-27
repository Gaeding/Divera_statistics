import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../logic/timeframe.dart';
import '../main.dart'; // Zugriff auf den globalen themeNotifier
import '../services/api_key_store.dart';
import '../services/backup_codec.dart';
import '../services/backup_helper.dart';
import '../services/backup_reminder.dart';
import '../services/sync_service.dart';
import 'keyword_categories_screen.dart';
import 'setup_guide_screen.dart';

/// Einstellungsbildschirm der App.
/// Erlaubt die direkte Verwaltung von API-Key (mit eigenem Speicher-Button),
/// sowie die sofortige Live-Übernahme von Dark Mode, Zeitfilter, Backup-Funktionen und Akku-Optionen.
class SettingsScreen extends StatefulWidget {
  final bool isDebugMode;
  final Function(bool) onDebugModeChanged;

  const SettingsScreen({
    super.key,
    required this.isDebugMode,
    required this.onDebugModeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Controller für das API-Key Eingabefeld
  final TextEditingController _apiKeyController = TextEditingController();

  // Zähler für das Easter-Egg (10-mal Tippen für den Debug-Modus)
  int _debugClickCount = 0;
  late bool _currentDebugState;

  // Ausgewählter Zeitraum für die Hauptseite
  Timeframe _selectedTimeframe = Timeframe.week;

  // Versionsangabe aus pubspec.yaml (statt fest im Code)
  String _versionText = '';

  // Zustand für den Dark Mode Schalter
  bool _isDarkMode = false;

  // Backup-Erinnerung und Zeitpunkt des letzten Backups
  bool _backupReminder = true;
  DateTime? _lastBackup;

  @override
  void initState() {
    super.initState();
    _currentDebugState = widget.isDebugMode;
    _loadSettings();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  /// Lädt gespeicherte Einstellungen beim Öffnen des Screens aus den SharedPreferences.
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await const ApiKeyStore().read();
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _apiKeyController.text = key;
      _selectedTimeframe = Timeframe.fromKey(prefs.getString('home_timeframe'));
      _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
      _backupReminder = BackupReminder(prefs).enabled;
      _lastBackup = BackupReminder(prefs).lastBackup;
      // „Build 112“ ist Absicht (Notruf). Die echte, steigende Buildnummer steht
      // in pubspec.yaml, sonst verweigert Android Updates.
      _versionText = 'v${info.version} • Build 112';
    });
  }

  /// Speichert speziell den API-Key (wird über den separaten Button aufgerufen).
  Future<void> _saveApiKey() async {
    await const ApiKeyStore().write(_apiKeyController.text);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('API-Key erfolgreich gespeichert!')),
      );
      // Signalisiert dem HomeScreen beim Verlassen, dass Daten neu geladen werden sollen
      Navigator.pop(context, true);
    }
  }

  /// Löscht den API-Key aus den SharedPreferences.
  Future<void> _clearApiKey() async {
    await const ApiKeyStore().delete();
    if (!mounted) return;
    setState(() {
      _apiKeyController.clear();
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Accesskey gelöscht.')),
      );
    }
  }

  /// Öffnet die systeminternen Android-Akkueinstellungen via Intent.
  Future<void> _requestDisableBatteryOptimization() async {
    if (Platform.isAndroid) {
      const intent = AndroidIntent(
        action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS',
      );

      try {
        await intent.launch();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Einstellungen konnten nicht geöffnet werden.'),
            ),
          );
        }
      }
    }
  }

  /// Versteckter Trigger für den Debug-Modus (10x auf den Footer tippen).
  void _handleCopyrightTap() {
    if (_currentDebugState) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debug-Modus ist bereits aktiv!'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    setState(() {
      _debugClickCount++;
    });

    final int remaining = 10 - _debugClickCount;

    if (remaining > 0 && remaining <= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Noch $remaining-mal tippen für Debug-Modus!'),
          duration: const Duration(milliseconds: 500),
        ),
      );
    } else if (remaining <= 0) {
      setState(() {
        _currentDebugState = true;
      });
      widget.onDebugModeChanged(true);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🚀 Debug-Modus aktiviert! (Gültig bis App-Neustart)'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Einstellungen'),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Einrichtungsanleitung, jederzeit abrufbar ---
            Card(
              margin: const EdgeInsets.only(bottom: 20),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.menu_book, color: Colors.redAccent),
                title: const Text('Einrichtungsanleitung'),
                subtitle: const Text('API-Key erstellen, mehrere Einheiten, Hintergrund-Abruf'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => SetupGuideScreen.open(context),
              ),
            ),

            // --- Sektion: API-Konfiguration & Key-Buttons direkt darunter ---
            const Text(
              'API-Konfiguration',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Hinterlege hier deinen DIVERA Accesskey. Dieser bleibt sicher auf dem Smartphone gespeichert.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _apiKeyController,
              decoration: InputDecoration(
                labelText: 'DIVERA Accesskey',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.key),
                // NEU: Hilfe-Icon direkt im Eingabefeld integriert
                suffixIcon: IconButton(
                  icon: const Icon(Icons.help_outline, color: Colors.redAccent),
                  tooltip: 'Wo finde ich meinen API-Key?',
                  onPressed: () => SetupGuideScreen.open(context),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Speichern- und Löschen-Buttons direkt unter dem API-Schlüssel
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saveApiKey,
                    icon: const Icon(Icons.save),
                    label: const Text('Key speichern'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _clearApiKey,
                  icon: const Icon(Icons.delete, color: Colors.red),
                  label: const Text('Löschen', style: TextStyle(color: Colors.red)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 12),

            // --- Sektion: Darstellung & Design (Sofortige Live-Übernahme) ---
            const Text(
              'Darstellung',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Dunkler Modus (Dark Mode)'),
              subtitle: const Text('Angenehm bei Einsätzen im Dunkeln'),
              secondary: const Icon(Icons.dark_mode),
              value: _isDarkMode,
              onChanged: (value) async {
                setState(() {
                  _isDarkMode = value;
                });
                // Sofort global umschalten und in SharedPreferences speichern
                themeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('is_dark_mode', value);
              },
            ),
            const SizedBox(height: 16),

            // --- Sektion: Standard-Filter für die Hauptseite (Sofortige Live-Übernahme) ---
            const Text(
              'Anzeige auf der Hauptseite',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wähle, aus welchem Zeitraum die Einsätze standardmäßig auf der Hauptseite angezeigt werden sollen.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Timeframe>(
              initialValue: _selectedTimeframe,
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.calendar_view_week),
              ),
              items: [
                for (final t in Timeframe.values) DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (value) async {
                if (value != null) {
                  setState(() => _selectedTimeframe = value);
                  // Direkt beim Auswählen persistent abspeichern
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('home_timeframe', value.key);
                }
              },
            ),

            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.label_outline, color: Colors.redAccent),
                title: const Text('Stichwort-Kategorien'),
                subtitle: const Text('Eigene Kürzel für Filter und Statistik festlegen'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (context) => const KeywordCategoriesScreen()),
                ),
              ),
            ),

            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 12),

            // --- Sektion: Daten & Backup (Exklusive Adressen) ---
            const Text(
              'Daten & Backup',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Exportiere deine Statistiken als Backup oder spiele ein Backup auf einem anderen Gerät ein. '
              'Das Backup enthält nur Stichwort, Zeitpunkt, deinen Status und die Einheit – keine Adressen und keine Einsatztexte.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      String message;
                      try {
                        final shared = await BackupHelper.export(context);
                        message = shared ? 'Backup erstellt.' : 'Backup abgebrochen.';
                        final reminder = await BackupReminder.load();
                        if (mounted) setState(() => _lastBackup = reminder.lastBackup);
                      } catch (e) {
                        message = 'Fehler beim Exportieren: $e';
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                      }
                    },
                    icon: const Icon(Icons.upload),
                    label: const Text('Exportieren'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueGrey,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      String message;
                      try {
                        final result = await BackupHelper.import();
                        message = result == null
                            ? 'Kein Backup ausgewählt.'
                            : '${result.read} Einsätze gelesen, ${result.added} neu hinzugefügt.';
                      } on BackupFormatException catch (e) {
                        message = e.message;
                      } catch (e) {
                        message = 'Fehler beim Einlesen der Datei: $e';
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                      }
                    },
                    icon: const Icon(Icons.download),
                    label: const Text('Importieren'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueGrey,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('An Backup erinnern'),
              subtitle: Text(
                _lastBackup == null
                    ? 'Noch kein Backup erstellt'
                    : 'Letztes Backup: ${DateFormat('dd.MM.yyyy').format(_lastBackup!)}',
              ),
              value: _backupReminder,
              onChanged: (value) async {
                setState(() => _backupReminder = value);
                await (await BackupReminder.load()).setEnabled(value);
              },
            ),

            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 12),

            // --- Sektion: Status des letzten Datenbankabrufs ---
            FutureBuilder<SharedPreferences>(
              future: SharedPreferences.getInstance(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                final prefs = snapshot.data!;
                final lastSyncStr = prefs.getString(SyncService.prefLastSyncTime);
                final unit = prefs.getString(SyncService.prefLastSyncUnit) ?? '';
                final lastSuccess = prefs.getBool(SyncService.prefLastSyncSuccess) ?? false;

                String formattedTime = 'Noch kein Abruf erfolgt';
                if (lastSyncStr != null) {
                  final dt = DateTime.parse(lastSyncStr).toLocal();
                  formattedTime =
                      '${dt.day}.${dt.month}.${dt.year} um ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} Uhr';
                }

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Letzter Datenbankabruf',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              lastSyncStr == null
                                  ? Icons.help_outline
                                  : (lastSuccess ? Icons.check_circle : Icons.error),
                              color: lastSyncStr == null ? Colors.grey : (lastSuccess ? Colors.green : Colors.red),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Zeitpunkt: $formattedTime', style: const TextStyle(fontSize: 13)),
                                  if (unit.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text('Einheit: $unit', style: const TextStyle(fontSize: 13)),
                                  ],
                                  const SizedBox(height: 2),
                                  Text(
                                    'Status: ${lastSyncStr == null ? "Keine Daten" : (lastSuccess ? "Erfolgreich" : "Fehlgeschlagen")}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: lastSuccess ? Colors.green.shade700 : Colors.red.shade700,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // --- Sektion: Hintergrund-Synchronisation & Akku-Hinweise ---
            const Text(
              'Hintergrund-Synchronisation',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              Platform.isIOS
                  ? 'Die App ruft im Hintergrund neue Einsatzdaten ab, frühestens alle 3 Stunden. Den genauen '
                      'Zeitpunkt bestimmt iOS. Öffne die App regelmäßig, damit keine Einsätze fehlen.'
                  : 'Die App ruft automatisch alle 3 Stunden neue Einsatzdaten ab.',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),

            if (Platform.isAndroid) ...[
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.battery_saver, color: Colors.orange.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Hintergrund-Sync Optimierung',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Damit Android den 3-Stunden-Sync nicht stoppt, wähle in den Akku-Einstellungen für diese App "Unbeschränkt".',
                        style: TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _requestDisableBatteryOptimization,
                        icon: const Icon(Icons.settings),
                        label: const Text('Akku-Einstellungen öffnen'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Debug-Anzeige, falls aktiv
            if (_currentDebugState) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.bug_report, color: Colors.orange),
                    SizedBox(width: 8),
                    Text(
                      'Debug-Modus ist AKTIV',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 40),

            // --- Footer / App-Info mit verstecktem Debug-Trigger ---
            Center(
              child: GestureDetector(
                onTap: _handleCopyrightTap,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Text(
                        'Divera Stats $_versionText',
                        style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '© Marcel Gäding',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

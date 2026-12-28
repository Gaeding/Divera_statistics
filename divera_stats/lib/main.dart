import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'screens/home_screen.dart';
import 'services/sync_service.dart';
import 'ui/theme.dart';

/// Eindeutiger Task-Name für den Hintergrunddienst.
const String fetchDiveraTask = 'fetchDiveraAlarmsTask';

/// Eindeutiger Name des periodischen Tasks. Auf iOS muss er zusätzlich in
/// `Info.plist` (BGTaskSchedulerPermittedIdentifiers) und `AppDelegate.swift`
/// eingetragen sein.
const String periodicSyncTaskName = 'divera_3h_sync';

/// Globaler Notifier zur Laufzeit-Umschaltung zwischen Light- und Dark-Modus.
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

/// Einstiegspunkt für den Workmanager-Hintergrundprozess.
/// Läuft in einem separaten Isolate, um periodisch Einsatzdaten abzurufen.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != fetchDiveraTask && task != periodicSyncTaskName) return true;
    try {
      await SyncService().sync(source: 'Hintergrund (Workmanager)');
      return true;
    } catch (_) {
      // Fehler sind bereits im Aktivitätsprotokoll vermerkt.
      return false;
    }
  });
}

/// Haupt-Einstiegspunkt der Flutter-Anwendung.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Theme vor dem ersten Frame laden, damit die App nicht kurz im falschen
  // Modus erscheint. (Früher wurde runApp dafür zweimal aufgerufen.)
  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('is_dark_mode');
  if (isDarkMode != null) {
    themeNotifier.value = isDarkMode ? ThemeMode.dark : ThemeMode.light;
  }

  runApp(const MyApp());

  // Alte Versionen haben die komplette API-Antwort bei jedem Sync gespeichert.
  // Diese Datei wird beim Start entfernt; im Debug-Modus entsteht sie neu.
  await SyncService.deleteRawResponse().catchError((_) {});

  await _registerBackgroundSync();
}

Future<void> _registerBackgroundSync() async {
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      periodicSyncTaskName,
      fetchDiveraTask,
      frequency: const Duration(hours: 3),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (e) {
    debugPrint('Hintergrund-Sync konnte nicht registriert werden: $e');
  }
}

/// Wurzel-Widget der App. Lauscht auf Theme-Änderungen und steuert das Design.
class MyApp extends StatelessWidget {
  final Widget home;

  const MyApp({super.key, this.home = const HomeScreen()});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentThemeMode, child) {
        return MaterialApp(
          title: 'DIVERA Einsatzstatistik',
          debugShowCheckedModeBanner: false,
          themeMode: currentThemeMode,
          // Deutsche Systemtexte, z. B. „Einfügen“ im Textmenü
          locale: const Locale('de'),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          home: home,
        );
      },
    );
  }
}

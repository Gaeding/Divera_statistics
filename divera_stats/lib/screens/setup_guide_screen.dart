import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Einrichtungsanleitung: Accesskey finden, eintragen, Hintergrund-Sync
/// absichern und der Sonderfall mehrerer Einheiten.
///
/// Erscheint beim ersten Öffnen der App automatisch und ist danach jederzeit
/// über die Einstellungen abrufbar.
class SetupGuideScreen extends StatelessWidget {
  /// Merkt, dass die Anleitung schon einmal automatisch gezeigt wurde.
  static const String prefSeen = 'setup_guide_seen';

  const SetupGuideScreen({super.key});

  /// Öffnet die Anleitung. Liefert `true`, wenn der Nutzer direkt den
  /// Accesskey eintragen möchte.
  static Future<bool> open(BuildContext context) async {
    final enterKey = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const SetupGuideScreen()),
    );
    return enterKey ?? false;
  }

  /// Gibt genau einmal `true` zurück: beim ersten Start ohne Accesskey.
  /// Wer die App schon eingerichtet hat (Update), bekommt sie nicht ungefragt.
  static Future<bool> claimFirstStart({required bool hasApiKey}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(prefSeen) ?? false) return false;
    await prefs.setBool(prefSeen, true);
    return !hasApiKey;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Einrichtungsanleitung'),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Willkommen bei Divera Stats', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
            'Die App wertet deine Alarmierungen aus DIVERA 24/7 aus. Dafür braucht sie einen '
            'API-Key (auch Accesskey genannt) aus deinem DIVERA-Zugang.',
          ),
          const SizedBox(height: 16),
          const _GuideStep(
            number: '1',
            title: 'API-Key in DIVERA erstellen',
            lines: [
              'In der DIVERA-App: Tippe auf das Zahnrad (Einstellungen), dann auf „Account“ und '
                  '„Mehr Einstellungen öffnen“.',
              'Oder im Browser: Melde dich auf divera247.com an und öffne die Einstellungen.',
              'Scrolle im Reiter „Login“ zu „API-Schlüssel“, tippe auf „+ API-Key“ und vergib einen Namen, zum Beispiel „Divera Stats“.',
              'Kopiere den Key sofort. DIVERA zeigt ihn nur dieses eine Mal vollständig an.',
              'Lass „Erneuern“ beim persönlichen Accesskey in Ruhe: Das meldet dich überall bei DIVERA ab.',
              'Achte auf „Gültig bis“: Nach Ablauf brauchst du einen neuen Key.',
            ],
          ),
          const _GuideStep(
            number: '2',
            title: 'Accesskey in der App speichern',
            lines: [
              'Öffne in dieser App die Einstellungen (Zahnrad oben rechts).',
              'Füge den Key in das Feld „DIVERA Accesskey“ ein und tippe auf „Key speichern“.',
            ],
          ),
          const _GuideStep(
            number: '3',
            title: 'Einsätze prüfen',
            lines: [
              'Nach dem Speichern lädt die App deine Einsätze automatisch.',
              'DIVERA liefert nur Einsätze, die noch nicht archiviert sind. Ältere fehlen deshalb, '
                  'ab jetzt wächst deine Historie mit jedem Abruf.',
              'Siehst du nichts, wähle in den Einstellungen einen längeren Zeitraum für die Hauptseite.',
            ],
          ),
          if (Platform.isAndroid)
            const _GuideStep(
              number: '4',
              title: 'Abruf im Hintergrund erlauben',
              lines: [
                'Die App ruft etwa alle 3 Stunden neue Einsätze ab. Android kann das stoppen, um Akku zu sparen.',
                'Tippe unten in den Einstellungen auf „Akku-Einstellungen öffnen“ und wähle für Divera Stats '
                    '„Unbeschränkt“.',
              ],
            ),
          if (Platform.isIOS)
            const _GuideStep(
              number: '4',
              title: 'Abruf im Hintergrund erlauben',
              lines: [
                'Lass in den iPhone-Einstellungen unter Allgemein › Hintergrundaktualisierung den Schalter für '
                    'Divera Stats an.',
                'iOS entscheidet selbst, wann die App neue Einsätze abruft. Wischst du sie in der App-Übersicht '
                    'nach oben weg, stoppt der Abruf, bis du sie wieder öffnest.',
                'Öffne die App deshalb regelmäßig, damit keine Einsätze fehlen.',
              ],
            ),
          const _GuideStep(
            icon: Icons.groups,
            title: 'Sonderfall: Du bist in mehreren Einheiten',
            lines: [
              'Nutzt du DIVERA für mehrere Einheiten, zum Beispiel Feuerwehr und THW, können Einsätze fehlen '
                  'oder von der falschen Einheit stammen.',
              'Stelle dann in DIVERA (nicht in dieser App) die gewünschte Einheit als Stammeinheit ein: '
                  'Einstellungen › Mitgliedschaften › Stammeinheit wechseln.',
              'Tippe danach in dieser App auf der Hauptseite auf „Aktualisieren“ (Pfeil oben rechts).',
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Dein Accesskey wird verschlüsselt auf diesem Gerät gespeichert und nur für den Abruf bei DIVERA '
            'verwendet. Gib ihn nicht weiter.',
          ),
          const SizedBox(height: 8),
          const Text('Du findest diese Anleitung jederzeit in den Einstellungen.'),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.key),
            label: const Text('Accesskey eintragen'),
          ),
        ),
      ),
    );
  }
}

/// Ein Abschnitt der Anleitung mit Nummer (oder Symbol), Titel und Punkten.
class _GuideStep extends StatelessWidget {
  final String? number;
  final IconData? icon;
  final String title;
  final List<String> lines;

  const _GuideStep({this.number, this.icon, required this.title, required this.lines});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              child: icon != null ? Icon(icon, size: 18) : Text(number ?? ''),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  for (final line in lines) ...[const SizedBox(height: 8), Text(line)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

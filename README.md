# Divera Stats 🚒📊

Divera Stats ist eine speziell für Einsatzkräfte entwickelte Begleit-App zur Auswertung und Verwaltung von Alarmierungen aus dem DIVERA 24/7 System. 
Die Anwendung speichert alle Einsatzdaten lokal auf dem Gerät und ermöglicht eine detaillierte, historische Analyse des eigenen Einsatzgeschehens – auch ohne aktive Internetverbindung.

---

# Hauptfunktionen

* **Intelligente Einsatzübersicht:** Auflistung aller Alarme mit dynamischen Zeitfiltern (Letzte 24h, Woche, Monat, Jahr, Alle) und farbigen Badges für den individuell gesetzten Status. Namen und Farben der Status kommen direkt aus deiner DIVERA-Einheit.
* **Automatische Hintergrund-Synchronisation:** Die App ruft etwa alle 3 Stunden automatisch neue Einsätze über die DIVERA-API ab, ohne dass die App geöffnet sein muss (auf iOS bestimmt das System den genauen Zeitpunkt).
* **Statistiken & Auswertung:** Grafische Aufbereitung der Einsatzhistorie zur Analyse von Einsatzfrequenz und eigenem Ausrückeverhalten.
* **Datensparsames Backup-System:** Einsatzdaten können als JSON exportiert und auf andere Geräte übertragen werden. Exportiert werden nur Stichwort, Zeitpunkt und eigener Status – keine Adressen und keine Einsatztexte.
* **Offline-Verfügbarkeit:** Alle abgerufenen Daten werden in einer lokalen SQLite-Datenbank auf dem Smartphone gespeichert. Der Accesskey liegt im sicheren Speicher des Betriebssystems (Android Keystore / iOS Keychain).
* **Dark Mode:** Ein nativer, augenschonender Dunkelmodus für optimale Ablesbarkeit bei Nachteinsätzen.

---

# Wichtig: Wie vollständig ist die Statistik?

DIVERA liefert über die Schnittstelle nur **nicht archivierte** Alarmierungen. Die App baut ihre Historie deshalb selbst auf, indem sie regelmäßig synchronisiert. Einsätze, die archiviert werden, bevor die App sie abgerufen hat, fehlen in der Statistik. Die Statistik-Ansicht zeigt an, seit wann die App synchronisiert. Damit nichts fehlt:

* Hintergrund-Sync nicht durch Akku-Optimierung blockieren lassen (Einstellungen → „Akku-Einstellungen öffnen“).
* Vor einem Gerätewechsel ein Backup exportieren und auf dem neuen Gerät importieren.

---

# Installation & Setup (Für Endnutzer)

1. Lade dir die neueste Version der App unter **[Releases](https://github.com/Gaeding/Divera_statistics/releases/latest)** als `.apk`-Datei herunter und installiere sie auf deinem Android-Smartphone.
2. Um deine Einsatzdaten abzurufen, benötigst du einen **API-Key (Accesskey)** aus deinem DIVERA-24/7-Zugang.
3. **Wo finde ich den Key?**
* In der DIVERA-App: Zahnrad (`Einstellungen`) ➔ `Account` ➔ `Mehr Einstellungen öffnen`.
* Oder im Browser: bei DIVERA 24/7 einloggen und die `Einstellungen` öffnen.
* Tippe im Reiter `Login` unter `API-Schlüssel` auf `+ API-Key` und vergib einen Namen.
* Kopiere den Key sofort (DIVERA zeigt ihn nur einmal vollständig an) und füge ihn in der Divera Stats App unter "Einstellungen" ein.
4. **Mehrere Einheiten (z. B. Feuerwehr und THW)?** Fehlen Einsätze oder stammen sie von der falschen Einheit, stelle in DIVERA die gewünschte Einheit als Stammeinheit ein: `Einstellungen` ➔ `Mitgliedschaften` ➔ `Stammeinheit wechseln`. Danach in der App aktualisieren.

Dieselbe Anleitung erscheint beim ersten Öffnen der App und ist jederzeit unter "Einstellungen" ➔ "Einrichtungsanleitung" abrufbar.



*Hinweis zum Datenschutz: Diese App kommuniziert ausschließlich mit der offiziellen DIVERA 24/7 API. 
Der persönliche Accesskey sowie alle abgerufenen Einsatzdaten verlassen das Smartphone nicht und werden rein lokal verarbeitet.*

---

# Build-Anleitung (Für Entwickler)

Wenn du das Projekt selbst kompilieren oder weiterentwickeln möchtest, benötigst du das [Flutter SDK](https://docs.flutter.dev/get-started/install) (getestet mit Flutter 3.38.10, passend zur Gradle-Konfiguration des Projekts).

```bash
# 1. Repository klonen (die App liegt im Unterordner divera_stats/)
git clone https://github.com/Gaeding/Divera_statistics.git
cd Divera_statistics/divera_stats

# 2. Abhängigkeiten installieren
flutter pub get

# 3. Analyse und Tests ausführen
flutter analyze
flutter test

# 4. Release-APK bauen
flutter build apk --release
```

Die fertige Datei liegt anschließend unter `divera_stats/build/app/outputs/flutter-apk/app-release.apk`.

## Release-Signatur (Android)

**CI:** GitHub Actions signiert die APK mit dem Release-Key, wenn diese Repository-Secrets gesetzt sind: `ANDROID_KEYSTORE_BASE64` (Keystore als Base64), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Der Build-Schritt „Signatur anzeigen“ gibt den SHA-256-Fingerabdruck des verwendeten Zertifikats aus.

**Lokal:**

Ohne eigene Signatur wird die Release-APK mit dem Debug-Key signiert. Für echte Releases:

```bash
keytool -genkey -v -keystore ~/divera-stats-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias divera_stats
```

Dann `divera_stats/android/key.properties` anlegen (wird nicht eingecheckt):

```properties
storePassword=...
keyPassword=...
keyAlias=divera_stats
storeFile=/absoluter/pfad/divera-stats-release.jks
```

**Achtung:** Eine mit neuem Key signierte APK lässt sich nicht über eine mit dem Debug-Key signierte Version installieren. Beim ersten Wechsel vorher ein Backup exportieren, alte App deinstallieren, neue installieren, Backup importieren.

## iOS-Testbau

Der Workflow `iOS-Testbau` baut die App auf einem Mac von GitHub ohne Signatur und startet sie im iPhone-Simulator. Lokal geht es nur auf einem Mac mit Xcode und CocoaPods:

```bash
flutter build ios --release --no-codesign
```

Für die Installation auf einem iPhone muss die App mit einem Apple-Konto signiert werden. TestFlight und App Store sind noch nicht eingerichtet.

## Projektstruktur

```
divera_stats/lib/
├── logic/      Filter (Zeitraum, Stichwort, Status) und Statistik – reine Dart-Klassen
├── models/     Alarm, Status-Definitionen
├── services/   DIVERA-API, Parser, Datenbank, Sync, Backup, Key-Speicher, Protokoll
├── screens/    Bildschirme
├── widgets/    Wiederverwendbare Diagramme
└── ui/         Farben
divera_stats/test/   Unit- und Widget-Tests (gleiche Struktur wie lib/)
```

Jeder Push und Pull Request wird per GitHub Actions mit `flutter analyze` und `flutter test` geprüft.

---

# Tech-Stack

Dieses Projekt wurde mit folgenden Kerntechnologien umgesetzt:

* **Framework:** Flutter / Dart
* **Lokale Datenbank:** `sqflite`
* **Sicherer Key-Speicher:** `flutter_secure_storage`
* **Hintergrunddienste:** `workmanager`
* **Netzwerk:** `http`
* **Datenverwaltung & Export:** `shared_preferences`, `share_plus`, `path_provider`

---

# Roadmap / Geplante Features

* [x] Datenschutzkonformer Backup-Export
* [x] Erweitertes Hintergrund-Logging (72h)
* [x] iOS-Build (unsigniert über Codemagic)
* [ ] iOS-Veröffentlichung im App Store
* [x] Eigene App-ID `de.gaeding.diverastats` (Android und iOS)
* [x] Weitere Diagrammtypen in der Statistik-Ansicht
* [x] Individuelle Filterung nach Einsatzstichworten

---

# Haftungsausschluss (Disclaimer)

**Dies ist ein inoffizielles Community-Projekt und keine offizielle Software der DIVERA GmbH.**
Die Nutzung dieser App erfolgt auf eigene Gefahr. Für verpasste Alarmierungen, fehlerhafte Darstellungen, Datenverlust oder sonstige technische Ausfälle wird keinerlei Haftung übernommen. **Diese App ersetzt unter keinen Umständen den offiziellen digitalen Meldeempfänger (Pager) oder die offizielle DIVERA 24/7-App.**

---

# Lizenz

Dieses Projekt steht unter der **MIT License**.
© 2026 Marcel Gäding

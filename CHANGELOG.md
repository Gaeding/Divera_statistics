# Changelog

## v1.3.0

### Übersichtlicher aufgebaut
* **Hauptseite:** Der Zeitraum steht als Auswahl direkt über der Liste statt in den Einstellungen. Jeder Einsatz zeigt ein Symbol für seine Kategorie, der Status steht daneben in seiner Farbe.
* **Statistik:** Drei Reiter (Überblick, Beteiligung, Zeiten) statt einer langen Seite. Der Filter bleibt beim Scrollen sichtbar und lässt sich mit einem Tipp zurücksetzen.
* **Einstellungen:** Gruppen für Abruf, Anzeige und Backup. Das Design folgt auf Wunsch wieder dem System.
* Einheitliche Farben und Begriffe, besser lesbare Hilfstexte, deutsche Systemtexte (z. B. „Einfügen“).

### Fehlerbehebungen
* **Fehlgeschlagener Abruf:** Die Hauptseite zeigt einen deutlichen Hinweis mit Grund und letztem erfolgreichen Abruf, bis der Abruf wieder klappt.
* **Aktualisierung:** Kommt die App aus dem Hintergrund zurück, lädt sie neue Einsätze von selbst.
* **Monatsdiagramm:** Bleibt auch bei mehreren Jahren lesbar. Monate ohne Einsätze erscheinen als Lücke. In der Tagesansicht lässt sich durch die Monate blättern.
* Die Tagesansicht bleibt nach einem Filterwechsel nicht mehr auf einem alten Monat stehen.
* Der Hinweis zur Datenbasis stimmt auch nach einem Backup-Import.
* Einsätze ohne Text klappen nicht mehr leer auf.
* Der gespeicherte API-Key wird nicht mehr im Klartext angezeigt; Löschen fragt nach.
* Gelöschte Stichwort-Kategorien lassen sich direkt wiederherstellen.

## v1.2.1

### Fehlerbehebungen
* **Statusnamen nach Import:** Backups enthalten jetzt auch Namen und Farben der Status. Einsätze aus App-Versionen bis 1.1.0 behalten ihre bisherigen Statusnamen, auch bevor der erste Abruf gelungen ist.
* **TH-Stichworte:** Zusammengeschriebene Stichworte wie „THGAS“ und „THPDRZS“ zählen jetzt als TH.
* Die Einstellungen zeigen wieder „Build 112“.

## v1.2.0

### Funktioniert jetzt für alle Einheiten
* **Status-Rückmeldungen kommen aus DIVERA:** Namen und Farben der eigenen Status („3 Min“, „8 Min“, …) werden aus der API gelesen statt fest im Code zu stehen. Bisher funktionierte die Anzeige nur für eine einzige Einheit; bei allen anderen fielen Einsätze sogar komplett aus der Statistik.
* Einsätze mit unbekannter Status-ID werden als „Status <ID>“ angezeigt und mitgezählt.

### Einrichtungsanleitung
* Beim ersten Öffnen erscheint eine Schritt-für-Schritt-Anleitung (API-Key in DIVERA erstellen, eintragen, Hintergrund-Abruf erlauben). Sie ist jederzeit in den Einstellungen abrufbar.
* Sonderfall mehrere Einheiten (z. B. Feuerwehr und THW): Die Anleitung erklärt, wie man in DIVERA die Stammeinheit wechselt.

### Statistik
* **Kennzahlen:** Einsätze im laufenden Jahr, Durchschnitt pro Monat, letzter Einsatz und stärkster Tag.
* **Jahresvergleich:** laufendes Jahr und Vorjahr Monat für Monat, dazu der Stand beider Jahre bis zum heutigen Kalendertag. Reicht die gespeicherte Historie nicht aus, weist die App darauf hin.
* **Eigene Beteiligung:** Anteil der Einsätze mit Zusage, gesamt und je Monat. Welche Status als Zusage zählen, legst du selbst fest.
* **Heatmap:** Einsätze nach Wochentag und Uhrzeit in Zwei-Stunden-Blöcken.
* **Eigene Stichwort-Kategorien:** Unter „Einstellungen“ lassen sich Namen, Kürzel und Reihenfolge festlegen. BMA, FEU und TH bleiben als Vorgabe.
* **Mehrere Einheiten:** Einsätze werden je Einheit gespeichert. Nach einem Wechsel der Stammeinheit bleiben die Statusnamen der alten Einheit erhalten, und die Statistik bekommt einen Einheiten-Filter.

### Backup-Erinnerung
* Die Hauptseite erinnert an ein Backup, wenn das letzte mindestens 30 Tage alt ist und neue Einsätze dazugekommen sind. In den Einstellungen abschaltbar.

### Datenschutz & Sicherheit
* Der Accesskey liegt jetzt im sicheren Speicher des Betriebssystems (Android Keystore / iOS Keychain). Ein vorhandener Key wird beim ersten Start automatisch übernommen.
* Der Backup-Export enthält nur noch Stichwort, Zeitpunkt, eigenen Status und Einheit. **Einsatztexte werden nicht mehr exportiert**, weil sie oft Adressen, Namen oder Patienteninformationen enthalten.
* Die komplette API-Antwort wird nur noch im Debug-Modus gespeichert. Alte Rohdaten-Dateien werden beim Start gelöscht.
* Fehlermeldungen enthalten nie den Accesskey.

### Fehlerbehebungen
* **Backup-Import:** Datumswerte wurden beim Import um den Faktor 1000 falsch gelesen (Einsätze im Jahr ~58000). Bereits betroffene Datensätze werden beim Update automatisch repariert.
* Backup-Import überschreibt keine lokalen Einsätze mehr (vorher gingen Adressen und Texte verloren).
* Stichwort-Filter und Stichwort-Diagramm zählen jetzt identisch. „TH“ wird nur noch als eigenes Wort erkannt („MITHILFE“ ist kein TH-Einsatz).
* Monatsdiagramm ist über den Jahreswechsel chronologisch sortiert (vorher stand 01/26 vor 12/25).
* „Letzter Monat“ / „Letztes Jahr“ sind kalendarisch statt pauschal 30/365 Tage.
* Einsätze ohne Zeitstempel werden verworfen statt mit dem aktuellen Datum gespeichert.
* Das Aktivitätsprotokoll wird auf 72 Stunden gekürzt und wächst nicht mehr unbegrenzt.
* App-Start ruft `runApp` nur noch einmal auf; das Theme wird vor dem ersten Frame geladen.
* Statusleiste wird nicht mehr dauerhaft ausgeblendet.
* Mehrere Abstürze/Warnungen durch `setState` nach dem Schließen eines Screens behoben.

### Entwicklung
* Filter- und Statistiklogik in eigene, testbare Klassen ausgelagert (`lib/logic/`).
* Gemeinsamer `SyncService` für Vordergrund- und Hintergrund-Sync.
* 63 automatisierte Tests (Parsing, API, Datenbank inkl. Migration, Backup, Filter, Statistik, Statistik-Screen).
* GitHub Actions CI: `flutter analyze` und `flutter test` bei jedem Push und Pull Request.
* Android: Release-Signatur über `android/key.properties` bzw. GitHub-Secrets; CI baut eine signierte APK.
* Eigene App-ID `de.gaeding.diverastats` statt `com.example.divera_stats`. **Einmalig Neuinstallation nötig:** vorher in der alten App ein Backup exportieren und danach importieren.
* iOS: Hintergrund-Sync (BGTaskScheduler) konfiguriert.
* Versionsnummer wird aus `pubspec.yaml` gelesen statt im Code gepflegt.

## v1.1.0

### **Neue Funktionen & Features**

* **Stundengenaues Uhrzeit-Diagramm:** Ein neues Balkendiagramm zeigt die Einsatzverteilung exakt nach Tagesstunden (0 bis 23 Uhr) an.
* **Erweiterte Stichwort-Analyse:** Ein zusätzliches Diagramm unterscheidet Einsätze nun übersichtlich nach den Hauptkategorien **FEU** (Feuer), **TH** (Technische Hilfeleistung), **BMA** (Brandmeldeanlage) und **Sonstige**.
* **Monats-Drill-Down mit Tagesansicht:** Durch Antippen eines Monatsbalkens schaltet das Diagramm tagesgenau auf die Ansicht des jeweiligen Monats (Tag 1 bis Ende des Monats) um.
* **Multi-Select Status-Filter:** Status-Rückmeldungen lassen sich nun bequem über eine Checkbox-Mehrfachauswahl filtern (standardmäßig sind alle Stati aktiviert).
* **API-Key Setup-Anleitung:** Eine integrierte Schritt-für-Schritt-Anleitung (abrufbar über die Hilfe-Buttons in den Einstellungen) unterstützt neue Nutzer beim Abrufen des DIVERA 24/7 API-Accesskeys.

### **Verbesserungen & UI-Optimierungen**

* **Stabile Stichwort-Filter:** Die Hauptgruppen **FEU** und **TH** sind fest im Dropdown-Filter verankert.
* **Optimierte Filter-UI:** Kompaktere Anordnung der "Alle/Keine"-Schaltflächen für die Status-Rückmeldungen für eine perfekte Darstellung auf allen Bildschirmgrößen.
* **Erweiterter Backup-Export:** Exportiert Einsatzdaten zuverlässig im JSON-Format, während sensible Adressdaten konsequent weggelassen werden.

### **Unter der Haube (Entwicklung & Stabilität)**

* Performance-Optimierungen beim Laden lokaler SQLite-Datenbanken (`DatabaseHelper`).
* Verfeinertes Aktivitäts-Logging (`app_activity.log`) zur präzisen Nachverfolgung von Vordergrund- und Hintergrund-Synchronisationen (Workmanager).

---

### English

#### **New Functions & Features**

* **Hourly Distribution Chart:** A new bar chart displays the alarm distribution precisely by hour of the day (0 to 23 hours).
* **Extended Keyword Analysis:** An additional chart categorizes alarms clearly into main groups such as **FEU** (Fire), **TH** (Technical Rescue), **BMA** (Fire Alarm System), and **Others**.
* **Monthly Drill-Down with Daily View:** Tapping on a monthly bar seamlessly switches the chart to a day-by-day view (Day 1 to the end of the month) for that specific month.
* **Multi-Select Status Filter:** Status responses can now be easily filtered using a multi-select checkbox list (all statuses are enabled by default).
* **API Key Setup Guide:** An integrated step-by-step guide (accessible via help buttons in the settings) assists new users in retrieving their DIVERA 24/7 API access key.

#### **Improvements & UI Optimizations**

* **Stable Keyword Filters:** The main groups **FEU** and **TH** are permanently anchored in the dropdown filter.
* **Optimized Filter UI:** A more compact arrangement of the "All/None" buttons for status responses to ensure a flawless layout across all screen sizes.
* **Advanced Backup Export:** Reliably exports alarm data in JSON format while consistently omitting sensitive address data.

#### **Under the Hood (Development & Stability)**

* Performance optimizations when loading local SQLite databases (`DatabaseHelper`).
* Refined activity logging (`app_activity.log`) for precise tracking of foreground and background synchronizations (Workmanager).
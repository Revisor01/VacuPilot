# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden in dieser Datei dokumentiert.

Das Format basiert auf [Keep a Changelog 1.1.0](https://keepachangelog.com/de/1.1.0/),
dieses Projekt folgt [Semantic Versioning 2.0.0](https://semver.org/lang/de/).

> **Hinweis zur Versionierung:** Die App-Store-Version ist die maßgebliche Version
> (`MARKETING_VERSION` in `ValetudoApp/project.yml`). Interne Entwicklungszyklen
> (v2.0.0–v4.0.1) sind keine ausgelieferten Versionen — sie sind unten den
> jeweiligen Store-Builds zugeordnet.

## [Unreleased] - 1.1.7

## [1.1.6] - 2026-12-16

### Hinzugefügt
- Meldet ein Roboter einen Fehler, nennen Roboterliste und Roboteransicht jetzt die konkrete Ursache statt nur „Fehler“, mit einer verständlichen Erklärung, was zu tun ist; die Farbe zeigt, wie ernst es ist, und die Originalmeldung des Roboters steht klein darunter.
- Ein Roboter kann neben der Heimadresse eine zweite Adresse für unterwegs bekommen. Die App nimmt automatisch die erreichbare und prüft nach jedem Netzwechsel neu; ein Symbol in der Roboterliste zeigt, ob sie über Zuhause oder Unterwegs verbunden ist. Name, Orte und Benachrichtigungen bleiben dabei dieselben, ein zweiter Eintrag für denselben Roboter ist nicht mehr nötig. Das Symbol steht auch in der Roboteransicht in der Statuszeile, rechts neben den anderen Hinweisen.
- In der Roboteransicht sammelt eine Glocke oben rechts alle Meldungen des Roboters an einem Ort: Fehler mit Erklärung und Abhilfe, fast leere Verbrauchsteile, Stationsteile, offene Ereignisse und Firmware-Updates. Ein Punkt an der Glocke zeigt, dass etwas neu ist: rot für Fehler, orange für Warnungen, blau für Updates. Ereignisse lassen sich dort als erledigt markieren, ein Update lässt sich direkt starten.
- Die Meldungsglocke zeigt unter den offenen Meldungen einen Verlauf dessen, was die App gemeldet hat: „Reinigung abgeschlossen“ mit Fläche, Dauer und, wenn die Räume in der App gestartet wurden, den gereinigten Räumen, dazu Fehler, Festfahren, Station und Verbrauchsteile. Der Verlauf bleibt bis zu 14 Tage oder 50 Einträge auf dem Gerät, lässt sich einzeln oder ganz löschen und färbt den Punkt an der Glocke nicht ein.
- In den Einstellungen führt „Rezension schreiben“ direkt zur Bewertungsseite von VacuPilot im App Store.
- In den Einstellungen unter „Über“ gibt es die Seite „Bildnachweise und Lizenzen“ mit dem vollständigen Lizenztext, auch ohne Internet lesbar.

### Geändert
- Statt der einmaligen Erinnerung bittet VacuPilot jetzt bei jeder fünften Öffnung abwechselnd um Unterstützung oder um eine Bewertung, nur in der Roboterliste und nie mitten in Karte oder Fernsteuerung; wer schon unterstützt hat, wird nur noch um eine Bewertung gebeten.
- Unterstützung und Rezension stehen jetzt ganz oben in den Einstellungen.
- Die ausführliche Fehlerkarte steht jetzt in der Meldungsglocke; die Roboteransicht nennt den Fehler weiter kurz in der Statuszeile.
- Fehler unter „Ereignisse“ in der Roboteransicht stehen jetzt auf Deutsch mit derselben Erklärung wie die Fehlerkarte, dazu mit lesbarem Datum statt Zeitstempel.
- Die Benachrichtigung bei einem Fehler sagt jetzt, was los ist und was hilft, statt nur den Statuswert zu nennen.
- Wechselt der Roboter in kurzer Folge zwischen Fehler und Pause, kommt für denselben Fehler nur noch eine Benachrichtigung; eine genauere Meldung ersetzt eine vorherige ohne Angaben.

### Behoben
- Die Kurzbefehle und Siri-Befehle (Roboter starten, stoppen, pausieren, nach Hause schicken, Räume reinigen, zu Ort fahren) fanden nach dem Umzug der Zugangsdaten keinen Roboter mehr; sie lesen die Roboter jetzt am selben Ort wie die App.
- Beim Wechsel zwischen WLAN und Mobilfunk blieb die Roboteransicht auf dem alten Stand, bis man sie verließ; die App verbindet sich jetzt nach jedem Netzwechsel sofort neu und zeigt die genutzte Adresse richtig an.
- Bei geschlossener App kamen keine Benachrichtigungen, weil die Prüfung im Hintergrund die gespeicherten Roboter nicht fand; sie liest die Roboter jetzt am selben Ort wie die App und kommt auch bei gesperrtem Gerät an die Zugangsdaten.
- Nach einer Reinigung kam die Meldung „Reinigung abgeschlossen“ bei laufender App teils doppelt; jede Reinigung wird jetzt genau einmal gemeldet, sobald der Roboter wieder an der Station ist oder steht, und nicht beim Zwischenladen mitten in einer Reinigung.
- Die Meldung „Reinigung abgeschlossen“ nennt jetzt die gereinigte Fläche, auch aus der Prüfung im Hintergrund; bisher fehlte sie.
- War die App zwischendurch geöffnet, konnte „Reinigung abgeschlossen“ für dieselbe Reinigung später aus dem Hintergrund noch einmal kommen; jede Reinigung wird jetzt nur einmal gemeldet.
- „Verbindung testen“ beim Hinzufügen eines Roboters schlug mit Benutzername und Passwort fehl, obwohl die Angaben stimmten; der Test nutzt jetzt das eingegebene Passwort.
- Das orange Schloss für eine unverschlüsselte Verbindung richtet sich jetzt nach der gerade genutzten Adresse; unterwegs über https erscheint es nicht mehr.

## [1.1.5] - 2026-11-17

### Hinzugefügt
- Der Hinweis auf ein Firmware-Update lässt sich je Roboter für eine Version überspringen; er kommt erst mit der nächsten Version wieder, und installieren lässt sich die übersprungene Version weiterhin in den Geräteinformationen des Roboters ([#31](https://github.com/Revisor01/VacuPilot/issues/31)).

### Behoben
- Brechen die Stationsanzeigen unter der Kartenvorschau in zwei Reihen um, hat die untere Reihe Abstand zum Kartenrand und wirkt nicht mehr abgeschnitten ([#30](https://github.com/Revisor01/VacuPilot/issues/30)).

## [1.1.4] - 2026-11-01

### Hinzugefügt
- Bei Stationen, die Frischwasser, Schmutzwasser, Reinigungsmittel und Staubbeutel melden (etwa Dreame X40 Master), zeigt die Roboteransicht deren Stand, und die App benachrichtigt, sobald etwas leer, voll oder nicht eingesetzt ist ([#26](https://github.com/Revisor01/VacuPilot/issues/26)).

### Geändert
- Neue Lizenz: GNU AGPL v3.0 statt GPL-3.0: Die Pflicht, Änderungen offenzulegen, gilt jetzt auch für den Betrieb als Webdienst.

### Sonstiges

- Release-Builds entstehen in Xcode Cloud und starten nur noch von Hand, über den Release-Knopf auf GitHub statt bei jedem Push.
- Die README gibt es jetzt auch auf Deutsch; Vorlagen für Issues und Pull Requests sowie die Hinweise zu Sicherheit und Mitmachen sind zweisprachig.
- Die englischen Hinweise für Beiträge sind jetzt so vollständig wie die deutschen.

## [1.1.3] - 2026-10-24

### Behoben

- Auf Midea-Robotern wie der Eureka J15 Pro Ultra lädt die Karte wieder. Sobald
  der Roboter Teppiche erkannt hatte, blieb sie leer: Die Firmware meldet deren
  Nummer als Zahl statt als Text. Gefunden und behoben von
  [Juli-L](https://github.com/Juli-L) in
  [#4](https://github.com/Revisor01/VacuPilot/pull/4).
- Ein einzelnes Kartenelement, das die App nicht lesen kann, wird übersprungen,
  statt die ganze Karte leer zu lassen.
- In der Liste der erkannten Hindernisse stehen nur noch echte Hindernisse.
  Bisher konnten erkannte Teppiche dort als unbekannte Hindernisse ohne Foto
  auftauchen (Dreame).

## [1.1.2] - 2026-10-22

### Behoben

- Die neuen Trockenzeiten der Mopp-Station („5 Stunden“ und „Leise“) werden
  übersetzt angezeigt statt als „5H“ oder „Quiet“.
- Verbrauchsteile wie der Auflockerer einer Walzenmopp-Station, Reinigungsmittel
  oder Teile der Station tragen jetzt deutsche Namen statt englischer Rohwerte.

## [1.1.1] - 2026-10-08

### Behoben

- Die Beschreibung im App Store zeigte Formatierungszeichen (`**`) statt
  hervorgehobener Überschriften. An der App selbst ändert sich nichts.

## [1.1.0] - 2026-10-07

### Hinzugefügt

- Teppich als Bodenbelag für Räume — in den drei Abstufungen Teppich,
  kurzflorig und hochflorig, mit eigener Darstellung in der Karte.
- Markierungen in der Karte: Türschwellen, Vorhänge und Rampen lassen sich
  anzeigen, einzeichnen und wieder löschen. Welche Arten zur Auswahl stehen,
  richtet sich nach dem jeweiligen Roboter.

### Behoben

- Bodenbeläge, die die App noch nicht kennt, werden jetzt lesbar angezeigt statt
  weggelassen. Bisher blieb ein Raum mit einem neueren Belag ohne Angabe.
- MQTT-Einstellungen bleiben auch mit der kommenden Firmware ladbar und
  speicherbar; Schalter, die die Firmware nicht mehr kennt, werden ausgeblendet.
- Beim Speichern der MQTT-Einstellungen gingen zusätzlich freigegebene
  Roboter-Funktionen verloren — sie bleiben jetzt erhalten.

### Geändert

- Build-Nummer im Repo auf den tatsächlich ausgelieferten Stand gezogen
  (`CURRENT_PROJECT_VERSION` 97 → 99), `MARKETING_VERSION` auf `1.0.0`
  normalisiert.

### Sonstiges

- Festgehalten, mit welchen Firmware-Versionen die App getestet ist und welche
  Neuerungen neuerer Firmware noch nicht abgedeckt sind.

### Entfernt

- **Screenshot-Generator `ValetudoApp/AppStore/`** (Next.js-App inkl. 27
  Store-Screenshots): Die Grafiken entstehen jetzt in einem eigenen Projekt
  außerhalb dieses Repositorys, alle Screenshots waren dort byte-identisch
  vorhanden. Damit entfallen zugleich sämtliche 22 Dependabot-Alerts, die
  ausschließlich aus dessen `next`-Abhängigkeit stammten.
- Altlasten aus dem Repo-Root: `SUPPORT-AUFTRAG.md` (umgesetzter
  Implementierungsauftrag — `SupportManager.swift` existiert), loses `AppIcon.png`
  (liegt im Asset-Katalog), XCResult-Archiv von Build 11, `.playwright-mcp/`-Logs.

### Behoben

- README: Icon-Verweis zeigte auf das entfernte `AppIcon.png` (kaputtes Bild),
  jetzt auf den Asset-Katalog. App-Store-Abschnitt sagte „Coming soon“, obwohl
  die App live ist — Store-Link ergänzt. Release-Datum in der Versionstabelle
  von 2026-04 auf 2025-12 korrigiert.

### Sicherheit

- Dependabot-Alerts, automatische Security-Updates und CodeQL-Code-Scanning
  für das Repository aktiviert.

## [1.0.0] — 2025-12-20

Erstveröffentlichung im App Store (Build 99, Stand 2026-06-10).

Native iOS-App zur Steuerung von Saugrobotern im lokalen Netzwerk über die
REST-API v2 — ohne Cloud, ohne Tracking, ohne Konto.

### Hinzugefügt

- **Roboter-Verwaltung:** Hinzufügen, Bearbeiten und Entfernen von Robotern per
  LAN; Credentials sicher im iOS-Keychain.
- **Automatische Erkennung:** mDNS/Bonjour-Discovery (`_valetudo._tcp`) mit
  parallelem IP-Scan als Fallback.
- **Live-Karte:** Interaktive Kartenansicht mit Zoom/Pan, Raumdarstellung, Zonen
  und Echtzeit-Updates via Server-Sent Events (Polling als Fallback).
- **Reinigung:** Raumauswahl mit frei wählbarer Reihenfolge, Wiederholungen
  (1×/2×/3×), Zonenreinigung, GoTo-Presets sowie Start/Stop/Pause/Home.
- **Kartenbearbeitung:** Räume teilen, zusammenführen und benennen; virtuelle
  Wände und Sperrzonen.
- **Timer:** Reinigungszeitpläne erstellen, bearbeiten und löschen.
- **Manuelle Steuerung:** Touchpad-Steuerung mit High-Resolution-Velocity.
- **Verbrauchsmaterial:** Reststandsanzeige inklusive Benachrichtigung bei
  niedrigem Stand.
- **OTA-Updates:** Geführter Update-Prozess mit Fortschrittsanzeige,
  Vollbild-Sperre während Apply/Reboot und automatischer Neustart-Erkennung.
- **Siri & Kurzbefehle:** Sprachsteuerung über App Intents.
- **Benachrichtigungen:** Lokale Hinweise zu fertiger Reinigung, Fehlern und
  Verbrauchsmaterial; Hintergrund-Überwachung via `BGAppRefreshTask`.
- **Weiteres:** Onboarding, Demo-Modus, Dark Mode, Karten-Cache für den
  Offline-Fall, Unterstützer-Funktion via StoreKit 2.
- **Lokalisierung:** Deutsch, Englisch und Französisch (FR aus der Community).

### Interne Entwicklungszyklen bis zu diesem Release

- **v2.0.0 — Update Process Hardening** (2026-04-01): `UpdatePhase`-State-Machine
  als Single Source of Truth, Re-Entrancy-Guards, Fehler-States, Idle-Timer und
  Background-Task-Schutz während des Apply-Vorgangs.
- **v2.1.0 — Architecture & Background** (2026-04-02): Migration auf
  `@Observable`, `BackgroundMonitorService`, `MapCacheService`.
- **v2.2.0 — Room Interaction & Cleaning Order** (2026-04-04): Raumauswahl von
  `Set` auf geordnetes Array umgestellt, damit die Auswahlreihenfolge der
  Reinigungsreihenfolge entspricht.
- **v3.0.0 — Quality, Performance & Hardening** (2026-04-05): Zentraler
  `ErrorRouter`, durchgängiges `os.Logger`-Logging statt `print()`, vereinheitlichte
  Kartengeometrie (`MapGeometry.swift`), O(1)-Hit-Testing für Raum-Taps,
  vorgerenderte Karten-Ebenen auf Hintergrund-Thread, Aufspaltung großer Views
  (u. a. `RobotDetailView` 1210 → 143 Zeilen), XCTest-Target mit Unit-Tests.
- **v4.0.0 — App Store Release** (2026-04-29): Store-Listing in DE/EN/FR,
  Screenshot-Generator, Bonjour-Hostname-Korrektur.
- **v4.0.1 — OTA Hotfix** (2026-05-27): Install-Button, Auto-Refresh nach Reboot,
  Warnung beim Verlassen während eines Updates.

### Behoben (Auswahl, bis Build 99)

- Karte fror beim Öffnen ein — RLE-Dekompression und `segmentInfos`-Berechnung
  vollständig vom Main-Thread verlagert.
- Endlose Re-Render-Schleife in `MapContentView`.
- SSE-Reconnects mit exponentiellem Backoff und Wiederholungslimit, um
  Actor-Starvation zu verhindern.
- Roboter wurden fälschlich als „nicht erreichbar“ angezeigt.
- Rundungsfehler bei der Pixel-Koordinaten-Umrechnung (Zonen, GoTo, Raum-Teilung).
- Links/Rechts-Steuerung in der manuellen Steuerung war vertauscht.
- 401-Leak beim Navigieren zwischen Robotern; stille Update-Prüfung.
- Verlorene SSL-Einstellungen beim Speichern eines Roboters.

### Sicherheit

- Zugangsdaten ausschließlich im iOS-Keychain, nie in `UserDefaults`.
- Warnbanner und Lock-Icon bei unverschlüsselten HTTP-Verbindungen und
  aktiviertem SSL-Bypass.

### App-Review-Anpassungen

- Umbenennung von „ValetudiOS“ zu **VacuPilot** (App-Store-Guidelines 5.2.5 und
  5.2.1: „iOS“ im Namen unzulässig, fremder Projektname nicht autorisiert).
- Nennungen der fremden Marke in App und Store-Texten auf beschreibende
  Kompatibilitätshinweise reduziert (Guideline 5.2.1).
- App auf iPhone-only umgestellt; `ITSAppUsesNonExemptEncryption` in
  `project.yml` verankert.

[Unreleased]: https://github.com/Revisor01/VacuPilot/compare/1.1.6...HEAD
[1.1.6]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.6
[1.1.5]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.5
[1.1.4]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.4
[1.1.3]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.3
[1.1.2]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.2
[1.1.1]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.1
[1.1.0]: https://github.com/Revisor01/VacuPilot/releases/tag/1.1.0
[1.0.0]: https://github.com/Revisor01/VacuPilot/releases/tag/v1.0.0

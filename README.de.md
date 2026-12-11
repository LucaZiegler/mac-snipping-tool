<p align="center">
  <img src="docs/images/icon.png" width="128" alt="Icon von Snipping Tool für Mac">
</p>

<h1 align="center">Snipping Tool für Mac</h1>

<p align="center">
  Das Snipping Tool aus Windows 11, nativ für macOS nachgebaut.<br>
  Tastenkürzel drücken, Bereich aufziehen, einfügen. Fertig.
</p>

<p align="center">
  <a href="README.md">English</a> · <b>Deutsch</b>
</p>

<p align="center">
  <img src="docs/images/editor-dark.png" alt="Editor im dunklen Design mit Markierungen">
</p>

## Warum?

Bildschirmfotos unter macOS (`⌘⇧4`, `⌘⇧5`) landen als Datei auf dem Schreibtisch. Für die Zwischenablage muss man zusätzlich <kbd>Control</kbd> halten. Wer von Windows kommt, kennt es einfacher: **Ausschnitt ziehen, und er ist schon in der Zwischenablage**, mit einem kleinen Editor einen Klick entfernt.

Diese App bringt genau das auf den Mac, im Aussehen und Aufbau des Snipping Tools aus Windows 11. Sie ist eine kleine, native Swift-App ohne Abhängigkeiten.

## Funktionen

- **Globales Tastenkürzel**: standardmäßig <kbd>⌃ Control</kbd> <kbd>⇧ Umschalt</kbd> <kbd>S</kbd> (einstellbar, funktioniert auch ohne offenes Fenster)
- **Vier Ausschnittmodi**: Rechteck, Fenster, Vollbild und Freihandform, auf eingefrorenem, abgedunkeltem Bildschirm
- **Direkt in die Zwischenablage** nach jedem Ausschnitt; danach ist wieder die App aktiv, aus der du kamst, damit du sofort einfügen kannst
- **Automatisches Speichern** des Originals in `~/Bilder/Screenshots` (abschaltbar, Ordner wählbar)
- **Benachrichtigung** unten rechts mit Vorschau; ein Klick öffnet den Editor
- **Editor** mit Kugelschreiber und Textmarker (Windows-Ink-Palette), Radierer, Formen, Text, Lineal, Zuschneiden, Rückgängig/Wiederholen und Zoom
- **Textaktionen** (Texterkennung auf dem Gerät mit Apple Vision): Text kopieren, E-Mail-Adressen und Telefonnummern schnell schwärzen
- **Textextraktor**: beliebigen Bereich auswählen, der Text landet in der Zwischenablage
- **Verzögerung** (3, 5 oder 10 Sekunden), Ausschnittkontur, mehrere Fenster, helles/dunkles Design
- **Symbol in der Menüleiste** und **Start bei Anmeldung**
- Speichern als PNG oder JPEG, Teilen, Drucken, vorhandene Bilder öffnen

## Installation

### Herunterladen

1. `Snipping-Tool.zip` aus dem [neuesten Release](https://github.com/LucaZiegler/mac-snipping-tool/releases/latest) laden.
2. Entpacken und **Snipping Tool.app** nach `/Programme` ziehen.
3. Öffnen. Die Releases sind nicht von Apple notarisiert, deshalb beim ersten Start einmalig:
   - **Systemeinstellungen › Datenschutz & Sicherheit**, nach unten scrollen, **Trotzdem öffnen**, oder
   - einmal `xattr -dr com.apple.quarantine "/Applications/Snipping Tool.app"` ausführen.

### Selbst bauen

Benötigt macOS 14 oder neuer und Xcode 15.3+ (oder die Swift-5.10-Kommandozeilenwerkzeuge).

```bash
git clone https://github.com/LucaZiegler/mac-snipping-tool.git
cd mac-snipping-tool
./build.sh            # baut "build/Snipping Tool.app"
./build.sh install    # baut und kopiert nach /Applications
```

## Erster Start

Beim ersten Ausschnitt fragt macOS nach der Berechtigung **Bildschirm- & Systemaudioaufnahme**. Erlaube sie unter **Systemeinstellungen › Datenschutz & Sicherheit › Bildschirm- & Systemaudioaufnahme** und starte die App neu.

## Bedienung

| Aktion | Tastenkürzel |
| --- | --- |
| Neuer Ausschnitt (überall) | <kbd>⌃</kbd> <kbd>⇧</kbd> <kbd>S</kbd> (einstellbar) |
| Neuer Ausschnitt (in der App) | <kbd>⌘</kbd> <kbd>N</kbd> |
| Textextraktor | <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>T</kbd> |
| Ausschnitt abbrechen | <kbd>Esc</kbd> oder Rechtsklick |
| Kopieren / Speichern unter | <kbd>⌘</kbd> <kbd>C</kbd> / <kbd>⌘</kbd> <kbd>S</kbd> |
| Rückgängig / Wiederholen | <kbd>⌘</kbd> <kbd>Z</kbd> / <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>Z</kbd> oder <kbd>⌘</kbd> <kbd>Y</kbd> |
| Zuschnitt anwenden / abbrechen | <kbd>Return</kbd> / <kbd>Esc</kbd> |
| Gerade Linie, Quadrat, 45° | beim Zeichnen <kbd>⇧</kbd> halten |
| Lineal drehen | darüber scrollen |

Ein erneuter Klick auf das gewählte Werkzeug öffnet seine Optionen (Farbe, Größe).

## Häufige Fragen

<details>
<summary><b>Kann ich <kbd>⌘⇧4</kbd> oder <kbd>⌘⇧S</kbd> als Kürzel nehmen?</b></summary>

Ja, in den Einstellungen. <kbd>⌘⇧4</kbd> und <kbd>⌘⇧5</kbd> gehören macOS: schalte sie vorher unter **Systemeinstellungen › Tastatur › Tastaturkurzbefehle › Bildschirmfotos** aus. <kbd>⌘⇧S</kbd> ist in den meisten Apps „Speichern unter“ und deshalb nicht voreingestellt.
</details>

<details>
<summary><b>Warum fragt macOS immer wieder nach der Bildschirmaufnahme?</b></summary>

macOS 15 und neuer fragen gelegentlich erneut nach. Außerdem bekommt ein Build ohne Entwicklerzertifikat bei jedem Bauen eine neue Identität. Mit `SIGN_ID="Apple Development: …" ./build.sh` bleibt die Berechtigung erhalten.
</details>

<details>
<summary><b>Werden Daten übertragen?</b></summary>

Nein. Screenshots, Texterkennung und Einstellungen bleiben auf deinem Mac. Die App stellt keine Netzwerkverbindungen her.
</details>

## Mitmachen

Pull Requests sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md).

## Hinweis

Dies ist ein unabhängiges Open-Source-Projekt und **steht in keiner Verbindung zu Microsoft**. „Windows“ und „Snipping Tool“ sind Marken der Microsoft Corporation. Die App enthält keinen Code, keine Icons, Schriften oder sonstigen Inhalte von Microsoft.

## Lizenz

[MIT](LICENSE)

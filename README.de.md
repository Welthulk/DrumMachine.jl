# DrumMachine.jl

[![main](https://img.shields.io/badge/dynamic/toml?url=https%3A%2F%2Fraw.githubusercontent.com%2FWelthulk%2FDrumMachine.jl%2Fmain%2FProject.toml&query=%24.version&label=main&color=orange)](https://github.com/Welthulk/DrumMachine.jl)
[![Release](https://img.shields.io/github/v/release/Welthulk/DrumMachine.jl?label=release)](https://github.com/Welthulk/DrumMachine.jl/releases)
[![CI](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://welthulk.github.io/DrumMachine.jl/dev/)
[![Julia](https://img.shields.io/badge/Julia-1.13-9558B2?logo=julia&logoColor=white)](https://julialang.org)
[![License](https://img.shields.io/github/license/Welthulk/DrumMachine.jl)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Windows-lightgrey)](PLATFORMS.md)

[English](README.md) | Deutsch

Step-Sequencer in Julia zum Schlagzeug-Üben: Groove eintragen, vorhören, als WAV exportieren und mitspielen.

![Screenshot](docs/screenshot-de.png)

Die Oberfläche gibt es auf Deutsch und Englisch (Buttons *DE* / *EN* in der Kopfzeile; voreingestellt
ist die Systemsprache). Der **?**-Button öffnet eine kurze Hilfe, *Docs* die Dokumentation.

## Installation

Getestet unter Linux mit Julia 1.13, läuft auch unter Windows (MIDI dort ungetestet; macOS: siehe [PLATFORMS.md](PLATFORMS.md)). Gebraucht werden ein Grafiktreiber mit OpenGL (für GLMakie)
und eine Soundkarte. PortAudio bringt Julia selbst mit.

1. **Julia installieren**, am einfachsten mit [juliaup](https://github.com/JuliaLang/juliaup):

   ```bash
   curl -fsSL https://install.julialang.org | sh
   ```

2. **DrumMachine aus dem Julia-Paketregister installieren**:

   ```bash
   julia -t auto -e 'using Pkg; Pkg.add("DrumMachine"); using DrumMachine; DrumMachine.run()'
   ```

   Eigene Songs und WAV-Exporte liegen dann in `~/.local/share/DrumMachine/songs`.

   **Oder** Repo holen und Pakete installieren (dauert beim ersten Mal einige Minuten):

   ```bash
   git clone https://github.com/Welthulk/DrumMachine.jl.git
   cd DrumMachine.jl
   julia --project=. -e 'using Pkg; Pkg.instantiate()'
   ```

   Songs und Exporte landen dann im Ordner `songs/` des Repos (auch bei `Pkg.develop`).

3. **Empfohlenes Systemprogramm:** `zenity` (GNOME) oder `kdialog` (KDE) für die Datei-Dialoge
   (`sudo apt install zenity`). Zum Entpacken der Kits (bsdtar) und für den AAC-Export (ffmpeg)
   bringt das Paket `LibArchive_jll` und `FFMPEG_jll` mit, dafür muss nichts installiert werden.

## Plattformen

Entwickelt und getestet unter Linux. Unter Windows läuft es, MIDI ist dort ungetestet; macOS ist nicht getestet. Benötigte
Julia-Pakete und Programme sowie die bekannten Lücken für eine Portierung stehen in
[PLATFORMS.md](PLATFORMS.md) (englisch). Wer portieren möchte, ist herzlich eingeladen; weitere
Möglichkeiten zu helfen (testen, Songs, Hardware) stehen in [SUPPORT.md](SUPPORT.md).

## Start

```bash
./start_drum.sh
# oder: julia -t auto --project=. run.jl
```

Unter Windows: `start_drum.bat` (Doppelklick oder aus `cmd`), mit denselben Optionen wie `start_drum.sh`.

Wichtig: aus einem normalen Terminal starten. In Umgebungen ohne OpenGL (z. B. VS Code als
Flatpak) öffnet sich kein Fenster.

Schneller Start: Fehlt das Sysimage `build/drummachine.so` (GLMakie und die Audio-Pakete, fertig
übersetzt), fragt `./start_drum.sh`, ob es jetzt gebaut werden soll (je nach Rechner 5 bis über 30
Minuten; der Bau zeigt Schritt und Laufzeit, ab dem zweiten Bau einen Balken, gemessen an der Dauer
des letzten). Danach meldet das Skript bei jedem Start, ob es das Image gefunden hat, und fragt
nach Paket-Updates oder einem Julia-Update (z. B. per juliaup) von selbst nach einem Neubau. Ein
Update von DrumMachine (`git pull`) lässt das Image gültig. Direkt bauen:
`./start_drum.sh --build`; ohne Image starten: `./start_drum.sh --no-image`; nur den Setup-Player
(für die Bühne, immer mit `--prio`): `./start_drum.sh --player`; alle Optionen: `./start_drum.sh --help`.

Während das Programm lädt, erscheinen Punkte im Terminal. Beim Start ohne aktuelles Sysimage nach
einem Update wird DrumMachine einmal neu übersetzt, das dauert ein bis zwei Minuten.

*Info* → *Desktop-Symbol anlegen* legt ein Startsymbol auf den Desktop und ins Programmmenü (Linux
und Windows); *Info* → *Update* aktualisiert ein installiertes Paket; in einem git-Checkout führt es `git pull` aus.
*Info* → *Changelog* zeigt die Änderungen der letzten Versionen. Das Programm läuft nur einmal: ein
zweiter Start zeigt einen Hinweis. Beim Start über das Symbol meldet ein kleines Fenster, dass es lädt;
in einem git-Checkout nutzt das Symbol das Sysimage und fragt in einem Fenster, ob es neu gebaut
werden soll, wenn es veraltet ist.

58 Grooves (Rock, Pop, Country, Funk, Shuffle, Blues, Jazz, Latin, Reggae, Hip-Hop, R&B, Drum and
Bass, Jungle, Marsch, ungerade Takte, einer zum *Einmessen*) liegen unter *Preset laden*. Ausgearbeitete Beispiel-Songs
mit Form, Fills und Spur-Effekten liegen in `songs/` (*Eigenen Song laden*), eins davon für Taiko.

### Patterns bearbeiten

- **Bedingung** (neben *Verzierung*): Ein Linksklick lässt eine Note nur mit einer
  Wahrscheinlichkeit spielen (z. B. 50 %) oder nur im n. von m Durchläufen (`4:4` = jedes 4. Mal).
  Die Zelle zeigt `50` oder `4:4`. So klingen Loops weniger statisch, auch zusammen mit *Human*.
- **Bearbeiten …** (Pattern-Zeile): Rückgängig und Wiederholen (Strg+Z, Strg+Y), Pattern kopieren und
  in ein anderes Pattern oder einen anderen Song einfügen (Strg+C, Strg+V), auf zwei Takte
  verdoppeln, um einen Schritt verschieben, leeren. *Neu: …* legt eine Variation als neues Pattern
  an: Ghost Notes, zusätzliche Bassdrum, offene Hi-Hat am Ende, Crash auf 1, Hi-Hat halbiert.
- **Grooves aus dem Netz**: einen Link der musicca.com-Drum-Machine kopieren und Strg+V drücken, oder
  Drum-JSON-Dateien (OneMotion) mit *Import …* einlesen; daraus wird jeweils ein neuer Song.
- **Noten**: *Import …* liest auch die Schlagzeugstimme aus MusicXML-Dateien (`.musicxml`, `.mxl`) aus MuseScore
  und anderen Notenprogrammen, Wiederholungen und Voltenklammern werden ausgeschrieben. *MusicXML* im
  Notenfenster schreibt einen Song als Noten, *Drucken* druckt die Noten über ein PDF
  ([docs/notation.md](docs/notation.md), englisch).

### Gegen Knackser und Aussetzer

- **GC-Pause** (Transportzeile): hält die Speicherbereinigung von Julia (Garbage Collection, GC)
  beim Abspielen für 2–20 min an. Sie läuft bei Stop, nach Ablauf der Zeit oder unter 1 GB freiem
  Speicher wieder.
- **Audio-Puffer:** Play/Stop reagieren mit dem Puffer, voreingestellt 80 ms (Windows: 150 ms). Knackt es, unter
  *Audio …* → *Puffer* einen größeren wählen, z. B. 150 ms (20 bis 500 ms, gespeichert als
  `audio_latency` in Sekunden in `~/.config/DrumMachine/settings.toml`). Er gilt sofort.
- **Treiber (Windows):** Der Ton läuft über WASAPI, MME ist der Rückfall. *Audio …* → *Treiber*
  setzt einen der beiden an die erste Stelle (gespeichert als `audio_api`) und schaltet sofort um.
- **Hohe Priorität:** *Audio …* → *Hohe Priorität* einschalten (gespeichert als `prio = true`, gilt
  sofort und bei jedem Start) oder mit `./start_drum.sh --prio` starten (in `--player` enthalten).
  Unter Linux läuft das Programm dann mit `nice -15` und der Audio-Thread mit Echtzeit-Priorität 70,
  unter Windows bekommt das Programm die Prioritätsklasse „hoch“ (der Audio-Thread läuft dort immer „zeitkritisch“). Einen Wert muss man
  nirgends eintragen, das Programm nimmt, was das System erlaubt. Unter Linux braucht ein normaler Benutzer dafür
  einmalig die Rechte; PipeWire stellt sie für die Gruppe `pipewire` bereit:
  `sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER` (der erste Befehl legt die Gruppe
  nur an, falls sie fehlt), danach ab- und wieder anmelden (`ulimit -r` zeigt dann 95
  statt 0). Ohne die Rechte läuft das Programm normal und sagt Bescheid. Ein Setuid- oder
  Sticky-Bit am Skript hilft nicht: Linux ignoriert Setuid bei Skripten, Root-Rechte sind nicht nötig.

### Aufnahme vom E-Drum

Das Modul per USB anschließen, im Menü *MIDI* (Transportleiste) wählen und *● Aufnahme* drücken:
ein Fenster geht auf, ein Klick läuft, und ab deinem ersten Schlag wird Takt für Takt in einen
neuen Song aufgenommen. *Einmessen* stellt die Grenzen
für laut und leise pro Pad nach einem mitgespielten Groove ein. Die Notentabelle ist für das
Roland TD-27 gemacht; unter Linux muss es im USB-Treibermodus GENERIC laufen. Einzelheiten,
Notentabelle und Einstellungen: [docs/midi.md](docs/midi.md) (englisch). Der Button *MIDI* in der
Export-Zeile schreibt den Song als MIDI-Datei, z. B. für eine DAW oder MuseScore. Mit einem
Gerät im Menü *Ausgang* schickt *Play* Pattern oder Song ans Modul, dazu MIDI-Clock für dessen
Klick (TD-27: Sync Mode EXTERNAL, Clock Source USB MIDI). *Pegel* regelt die Anschlagstärke, *Kit* die Kit-Nummer des
Moduls. Mit *· nur Clock* kommt das Pattern aus dem Rechner und das Modul bekommt nur das Tempo.
Der Setup-Player spielt MIDI-Dateien über einen MIDI-Ausgang ab, z. B. zurück ans Modul
([docs/player.md](docs/player.md), englisch).

## Funktionen

Alle Funktionen stehen in [FEATURES.md](FEATURES.md), die Änderungen je Version in
[CHANGELOG.md](CHANGELOG.md) (beide englisch). Die Bedienung erklärt der **?**-Button im Programm,
*Docs* zeigt die Dokumentation ([docs/](docs), englisch): Song-Format, Noten, WAV-Editor, Metronom,
Setup-Player, MIDI-Aufnahme und -Export. Dieselben Seiten gibt es online:
[welthulk.github.io/DrumMachine.jl](https://welthulk.github.io/DrumMachine.jl/dev/).
*Info* zeigt Version, Autor, Datum der letzten Änderung und die Lizenzen der Kits.

*Noten* zeigt den Song als Schlagzeugnoten, die Marke läuft beim Spielen mit. Das Fenster hat einen eigenen Play-Knopf,
ein Übungstempo von 50 bis 150 % und ein Menü für die Betonung von Hi-Hat und Ride. *Video* schreibt die Noten mit
laufender Marke und Ton als .mp4 ([docs/notation.md](docs/notation.md), englisch).

![Noten](docs/notation-de.png)

Das Menü *Schlagzeug / Taiko* in diesem Fenster macht einen Song zum Taiko-Stück: Die Spuren sind O-Daiko, Chu-Daiko,
Ko-Daiko, Shime, Kane, Chappa und Suzu, und die Noten werden zur Partitur mit einer Zeile pro Trommel und den
gesprochenen Silben (don, do ko, ka) über den Noten. Ein Beispiel ist *Taiko Echo* in `songs/`. Ein Stück lässt sich
auch als Silben tippen (`Don doko Don ka`) und als Textdatei mit *Import …* oder mit Strg+V einlesen.

![Taiko-Partitur](docs/notation-taiko-de.png)

![Metronom](docs/metronome-de.png)

![WAV-Editor](docs/wav-editor-de.png)

![Setup-Player](docs/player-de.png)

![Setup-Editor](docs/setup-editor-de.png)

## Kits

Nur BlackPearl liegt im Repo. Die übrigen Kits stehen im Kit-Menü als „(laden, Größe)“ und
werden erst geladen und gebaut, wenn man sie dort wählt (im Hintergrund, Fortschritt in der
Statuszeile); ohne das wird nichts heruntergeladen. Schlägt ein Download fehl, bleibt das Kit für
einen neuen Versuch im Menü. *Kits …* neben dem Kit-Menü zeigt alle Kits mit Fortschrittsbalken und
einem Knopf, der sie lädt und baut oder neu baut. Liste der Kits mit Herkunft, Lizenzen und
Größen, der Gain pro Kit, der automatische Download (`auto_kits = true`) und Kits von Hand bauen:
[KITS.md](KITS.md) (englisch).

## Einstellungen

`~/.config/DrumMachine/settings.toml` speichert die in der Kopfzeile gewählte Sprache
(`language = "en"` oder `"de"`), `auto_kits` (siehe [KITS.md](KITS.md)), den Gain pro Kit
(`[kit_gain]`), `audio_latency` und `prio` (siehe oben), den Audio-Ausgang (`audio_device`, wählbar über *Audio …*), die GC-Pause in Minuten (`gc_pause`), eigene Ordner für Songs (`song_dir`) und für WAV- und MIDI-Exporte (`export_dir`, sonst der Song-Ordner; beide auch über *Song-Ordner …* und *Export-Ordner …* wählbar), `quit_confirm = true` (*STOPP* erst nach zweitem Klick), die MIDI-Aufnahme
(`midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms`, siehe
[docs/midi.md](docs/midi.md), englisch), beim Setup-Player das letzte Setup, den Modus, die
Master-Einstellungen und den MIDI-Ausgang (`[player]`), das Metronom (`[metronome]`) und die letzte
Sitzung (`[session]`).

## Log

Hauptfenster und Setup-Player schreiben `~/.local/state/DrumMachine/drummachine.log`: Warnungen
und Fehler, dazu Start, Audio, Kit, MIDI, Aufnahme, Einmessen und Export mit Zeitstempel. Ab 1 MB
wird daraus `drummachine.log.1` (ein älteres wird gelöscht). Das *Info*-Fenster zeigt den Pfad,
*Log kopieren* legt dort die letzten 400 Zeilen in die Zwischenablage, *Log öffnen* zeigt die Datei
im Editor. Bitte das Log an
Fehlermeldungen anhängen.

## Zitieren

Wer DrumMachine.jl für eine Aufnahme, ein Video, den Unterricht oder eine Arbeit nutzt, darf es gern erwähnen, zum
Beispiel so:

> Schlagzeug: DrumMachine.jl, https://github.com/Welthulk/DrumMachine.jl

Für schriftliche Arbeiten, am besten mit der benutzten Version (steht im Fenster *Info*):

```bibtex
@software{drummachine_jl,
  author = {Schmitz, Udo},
  title  = {DrumMachine.jl: step sequencer, drum notation and sample kits in Julia},
  year   = {2027},
  url    = {https://github.com/Welthulk/DrumMachine.jl}
}
```

Das ist eine Bitte, keine Bedingung der Lizenz. Die Sample-Kits haben eigene Lizenzen, die meisten verlangen die
Nennung ihres Autors: [KITS.md](KITS.md) (englisch).

## Lizenz

Code: [AGPL-3.0](LICENSE) (bis 1.7.0: MIT). Die Samples stehen unter den Lizenzen in [KITS.md](KITS.md).

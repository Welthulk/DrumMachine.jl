# Handbuch

[English](../guide.md) | Deutsch

Installation, Start und Bedienung von DrumMachine, soweit es dafür keine eigene Seite gibt. Die
übrigen Seiten sind englisch: [Noten](../notation.md), [Song-Format](../song-format.md),
[MIDI und E-Drum](../midi.md), [Einstellungen am TD-27](../td27.md), [Metronom](../metronome.md),
[WAV-Editor](../wav-editor.md), [Setup-Player](../player.md), [Kits](../../KITS.md),
[alle Funktionen](../../FEATURES.md).

Die Oberfläche gibt es auf Deutsch und Englisch (Buttons *DE* / *EN* in der Kopfzeile;
voreingestellt ist die Systemsprache). Die Bedienung erklärt der **?**-Button im Programm, *Docs*
zeigt die englischen Seiten. *Info* zeigt Version, Autor, Datum der letzten Änderung und die
Lizenzen der Kits.

## Installation

Getestet unter Linux mit Julia 1.13, läuft auch unter Windows (MIDI dort ungetestet; macOS: siehe
[PLATFORMS.md](../../PLATFORMS.md)). Gebraucht werden ein Grafiktreiber mit OpenGL (für GLMakie) und
eine Soundkarte. PortAudio bringt Julia selbst mit.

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

Benötigte Julia-Pakete und Programme sowie die bekannten Lücken für eine Portierung stehen in
[PLATFORMS.md](../../PLATFORMS.md) (englisch). Wer portieren möchte, ist herzlich eingeladen; weitere
Möglichkeiten zu helfen (testen, Songs, Hardware) stehen in [SUPPORT.md](../../SUPPORT.md) (englisch).

## Start

Aus dem Paketregister installiert:

```bash
julia -t auto -e 'using DrumMachine; DrumMachine.run()'
```

oder über das Startsymbol, siehe unten. In einem Checkout des Repos:

```bash
./start_drum.sh
# oder: julia -t auto --project=. run.jl
```

Unter Windows: `start_drum.bat` (Doppelklick oder aus `cmd`), mit denselben Optionen wie
`start_drum.sh`.

Wichtig: aus einem normalen Terminal starten. In Umgebungen ohne OpenGL (z. B. VS Code als Flatpak)
öffnet sich kein Fenster.

## Schneller Start mit Sysimage

Fehlt das Sysimage `build/drummachine.so` (GLMakie und die Audio-Pakete, fertig übersetzt), fragt
`./start_drum.sh`, ob es jetzt gebaut werden soll (je nach Rechner 5 bis über 30 Minuten; der Bau
zeigt Schritt und Laufzeit, ab dem zweiten Bau einen Balken, gemessen an der Dauer des letzten).
Danach meldet das Skript bei jedem Start, ob es das Image gefunden hat, und fragt nach Paket-Updates
oder einem Julia-Update (z. B. per juliaup) von selbst nach einem Neubau. Ein Update von DrumMachine
(`git pull`) lässt das Image gültig. Direkt bauen: `./start_drum.sh --build`; ohne Image starten:
`./start_drum.sh --no-image`; nur den Setup-Player (für die Bühne, immer mit `--prio`):
`./start_drum.sh --player`; alle Optionen: `./start_drum.sh --help`.

Während das Programm lädt, erscheinen Punkte im Terminal. Beim Start ohne aktuelles Sysimage nach
einem Update wird DrumMachine einmal neu übersetzt, das dauert ein bis zwei Minuten.

## Startsymbol und Update

*Info* → *Desktop-Symbol anlegen* legt ein Startsymbol auf den Desktop und ins Programmmenü (Linux
und Windows); *Info* → *Update* aktualisiert ein installiertes Paket; in einem git-Checkout führt es
`git pull` aus. *Info* → *Changelog* zeigt die Änderungen der letzten Versionen. Das Programm läuft
nur einmal: ein zweiter Start zeigt einen Hinweis. Beim Start über das Symbol meldet ein kleines
Fenster, dass es lädt; in einem git-Checkout nutzt das Symbol das Sysimage und fragt in einem
Fenster, ob es neu gebaut werden soll, wenn es veraltet ist.

## Grooves und Beispiel-Songs

55 Grooves (Rock, Pop, Country, Funk, Shuffle, Blues, Jazz, Latin, Reggae, Hip-Hop, R&B, Drum and
Bass, Jungle, Marsch, ungerade Takte, einer zum *Einmessen*) liegen unter *Preset laden*.
Ausgearbeitete Beispiel-Songs mit Form, Fills und Spur-Effekten liegen in `songs/`
(*Eigenen Song laden*), zwei davon für Taiko. Beide Menüs öffnen sich als breites Feld mit Gruppen.

## Patterns bearbeiten

- **Bedingung** (neben *Verzierung*): Ein Linksklick lässt eine Note nur mit einer
  Wahrscheinlichkeit spielen (z. B. 50 %) oder nur im n. von m Durchläufen (`4:4` = jedes 4. Mal).
  Die Zelle zeigt `50` oder `4:4`. So klingen Loops weniger statisch, auch zusammen mit *Human*.
- **Bearbeiten …** (Pattern-Zeile): Rückgängig und Wiederholen (Strg+Z, Strg+Y), Pattern kopieren
  und in ein anderes Pattern oder einen anderen Song einfügen (Strg+C, Strg+V), auf zwei Takte
  verdoppeln, um einen Schritt verschieben, leeren. *Neu: …* legt eine Variation als neues Pattern
  an: Ghost Notes, zusätzliche Bassdrum, offene Hi-Hat am Ende, Crash auf 1, Hi-Hat halbiert.
- **Grooves aus dem Netz**: einen Link der musicca.com-Drum-Machine kopieren und Strg+V drücken,
  oder Drum-JSON-Dateien (OneMotion) mit *Import …* einlesen; daraus wird jeweils ein neuer Song.
- **Noten**: *Import …* liest auch die Schlagzeugstimme aus MusicXML-Dateien (`.musicxml`, `.mxl`)
  aus MuseScore und anderen Notenprogrammen, Wiederholungen und Voltenklammern werden
  ausgeschrieben. *MusicXML* im Notenfenster schreibt einen Song als Noten, *Drucken* druckt die
  Noten über ein PDF ([notation.md](../notation.md), englisch).

## Noten und Taiko

*Noten* zeigt den Song als Schlagzeugnoten, die Marke läuft beim Spielen mit. Das Fenster hat einen
eigenen Play-Knopf, ein Übungstempo von 50 bis 150 % und ein Menü für die Betonung von Hi-Hat und
Ride. *Video* schreibt die Noten mit laufender Marke und Ton als .mp4
([notation.md](../notation.md), englisch).

Das Menü *Schlagzeug / Taiko* in diesem Fenster macht einen Song zum Taiko-Stück: Die Spuren sind
O-Daiko, Chu-Daiko, Ko-Daiko, Shime, Kane, Chappa und Suzu, und die Noten werden zur Partitur mit
einer Zeile pro Trommel und den gesprochenen Silben (don, do ko, ka) über den Noten. Beispiele sind
*Taiko Echo* und *Taiko Matsuri* in `songs/`. Ein Stück lässt sich auch als Silben tippen
(`Don doko Don ka`) und als Textdatei mit *Import …* oder mit Strg+V einlesen.

![Noten](../notation-de.png)

![Taiko-Partitur](../notation-taiko-de.png)

## Gegen Knackser und Aussetzer

- **GC-Pause** (Transportzeile): hält die Speicherbereinigung von Julia (Garbage Collection, GC)
  beim Abspielen für 2–20 min an. Sie läuft bei Stop, nach Ablauf der Zeit oder unter 1 GB freiem
  Speicher wieder.
- **Audio-Puffer:** Play/Stop reagieren mit dem Puffer, voreingestellt 80 ms (Windows: 150 ms).
  Knackt es, unter *Audio …* → *Puffer* einen größeren wählen, z. B. 150 ms (20 bis 500 ms,
  gespeichert als `audio_latency` in Sekunden in `~/.config/DrumMachine/settings.toml`). Er gilt
  sofort.
- **Treiber (Windows):** Der Ton läuft über WASAPI, MME ist der Rückfall. *Audio …* → *Treiber*
  setzt einen der beiden an die erste Stelle (gespeichert als `audio_api`) und schaltet sofort um.
- **Hohe Priorität:** *Audio …* → *Hohe Priorität* einschalten (gespeichert als `prio = true`, gilt
  sofort und bei jedem Start) oder mit `./start_drum.sh --prio` starten (in `--player` enthalten).
  Unter Linux läuft das Programm dann mit `nice -15` und der Audio-Thread mit Echtzeit-Priorität 70,
  unter Windows bekommt das Programm die Prioritätsklasse „hoch“ (der Audio-Thread läuft dort immer
  „zeitkritisch“). Einen Wert muss man nirgends eintragen, das Programm nimmt, was das System
  erlaubt. Unter Linux braucht ein normaler Benutzer dafür einmalig die Rechte, siehe unten. Ohne
  die Rechte läuft das Programm normal und sagt Bescheid. Ein Setuid- oder Sticky-Bit am Skript
  hilft nicht: Linux ignoriert Setuid bei Skripten, Root-Rechte sind nicht nötig.

Die Rechte für die hohe Priorität unter Linux stellt PipeWire bereit, für die Gruppe `pipewire` (der
erste Befehl legt die Gruppe nur an, falls sie fehlt):

```bash
sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER
```

Danach ab- und wieder anmelden; `ulimit -r` zeigt dann 95 statt 0.

## Aufnahme vom E-Drum

Das Modul per USB anschließen, im Menü *MIDI* (Transportleiste) wählen und *● Aufnahme* drücken: ein
Fenster geht auf, ein Klick läuft, und ab deinem ersten Schlag wird Takt für Takt in einen neuen
Song aufgenommen. *Einmessen* stellt die Grenzen für laut und leise pro Pad nach einem mitgespielten
Groove ein. Die Notentabelle ist für das Roland TD-27 gemacht; unter Linux muss es im
USB-Treibermodus GENERIC laufen. Einzelheiten, Notentabelle und Einstellungen: [midi.md](../midi.md)
(englisch). Der Button *MIDI* in der Export-Zeile schreibt den Song als MIDI-Datei, z. B. für eine
DAW oder MuseScore. Mit einem Gerät im Menü *Ausgang* schickt *Play* Pattern oder Song ans Modul,
dazu MIDI-Clock für dessen Klick (TD-27: Sync Mode EXTERNAL, Clock Source USB MIDI). *Pegel* regelt
die Anschlagstärke, *Kit* die Kit-Nummer des Moduls. Mit *· nur Clock* kommt das Pattern aus dem
Rechner und das Modul bekommt nur das Tempo. Der Setup-Player spielt MIDI-Dateien über einen
MIDI-Ausgang ab, z. B. zurück ans Modul ([player.md](../player.md), englisch).

## Kits

Nur BlackPearl liegt im Repo. Die übrigen Kits stehen im Kit-Menü als „(laden, Größe)“ und werden
erst geladen und gebaut, wenn man sie dort wählt (im Hintergrund, Fortschritt in der Statuszeile);
ohne das wird nichts heruntergeladen. Schlägt ein Download fehl, bleibt das Kit für einen neuen
Versuch im Menü. *Kits …* neben dem Kit-Menü zeigt alle Kits mit Fortschrittsbalken und einem Knopf,
der sie lädt und baut oder neu baut. Liste der Kits mit Herkunft, Lizenzen und Größen, der Gain pro
Kit, der automatische Download (`auto_kits = true`) und Kits von Hand bauen:
[KITS.md](../../KITS.md) (englisch).

## Metronom, WAV-Editor und Setup-Player

![Metronom](../metronome-de.png)

![WAV-Editor](../wav-editor-de.png)

![Setup-Player](../player-de.png)

![Setup-Editor](../setup-editor-de.png)

## Einstellungen

Die Datei ist `~/.config/DrumMachine/settings.toml`. Das meiste darin schreibt das Programm selbst.

| Schlüssel | Bedeutung |
|---|---|
| `language` | `"en"` oder `"de"`, in der Kopfzeile gewählt |
| `auto_kits` | `true` lädt die Kits beim Start, siehe [KITS.md](../../KITS.md) |
| `[kit_gain]` | der Gain pro Kit |
| `audio_latency`, `audio_api`, `prio` | Puffer, Treiber und hohe Priorität, siehe *Gegen Knackser und Aussetzer* |
| `audio_device` | der Audio-Ausgang, wählbar über *Audio …* |
| `gc_pause` | die GC-Pause in Minuten |
| `song_dir` | eigener Ordner für Songs, auch über *Song-Ordner …* wählbar |
| `export_dir` | eigener Ordner für WAV- und MIDI-Exporte, sonst der Song-Ordner; auch über *Export-Ordner …* wählbar |
| `quit_confirm` | `true`: *STOPP* erst nach zweitem Klick |
| `midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms` | MIDI-Aufnahme und -Ausgabe, siehe [midi.md](../midi.md) (englisch) |
| `[player]` | beim Setup-Player das letzte Setup, der Modus, die Master-Einstellungen und der MIDI-Ausgang |
| `[metronome]` | das Metronom |
| `[session]` | die letzte Sitzung |

## Log

Hauptfenster und Setup-Player schreiben `~/.local/state/DrumMachine/drummachine.log`: Warnungen und
Fehler, dazu Start, Audio, Kit, MIDI, Aufnahme, Einmessen und Export mit Zeitstempel. Ab 1 MB wird
daraus `drummachine.log.1` (ein älteres wird gelöscht). Das *Info*-Fenster zeigt den Pfad,
*Log kopieren* legt dort die letzten 400 Zeilen in die Zwischenablage, *Log öffnen* zeigt die Datei
im Editor. Bitte das Log an Fehlermeldungen anhängen.

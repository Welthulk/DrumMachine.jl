# Handbuch

[English](../guide.md) | Deutsch

Hier steht, wie du DrumMachine installierst, startest und bedienst. Zu diesen Themen gibt es eigene
Seiten: [Noten](notation.md), [Taiko](taiko.md), [Song-Format](song-format.md), [MIDI und
E-Drum](midi.md), [Einstellungen am TD-27](td27.md), [Metronom](metronome.md),
[WAV-Editor](wav-editor.md), [Setup-Player](player.md), [Kits](kits.md), [alle Funktionen](features.md).

Oben im Fenster kannst du mit *DE* und *EN* die Sprache umstellen. Eine kurze Hilfe bekommst du mit
**?**, und unter *Docs* kannst du diese Seiten auch im Programm lesen.

## Installation

DrumMachine wird unter Linux entwickelt und läuft auch unter Windows. Was auf welchem System geht, steht
unter [Plattformen](platforms.md). Du brauchst einen Grafiktreiber mit OpenGL und eine Soundkarte.

1. **Julia installieren**, am einfachsten mit [juliaup](https://github.com/JuliaLang/juliaup):

   ```bash
   curl -fsSL https://install.julialang.org | sh
   ```

2. **DrumMachine aus dem Julia-Paketregister installieren**:

   ```bash
   julia -t auto -e 'using Pkg; Pkg.add("DrumMachine"); using DrumMachine; DrumMachine.run()'
   ```

   Deine Songs und Exporte liegen dann in `~/.local/share/DrumMachine/songs`.

   **Oder** du holst dir den Quellcode von GitHub (das dauert beim ersten Mal einige Minuten):

   ```bash
   git clone https://github.com/Welthulk/DrumMachine.jl.git
   cd DrumMachine.jl
   julia --project=. -e 'using Pkg; Pkg.instantiate()'
   ```

   Dann liegen Songs und Exporte im Unterordner `songs/`.

3. **Unter Linux** brauchst du noch `zenity` (GNOME) oder `kdialog` (KDE), sonst öffnen sich keine
   Datei-Dialoge. Oft ist eins davon schon da, sonst hilft `sudo apt install zenity`.

Welche Pakete und Programme benutzt werden, steht unter [Plattformen](platforms.md).

## Start

Hast du DrumMachine aus dem Paketregister installiert, startest du es so:

```bash
julia -t auto -e 'using DrumMachine; DrumMachine.run()'
```

Bequemer geht es mit dem Startsymbol, siehe unten. Hast du den Quellcode geholt, wechsle in den Ordner
und starte:

```bash
./start_drum.sh
# oder: julia -t auto --project=. run.jl
```

Unter Windows machst du stattdessen einen Doppelklick auf `start_drum.bat`.

Starte das Programm aus einem normalen Terminal. Aus VS Code als Flatpak zum Beispiel öffnet sich kein
Fenster, weil dort OpenGL fehlt.

## Schneller Start mit Sysimage

Mit einem Sysimage startet das Programm deutlich schneller. Das ist eine Datei (`build/drummachine.so`),
in der die großen Pakete schon fertig übersetzt sind. Fehlt sie oder ist sie veraltet, fragt
`./start_drum.sh`, ob sie gebaut werden soll. Das dauert je nach Rechner 5 bis über 30 Minuten; den
Fortschritt siehst du dabei. Nach einem Update von DrumMachine musst du sie nicht neu bauen.

| Option | Wirkung |
|---|---|
| `./start_drum.sh --build` | baut das Image |
| `./start_drum.sh --no-image` | startet ohne Image |
| `./start_drum.sh --player` | nur der Setup-Player, mit hoher Priorität |
| `./start_drum.sh --help` | alle Optionen |

`julia tools/build_sysimage.jl --full` packt auch DrumMachine selbst hinein. Dann startet es noch etwas
schneller, du musst aber nach jedem Update neu bauen.

Ohne Sysimage dauert der erste Start nach einem Update ein bis zwei Minuten länger.

## Startsymbol und Update

Im Fenster *Info* findest du drei nützliche Buttons:

- *Desktop-Symbol anlegen* legt ein Startsymbol auf den Desktop und ins Programmmenü (Linux und Windows).
- *Update* holt die neueste Version.
- *Changelog* zeigt, was sich in den letzten Versionen geändert hat.

## Grooves und Beispiel-Songs

Unter *Preset laden …* findest du 55 Grooves, von Rock und Funk über Jazz und Latin bis zu Jungle und
ungeraden Takten. Unter *Eigenen Song laden …* stehen deine eigenen Songs und fertige Beispiel-Songs,
zwei davon für Taiko.

Einen eigenen Song löschst du, indem du ihn in dieser Liste mit der rechten Maustaste anklickst. Der
Eintrag wird rot, und ein zweiter Rechtsklick löscht den Song. Mit jedem anderen Klick brichst du ab.
Die Datei landet im Ordner `deleted` in deinem Song-Ordner, du kannst sie also zurückholen.
Beispiel-Songs lassen sich nicht löschen.

## Patterns bearbeiten

- **Tempo und Swing:** In den Feldern neben *Steps* gibst du dem gewählten Pattern ein eigenes Tempo oder
  einen eigenen Swing. So spielst du zum Beispiel einen Takt Shuffle mit 67 % in einem geraden Song. 50 %
  ist gerade, und bei `Song` gilt die Einstellung des ganzen Songs.
- **Rückgängig:** Mit Strg+Z nimmst du bis zu 100 Schritte zurück, mit Strg+Y stellst du sie wieder her.
- **Kopieren:** Mit Strg+C und Strg+V kopierst du ein Pattern in ein anderes, auch in einen anderen Song.
- **Mehr unter *Bearbeiten …*:** Dort kannst du ein Pattern auf zwei Takte verdoppeln, um einen Schritt
  verschieben oder leeren. Mit *Neu: …* legst du eine Variation davon an, zum Beispiel mit Ghost Notes,
  zusätzlicher Bassdrum oder einem Crash auf der 1.
- **Fills:** *+ Fill* macht aus dem aktuellen Groove ein passendes Fill. Es gibt 7 Arten.
- **Abwechslung:** Im Menü *Bedingung* wählst du zum Beispiel `50 %` oder `4:4` und klickst dann auf eine
  Note. Sie erklingt dann nur in der Hälfte der Fälle oder nur bei jedem 4. Durchlauf.
- **Grooves aus dem Netz:** Kopiere einen Link der Drum-Machine von musicca.com und drücke Strg+V. Mit
  *Import …* liest du Drum-JSON-Dateien (OneMotion) und Noten aus MuseScore und anderen Programmen ein
  ([Noten](notation.md)). Daraus wird jeweils ein neuer Song.

## Spuren

Jede Spur kannst du für sich einstellen:

- **Lautstärke** von −30 bis +12 dB, dazu stumm (*M*) und Solo (*S*)
- **Tonhöhe** bis zu 12 Halbtöne höher oder tiefer
- **Feel:** Die Spur spielt bis zu 40 ms früher oder später, zum Beispiel für eine Snare, die sich etwas
  Zeit lässt.
- **EQ** mit drei Bändern, dazu Chorus oder Flanger
- **Links und rechts** tauschen

Geschlossene, offene und getretene Hi-Hat schneiden sich gegenseitig ab, wie am echten Schlagzeug. Nur wenn
geschlossene Hi-Hat und Pedal genau gleichzeitig kommen, hörst du beide. Manche Kits haben nur zwei Toms. Das
mittlere Tom ist dann das hohe, 3 Halbtöne tiefer gestimmt.

## Songs und Ordner

Wo deine Songs und Exporte liegen, legst du mit *Song-Ordner …* und *Export-Ordner …* fest. Beides geht auch
in der Einstellungsdatei (`song_dir`, `export_dir`) oder mit den Umgebungsvariablen `DRUMMACHINE_SONG_DIR` und
`DRUMMACHINE_EXPORT_DIR`.

Ist der Schalter *Bearbeiten* an, überschreibt *Speichern* den geladenen Song ohne Rückfrage. Änderst du einen Beispiel-Song des installierten Pakets, wird er als neue Datei gespeichert,
das Original bleibt erhalten.
Umlaute und Sonderzeichen ersetzt das Programm bei Exporten, weil viele Drum-Module sie nicht lesen können.

## Noten und Taiko

Mit *Noten* siehst du deinen Song als Schlagzeugnoten. Du kannst dort langsamer üben, die Noten drucken
oder ein Video davon machen ([Noten](notation.md)). Für Taiko-Stücke gibt es eine eigene Partitur mit den
gesprochenen Silben. Du kannst ein Stück auch einfach als Silben eintippen (`Don doko Don ka`) und
importieren ([Taiko](taiko.md)).

## Gegen Knackser und Aussetzer

Knackt oder stockt der Ton, probiere diese Dinge der Reihe nach:

1. **Größerer Puffer:** Wähle unter *Audio …* → *Puffer* einen höheren Wert, zum Beispiel 150 ms. Play und
   Stop reagieren dann etwas später.
2. **GC-Pause:** Julia räumt zwischendurch den Speicher auf, und das kann man hören. Mit der *GC-Pause* oben
   im Fenster wartet es damit 2 bis 20 Minuten.
3. **Hohe Priorität:** Schalte sie unter *Audio …* ein. Unter Linux musst du dir dafür einmal die Rechte
   geben, siehe unten.
4. **Anderer Treiber** (nur Windows): Unter *Audio …* → *Treiber* kannst du zwischen WASAPI und MME wechseln.

Kommt der Ton ins Stocken, steht das auch in der Statuszeile und im Log.

**Kopfhörer angesteckt?** Drücke unter *Audio …* auf *Neu suchen* und wähle den Ausgang. Unter Windows
wechselt *Standard (System)* von selbst mit.

**Die Soundkarte geht unter Linux nicht auf?** Starte das Programm mit `DRUMMACHINE_ALSA_DEBUG=1`. Dann siehst
du im Terminal die Fehlermeldungen der Soundkarte.

**Rechte für die hohe Priorität unter Linux:** Gib einmal diesen Befehl ein und melde dich danach ab und wieder
an.

```bash
sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER
```

Hat es geklappt, zeigt `ulimit -r` den Wert 95 statt 0.

## Aufnahme vom E-Drum

Schließe das Modul per USB an, wähle es im Menü *MIDI* und drücke *● Aufnahme*. Ein Klick läuft los, und
ab deinem ersten Schlag nimmt das Programm Takt für Takt einen neuen Song auf. Du kannst auch umgekehrt
deine Patterns vom Modul spielen lassen oder einen Song als MIDI-Datei speichern. Wie das geht, steht
unter [MIDI](midi.md) und [TD-27 einstellen](td27.md).

## Einstellungen

Die Datei ist `~/.config/DrumMachine/settings.toml`. Das meiste trägt das Programm selbst ein.

| Schlüssel | Bedeutung |
|---|---|
| `language` | `"en"` oder `"de"`, in der Kopfzeile gewählt |
| `auto_kits` | mit `true` werden die Kits beim Start heruntergeladen, siehe [Kits](kits.md) |
| `[kit_gain]` | der Gain pro Kit |
| `audio_latency`, `audio_api`, `prio` | Puffer (in Sekunden), Treiber und hohe Priorität, siehe *Gegen Knackser und Aussetzer* |
| `audio_device` | der Audio-Ausgang, wählbar über *Audio …* |
| `gc_pause` | die GC-Pause in Minuten |
| `song_dir` | eigener Ordner für Songs, auch über *Song-Ordner …* wählbar |
| `export_dir` | eigener Ordner für Exporte, auch über *Export-Ordner …* wählbar. Ohne Angabe landen sie im Song-Ordner |
| `quit_confirm` | mit `true` beendet *STOPP* das Programm erst beim zweiten Klick |
| `midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms` | MIDI-Aufnahme und -Ausgabe, siehe [MIDI](midi.md) |
| `[player]` | alles, was sich der Setup-Player merkt |
| `[metronome]` | alles, was sich das Metronom merkt |
| `[session]` | die letzte Sitzung |

## Log

Das Programm schreibt ein Log nach `~/.local/state/DrumMachine/drummachine.log`. Wenn du einen Fehler
meldest, hänge es bitte an: Im Fenster *Info* kopierst du mit *Log kopieren* die letzten 400 Zeilen in
die Zwischenablage, mit *Log öffnen* siehst du die Datei im Editor.

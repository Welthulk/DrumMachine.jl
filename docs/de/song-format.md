# Song-Format

[English](../song-format.md) | Deutsch

Jeder Song ist eine einfache Textdatei im Format [TOML](https://toml.io). Du findest sie in deinem
Song-Ordner und kannst sie mit jedem Texteditor öffnen und ändern. Dabei musst du nicht alles angeben:
Was fehlt, bekommt den voreingestellten Wert aus den Tabellen. Für einen Song reicht schon das:

```toml
[[pattern]]
    [pattern.rows]
    HiHat = "x.x.x.x.x.x.x.x."
    Snare = "....X.......X..."
    Kick  = "X.......X.X....."
```

> **Kommentare gehen beim Speichern verloren.** Speicherst du den Song im Programm, wird die Datei
> komplett neu geschrieben. Deine `#`-Kommentare sind dann weg.

## Song-Einstellungen

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `name` | Text | `"Neu"` | Name des Songs, auch für die Dateinamen beim Speichern und Exportieren |
| `bpm` | Zahl | `100.0` | Tempo in Schlägen pro Minute, 30–400 (wird beim Laden korrigiert) |
| `steps_per_beat` | ganze Zahl | `4` | Raster: `4` = 16tel, `3` = 8tel-Triolen, `6` = 16tel-Triolen, `2` = 8tel, `8` = 32tel. Alles andere ergibt `4` |
| `swing` | Zahl | `0.5` (`2/3` bei Triolenraster in Dateien ohne `swing_version`) | Wie stark es swingt: `0.5` gerade, `0.667` wie Triolen, `0.75` punktiert. Üblich sind Werte von 0.5 bis 0.8 |
| `swing_on` | ganze Zahl | `0` | Was in einem geraden Raster swingt: `0` automatisch, `8` 8tel, `16` 16tel |
| `human` | Zahl | `0.0` | Wie ungenau gespielt wird, 0–2. Bei `0` sitzt jeder Schlag genau im Raster, bei `1` weicht er bis zu 10 ms und 3 dB ab, bei `2` doppelt so viel |
| `swing_version` | ganze Zahl | `1` | Setzt das Programm selbst. Alte Dateien ohne diesen Schlüssel werden dadurch richtig gelesen |
| `chain` | Liste ganzer Zahlen | `[1]` | In welcher Reihenfolge die Patterns gespielt werden. Das erste Pattern hat die Nummer 1 |
| `kit` | Text | `"CrocellKit"` | Name des Kits: ein Ordner in `kits/` (z. B. `BlackPearl`) oder `808 (Synth)` / `909 (Synth)` / `Taiko (Synth)`. Ist das Kit nicht installiert, nimmt das Programm das aktuelle, bei Taiko-Songs `Taiko (Synth)` |
| `style` | Text | `"drums"` | Mit `"taiko"` wird der Song ein Taiko-Stück. Die Spuren heißen dann anders, siehe *Spurnamen* |
| `fx` | Text | `"Clean"` | Master-Effekt: `Clean`, `Room`, `Hall`, `Echo` (ein 8tel im Song-Tempo), `Drive`, `Lo-Fi` |
| `fxmix` | Zahl | `0.25` | Wie stark der Master-Effekt ist, 0–1 |
| `master` | Zahl | `0.8` | Gesamtlautstärke, 0–1.5 |

### Export-Einstellungen

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `repeats` | ganze Zahl | `8` | Wie oft der Song hintereinander exportiert wird, 1–999 |
| `countin` | ganze Zahl | `1` | Einzähler-Takte vor dem Song (nicht bei `loop`), 0–4 |
| `click` | ja/nein | `false` | Mit Metronom-Klick exportieren |
| `mono` | ja/nein | `false` | Mono (Wiedergabe und Export) |
| `swap_lr` | ja/nein | `false` | linken und rechten Kanal tauschen (Wiedergabe und Export) |
| `loop` | ja/nein | `false` | Als Schleife exportieren, die sich ohne Lücke wiederholen lässt. Einen Einzähler gibt es dann nicht |

In der Datei schreibst du für ja `true` und für nein `false`.

## Patterns

Jedes Pattern beginnt mit `[[pattern]]`. Das erste hat die Nummer 1, das nächste die 2 und so weiter;
diese Nummern benutzt du in `chain`. Möglich sind bis zu 96 Patterns.

```toml
[[pattern]]
steps = 16
    [pattern.rows]
    HiHat  = "x.x.x.x.x.x.x..."
    HHOpen = "..............X."
    Snare  = ".o..X..o.o..X..o"
    Kick   = "X..x..x..x....x."
```

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `steps` | ganze Zahl | `16` | Länge in Schritten, 1–32. Die Patterns eines Songs dürfen verschieden lang sein |
| `rows` | Tabelle | leer | die Noten: eine Zeile pro Spur, ein Zeichen pro Schritt |
| `orn` | Tabelle | leer | die Verzierungen, aufgebaut wie `rows` (siehe unten) |
| `cond` | Tabelle | leer | die Bedingungen, eine Zeile pro Spur (siehe unten) |
| `calls` | Liste | leer | Rufe in einem Taiko-Song, z. B. `["1 Su", "9 Chu: Klack"]` (siehe *Spurnamen*) |
| `bpm` | Zahl | – | eigenes Tempo für dieses Pattern (30–400). Ohne Angabe gilt das Tempo des Songs |
| `swing` | Zahl | – | eigener Swing für dieses Pattern (0.5–0.8, `0.5` ist gerade). Ohne Angabe gilt der Swing des Songs. `swing_on` gilt immer für den ganzen Song |

Zeichen in einer Zeile:

| Zeichen | Stufe |
|---|---|
| `.` (auch `-`, `_`, Leerzeichen) | aus |
| `o` | Ghost Note |
| `x` (auch `*`) | normal |
| `X` (auch `#`) | Akzent |

Eine Zeile, die länger ist als `steps`, wird abgeschnitten, eine kürzere mit Pausen gefüllt.

### Verzierungen

Unter `orn` stehen die Verzierungen. Die Zeilen sind aufgebaut wie bei `rows`. Ein Zeichen wirkt nur, wo
auch eine Note steht.

| Zeichen | Verzierung |
|---|---|
| `.` (auch `-`, `_`, Leerzeichen) | keine |
| `2` | Doppelschlag: ein zweiter Schlag auf dem halben Schritt (zwei 32tel im 16tel-Raster) |
| `z` | Buzz-Roll: leise Abpraller über den ganzen Schritt |
| `f` | Flam: ein leiser Vorschlag kurz vor der Note |
| `r` | Drag (Ruff): zwei leise Vorschläge kurz vor der Note |
| `l` | linke Hand, nur bei Taiko: *kon* statt *don* |

Ein 5-Stroke-Roll im 16tel-Raster ist ein Doppelschlag auf „3+“ und „a“ und danach ein Akzent auf „4“:

```toml
[[pattern]]
steps = 16
    [pattern.rows]
    Snare = "....X.....xxX..."
    [pattern.orn]
    Snare = "..........22...."
```

### Bedingungen

Mit `cond` legst du fest, dass eine Note nicht jedes Mal erklingt. Du schreibst dafür die Nummer des
Schritts, ein `=` und die Bedingung, mehrere trennst du durch Leerzeichen. Alle anderen Noten erklingen
immer.

| Bedingung | Die Note spielt |
|---|---|
| `50%` (1–99 %) | zufällig, mit dieser Wahrscheinlichkeit |
| `n:m` (`m` 2–9) | nur in bestimmten Durchläufen: `4:4` bei jedem 4., `1:2` beim 1., 3., 5. und so weiter |

Gezählt wird ab *Play*, im Song-Modus über die ganze Kette hinweg: Bei `chain = [1, 1, 1, 2]` hat Pattern
1 die Durchläufe 1–3, nach der Wiederholung 4–6. Beim Abspielen würfelt das Programm jedes Mal neu, ein
Export klingt dagegen immer gleich.

```toml
[[pattern]]
steps = 16
    [pattern.rows]
    Snare = "....X..o.o..X..o"
    Kick  = "X.......X.X...x."
    [pattern.cond]
    Snare = "8=50% 10=50% 16=75%"
    Kick  = "15=4:4"
```

### Zeiten der Verzierungen

Wie schnell ein Flam oder Drag gespielt wird, stellst du für den ganzen Song unter `[ornaments]` ein. Im
Programm findest du das rechts unter *Verzierungen*.

| Schlüssel | Voreinstellung | Bereich | Bedeutung |
|---|---|---|---|
| `flam_ms` | `30` | 10–80 | Flam: wie viele ms der Vorschlag vor der Note kommt |
| `drag_ms` | `45` | 15–80 | Drag: wie viele ms zwischen den Schlägen liegen |
| `buzz_ms` | `16` | 8–40 | Buzz-Roll: wie viele ms zwischen den Abprallern liegen |
| `grace` | `1.0` | 0.2–1.5 | wie laut die Vorschläge bei Flam und Drag sind |

```toml
[ornaments]
flam_ms = 25.0
grace = 0.8
```

### Spurnamen

| Schlüssel | Instrument |
|---|---|
| `Kick` | Bassdrum |
| `Snare` | Snare |
| `Rim` | Side Stick |
| `HiHat` | geschlossene Hi-Hat |
| `HHOpen` | offene Hi-Hat |
| `HHPedal` | Hi-Hat-Pedal |
| `Tom` | Tom 1 (hoch) |
| `Tom2` | Tom 2 (mittel) |
| `FloorTom` | Floor Tom |
| `Ride` | Ride |
| `RideBell` | Ride Bell |
| `Crash` | Crash |
| `RideCrash` | Ride, wie ein Crash angeschlagen |

In einem Song mit `style = "taiko"` heißen die Spuren anders. Die dritte Spalte zeigt, welcher
Schlagzeug-Spur sie entsprechen; diesen Namen benutzt auch die `kit.toml` eines Kits:

| Schlüssel | Instrument | Schlagzeug-Spur |
|---|---|---|
| `ODaiko` | O-Daiko (große Trommel), Fell | `Kick` |
| `ODaikoKa` | O-Daiko, Rand | `FloorTom` |
| `Chu` | Chu-Daiko (mittlere Trommel), Fell | `Snare` |
| `ChuKa` | Chu-Daiko, Rand | `Rim` |
| `Ko` | Ko-Daiko (kleine Trommel), Fell | `Tom` |
| `KoKa` | Ko-Daiko, Rand | `Tom2` |
| `Shime` | Shime, Fell | `HiHat` |
| `ShimeKa` | Shime, Rand | `HHOpen` |
| `Suzu` | Suzu (Schellen) | `HHPedal` |
| `KaneChi` | Kane, gedämpft | `Ride` |
| `Kane` | Kane, klingend | `RideBell` |
| `Chappa` | Chappa (Handbecken) | `Crash` |

```toml
style = "taiko"
[[pattern]]
steps = 16
    [pattern.rows]
    Shime  = "X.x.x.x.X.x.x.x."
    Chu    = "X...x.x.X...x.x."
    ODaiko = "X.......X......."
```

Mit `calls` legst du fest, was die Spieler in den Pausen rufen. Ein Ruf darf bis zu 12 Buchstaben haben.
Am einfachsten setzt du Rufe per Rechtsklick im Notenfenster, in der Datei sieht das so aus:

```toml
[[pattern]]
steps = 16
calls = ["1 Su", "9 Su"]
    [pattern.rows]
    Chu = "....X.......X..."
```

Soll der Ruf bei einer bestimmten Trommel stehen, schreibst du sie davor, zum Beispiel `"9 Chu: Klack"`.
An einer Stelle dürfen ein Wort und *Klack* zusammen stehen: `["9 Chu: Hey", "9 Chu: Klack"]`.

Die Rufe hörst du beim Abspielen, in MIDI- und MusicXML-Dateien fehlen sie. Du kannst sie durch eigene
Aufnahmen ersetzen: Lege im Ordner `~/.local/share/DrumMachine` einen Ordner `calls` an und speichere sie
dort als `su.wav`, `hey.wav` und so weiter.

Unbekannte Spurnamen werden ignoriert.

## Spuren: Mixer und Effekte

Unter `[track.<Name>]` stehen Lautstärke, Stimmung und Effekte einer Spur. Die Namen sind dieselben wie
oben:

```toml
[track.Snare]
vol = 1.0
pan = 0.0
pitch = 0.0
mute = false
solo = false
```

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `vol` | Zahl | `1.0` | Lautstärke, 0–4. `1.0` entspricht 0 dB am Regler, `2.0` etwa +6 dB |
| `pan` | Zahl | `0.0` | nach links (bis -1) oder rechts (bis 1) verschieben |
| `pitch` | Zahl | `0.0` | höher oder tiefer stimmen, in Halbtönen |
| `mute` | ja/nein | `false` | stumm (auch im Export) |
| `solo` | ja/nein | `false` | Solo (auch im Export) |
| `swap_lr` | ja/nein | `false` | links und rechts tauschen |
| `feel_ms` | Zahl | `0.0` | die Spur spielt so viele ms später, bei negativen Werten früher, -40 … 40 |

### EQ

Jede Spur hat einen EQ mit drei Bändern.

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `eq_low` | Zahl | `0.0` | Tiefen (Shelf bei 120 Hz) in dB (-12 … +12) |
| `eq_mid` | Zahl | `0.0` | Mitten (Glocke) in dB (-12 … +12) |
| `eq_mid_freq` | Zahl | `800.0` | Frequenz der Mitten in Hz (200–6000) |
| `eq_high` | Zahl | `0.0` | Höhen (Shelf bei 5 kHz) in dB (-12 … +12) |

### Chorus / Flanger

| Schlüssel | Typ | Voreinstellung | Bedeutung |
|---|---|---|---|
| `mod` | Text | `"Aus"` | `Aus`, `Chorus` oder `Flanger` |
| `mod_mix` | Zahl | Chorus `0.8`, Flanger `1.0` | wie stark der Effekt ist, 0–1 |
| `mod_rate` | Zahl | Chorus `0.8`, Flanger `0.3` | Geschwindigkeit in Hz |
| `mod_depth` | Zahl | Chorus `0.8`, Flanger `0.9` | Tiefe, 0–1 |
| `mod_feedback` | Zahl | Chorus `0.0`, Flanger `0.75` | Rückkopplung, 0–0.9 (höher = metallischer) |

Beispiel: Flanger auf dem Crash und eine Bassdrum mit abgesenkten Mitten.

```toml
[track.Crash]
vol = 0.85
pan = -0.2
mod = "Flanger"
mod_mix = 1.0
mod_rate = 0.15
mod_depth = 1.0
mod_feedback = 0.8

[track.Kick]
eq_low = 5.0
eq_mid = -6.0
eq_mid_freq = 400.0
eq_high = 5.0
```

## Vollständiges Beispiel

So sieht ein kurzer, vollständiger Song aus. Weitere Beispiele mit Kommentaren findest du in
[`songs/`](../../songs).

```toml
name = "Two Bar Groove"
bpm = 96.0
steps_per_beat = 4
swing = 0.5
chain = [1, 1, 1, 2]
kit = "BlackPearl"
fx = "Room"
fxmix = 0.3
master = 0.8
repeats = 4
countin = 1
loop = false

[[pattern]]
steps = 16
    [pattern.rows]
    HiHat = "x.x.x.x.x.x.x.x."
    Snare = "....X..o....X..."
    Kick  = "X.......X.X....."

[[pattern]]
steps = 16
    [pattern.rows]
    HiHat    = "x.x.x.x.x.x....."
    Snare    = "....X..o....Xxx."
    FloorTom = "...............X"
    Kick     = "X.......X.X....X"

[track.HiHat]
vol = 0.9
pan = 0.15
```

## Import

Im Hauptfenster kannst du mit *Import …* auch andere Formate einlesen, oder mit Strg+V aus der
Zwischenablage:

- Noten in MusicXML (`.musicxml`, `.mxl`), siehe [Noten](notation.md).
- Taiko-Stücke in Silben (`.txt`), siehe [Taiko](taiko.md). In Skripten: `song, notes =
  import_syllables("stueck.txt")`.
- Drum-JSON aus Browser-Drum-Machines (OneMotion). Jeder Takt wird ein Pattern, laute Schläge werden zu
  Akzenten und leise zu Ghost Notes. Was sich nicht übernehmen ließ, steht in der Statuszeile.

# Song format

English | [Deutsch](de/song-format.md)

A song is a plain [TOML](https://toml.io) file, by default in `songs/<name>.toml` (for a package
installed with Pkg in `~/.local/share/DrumMachine/songs/<name>.toml`), meant to be read and edited by
hand. All keys are optional, a missing key gets the default listed below. A minimal song is just:

```toml
[[pattern]]
    [pattern.rows]
    HiHat = "x.x.x.x.x.x.x.x."
    Snare = "....X.......X..."
    Kick  = "X.......X.X....."
```

> **Comments are lost when saving.** *Save* in the program rewrites the whole file without
> the `#` comments you added by hand.

## Song settings

| Key | Type | Default | Meaning |
|---|---|---|---|
| `name` | string | `"Neu"` | Song name, also used for the file names of save and export |
| `bpm` | number | `100.0` | Tempo in beats per minute, 30–400 (corrected on load) |
| `steps_per_beat` | integer | `4` | Grid: `4` = 16ths, `3` = 8th triplets, `6` = 16th triplets, `2` = 8ths, `8` = 32nds. Any other value gives `4` |
| `swing` | number | `0.5` (`2/3` for triplet grids in files without `swing_version`) | Position of the off-beat note within its group: `0.5` straight, `0.667` triplet, `0.75` dotted (used range 0.5–0.8). An incomplete pair at the end of an odd bar is played straight |
| `swing_on` | integer | `0` | What swings in a straight grid: `0` auto, `8` 8ths, `16` 16ths |
| `human` | number | `0.0` | Variation per hit, 0–2: at `1` up to ±10 ms in time and ±3 dB in level, at `2` twice that. Hits on the same step stay together; hi-hat and ride play the beats a little louder. `0` plays exactly on the grid |
| `swing_version` | integer | `1` | Written as `2` by current versions. Files without it that use a triplet grid and `swing = 0.5` are read as exact triplets |
| `chain` | array of integers | `[1]` | Pattern order for song mode and export, 1-based. Invalid numbers are dropped |
| `kit` | string | `"CrocellKit"` | Kit name: a folder in `kits/` (e.g. `BlackPearl`) or `808 (Synth)` / `909 (Synth)` / `Taiko (Synth)`. If the kit is not installed, the program keeps the current kit; a taiko song then plays with `Taiko (Synth)` |
| `style` | string | `"drums"` | `"taiko"` makes the song a taiko piece: other track names (see *Track names*) and a score with one line per drum. Written only for taiko songs |
| `fx` | string | `"Clean"` | Master effect: `Clean`, `Room`, `Hall`, `Echo` (one 8th note at the song tempo), `Drive`, `Lo-Fi` |
| `fxmix` | number | `0.25` | Amount of the master effect, 0–1 |
| `master` | number | `0.8` | Master volume, 0–1.5 (soft limiter after it) |

### Export settings

| Key | Type | Default | Meaning |
|---|---|---|---|
| `repeats` | integer | `8` | How often the chain is written into the WAV, 1–999 |
| `countin` | integer | `1` | Count-in bars before the song (ignored with `loop`), 0–4 |
| `click` | boolean | `false` | Mix a metronome click into the export |
| `mono` | boolean | `false` | Mono output (playback and export) |
| `swap_lr` | boolean | `false` | Swap left and right channel (playback and export) |
| `loop` | boolean | `false` | Seamless loop export: no count-in, exactly whole bars, decay folded onto the start |

## Patterns

Each `[[pattern]]` table is one pattern; their order gives the pattern numbers 1, 2, 3, … used in
`chain`. Up to 96 patterns can be edited in the program.

```toml
[[pattern]]
steps = 16
    [pattern.rows]
    HiHat  = "x.x.x.x.x.x.x..."
    HHOpen = "..............X."
    Snare  = ".o..X..o.o..X..o"
    Kick   = "X..x..x..x....x."
```

| Key | Type | Default | Meaning |
|---|---|---|---|
| `steps` | integer | `16` | Length of the pattern in steps, 1–32. Patterns of one song may differ (e.g. `8` steps for a 2/4 bar in a 4/4 song) |
| `rows` | table | empty | One string per track, one character per step |
| `orn` | table | empty | Ornaments: one string per track, one character per step (see below) |
| `cond` | table | empty | Conditions: when a note plays (probability or pass), one string per track (see below) |
| `calls` | list | empty | Words called out in a taiko song, each as step and word, e.g. `["1 Su", "9 Chu: Klack"]` (see *Track names*) |
| `bpm` | number | – | Own tempo of this pattern (30–400). Without it the pattern plays at the song tempo |
| `swing` | number | – | Own swing of this pattern (0.5–0.8, `0.5` straight). Without it the swing of the song counts; `swing_on` always comes from the song |

Characters in a row:

| Character | Level |
|---|---|
| `.` (also `-`, `_`, space) | off |
| `o` | ghost note |
| `x` (also `*`) | normal |
| `X` (also `#`) | accent |

A row longer than `steps` is cut off, a shorter one is filled with rests.

### Ornaments

The optional `orn` table adds an ornament to a note. Its strings line up with `rows`; a character
only counts where the row has a note.

| Character | Ornament |
|---|---|
| `.` (also `-`, `_`, space) | none |
| `2` | double stroke: a second stroke on the half step (two 32nds in the 16th grid) |
| `z` | buzz roll: soft bounces across the step |
| `f` | flam: one soft grace note just before the note |
| `r` | drag (ruff): two soft grace notes just before the note |
| `l` | left hand: in a taiko song *kon* instead of *don*, in the score and slightly in the sound; no effect in drum songs |

A 5-stroke roll in the 16th grid is a double stroke on “3+” and “a” followed by an accent on “4”:

```toml
[[pattern]]
steps = 16
    [pattern.rows]
    Snare = "....X.....xxX..."
    [pattern.orn]
    Snare = "..........22...."
```

### Conditions

The optional `cond` table says when a note plays. Each string lists `step=condition`, separated
by spaces; steps without a condition always play, and a condition only counts where the row has
a note.

| Condition | The note plays |
|---|---|
| `50%` (1–99 %) | with this probability, decided anew in each pass |
| `n:m` (`m` 2–9) | only in pass `n` of every `m` passes of the pattern, e.g. `4:4` every 4th time, `1:2` in the 1st, 3rd, 5th … |

Passes count how often the pattern has been played since *Play*, in song mode across the whole chain:
with `chain = [1, 1, 1, 2]` pattern 1 has passes 1–3, after the repeat 4–6. Every export makes the same
choices, live playback chooses anew at each start.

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

### Ornament timing

The timing of the ornaments is set per song in the optional top-level table `[ornaments]`
(in the program: *Ornaments* on the right).

| Key | Default | Range | Meaning |
|---|---|---|---|
| `flam_ms` | `30` | 10–80 | Flam: grace note this many ms before the note |
| `drag_ms` | `45` | 15–80 | Drag: distance between its strokes; grace notes 2× and 1× this distance before the note |
| `buzz_ms` | `16` | 8–40 | Buzz roll: distance of the bounces (4–16 strokes per step) |
| `grace` | `1.0` | 0.2–1.5 | Volume of the flam and drag grace notes (factor) |

```toml
[ornaments]
flam_ms = 25.0
grace = 0.8
```

### Track names

| Key | Instrument |
|---|---|
| `Kick` | bass drum |
| `Snare` | snare |
| `Rim` | side stick |
| `HiHat` | closed hi-hat |
| `HHOpen` | open hi-hat |
| `HHPedal` | hi-hat pedal |
| `Tom` | tom 1 (high tom) |
| `Tom2` | tom 2 (middle tom) |
| `FloorTom` | floor tom |
| `Ride` | ride |
| `RideBell` | ride bell |
| `Crash` | crash |
| `RideCrash` | ride, struck like a crash |

A song with `style = "taiko"` uses these names instead. Each stands for the drum track in the third
column, which is also the name in the `kit.toml` of a kit:

| Key | Instrument | Drum track |
|---|---|---|
| `ODaiko` | o-daiko (large drum), skin | `Kick` |
| `ODaikoKa` | o-daiko, rim | `FloorTom` |
| `Chu` | chu-daiko (middle drum), skin | `Snare` |
| `ChuKa` | chu-daiko, rim | `Rim` |
| `Ko` | ko-daiko (small drum), skin | `Tom` |
| `KoKa` | ko-daiko, rim | `Tom2` |
| `Shime` | shime, skin | `HiHat` |
| `ShimeKa` | shime, rim | `HHOpen` |
| `Suzu` | suzu (bells) | `HHPedal` |
| `KaneChi` | kane, damped | `Ride` |
| `Kane` | kane, ringing | `RideBell` |
| `Chappa` | chappa (hand cymbals) | `Crash` |

```toml
style = "taiko"
[[pattern]]
steps = 16
    [pattern.rows]
    Shime  = "X.x.x.x.X.x.x.x."
    Chu    = "X...x.x.X...x.x."
    ODaiko = "X.......X......."
```

`calls` sets the words the players call out in the rests, up to 12 letters at a step (also with a right
click in the notation window):

```toml
[[pattern]]
steps = 16
calls = ["1 Su", "9 Su"]
    [pattern.rows]
    Chu = "....X.......X..."
```

With a drum before the word, e.g. `"9 Chu: Klack"`, the call belongs to this drum and stands on its
line; without one it stands on the lowest drum that rests. One word and *Klack* can share a place:
`["9 Chu: Hey", "9 Chu: Klack"]`.

The calls are heard when the song plays, but are not in MIDI and MusicXML files. A recording of your own
replaces a word: put it as `su.wav`, `hey.wav` and so on into the folder `calls` next to the folder
`kits` of your installed kits (`~/.local/share/DrumMachine`).

Unknown track names are ignored.

## Tracks: mixer and effects

Each `[track.<name>]` table holds the mixer settings and effects of one track (names as above):

```toml
[track.Snare]
vol = 1.0
pan = 0.0
pitch = 0.0
mute = false
solo = false
```

| Key | Type | Default | Meaning |
|---|---|---|---|
| `vol` | number | `1.0` | Volume as linear factor, 0–4 (the slider shows it in dB: off, −30 … +12 dB; `1.0` = 0 dB, `2.0` ≈ +6 dB) |
| `pan` | number | `0.0` | Panorama offset from the kit's own panning, -1 (left) … 1 (right) |
| `pitch` | number | `0.0` | Tuning in semitones (slider in the track row: −12 to +12 in whole steps) |
| `mute` | boolean | `false` | Muted (also in the export) |
| `solo` | boolean | `false` | Solo (also in the export) |
| `swap_lr` | boolean | `false` | Mirror the track left/right (stereo samples: channels swapped) |
| `feel_ms` | number | `0.0` | Every hit of the track this many ms later (negative: earlier), -40 … 40 |

### EQ

Three bands per track. The EQ is active as soon as one gain is not 0.

| Key | Type | Default | Meaning |
|---|---|---|---|
| `eq_low` | number | `0.0` | Low shelf at 120 Hz, in dB (-12 … +12) |
| `eq_mid` | number | `0.0` | Mid bell, in dB (-12 … +12) |
| `eq_mid_freq` | number | `800.0` | Frequency of the mid bell in Hz (200–6000) |
| `eq_high` | number | `0.0` | High shelf at 5 kHz, in dB (-12 … +12) |

### Chorus / flanger

| Key | Type | Default | Meaning |
|---|---|---|---|
| `mod` | string | `"Aus"` | `Aus` (off), `Chorus` or `Flanger` |
| `mod_mix` | number | Chorus `0.8`, Flanger `1.0` | Effect amount, 0–1 (1 = equal dry and wet) |
| `mod_rate` | number | Chorus `0.8`, Flanger `0.3` | LFO speed in Hz |
| `mod_depth` | number | Chorus `0.8`, Flanger `0.9` | Modulation depth, 0–1 |
| `mod_feedback` | number | Chorus `0.0`, Flanger `0.75` | Feedback, 0–0.9 (higher = more metallic) |

Example: flanger on the crash and a scooped bass drum.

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

## Complete example

The files in [`songs/`](../songs) are complete, commented examples. A short one:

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

*Import …* in the main window also reads other formats, Ctrl+V takes them from the clipboard:

- MusicXML scores (`.musicxml`, `.mxl`), see [Notation](notation.md).
- Taiko pieces typed as syllables (`.txt`), see [Taiko](taiko.md). In scripts:
  `song, notes = import_syllables("piece.txt")`.
- Drum-JSON from browser drum machines (OneMotion). Every bar becomes a pattern, equal bars share one.
  The sounds find their tracks by name, velocity gives the level (from 85 % of the loudest hit an
  accent, below 45 % a ghost note). The status line lists what could not be taken over.

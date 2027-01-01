# Song file format

A song is a plain [TOML](https://toml.io) file, by default in `songs/<name>.toml` (for a package
installed with Pkg in `~/.local/share/DrumMachine/songs/<name>.toml`). Everything the
program knows about a song is stored there: tempo, grid, patterns, chain, kit, master effect, the
per-track mixer and effects (EQ, chorus, flanger) and the export settings. The files are meant to be
read and edited by hand.

All keys are optional. A missing key gets the default listed below. Invalid values of `bpm`,
`steps_per_beat`, `repeats` and `countin` are corrected on load (see the tables), so such a song
still plays and exports. A minimal song is just:

```toml
[[pattern]]
    [pattern.rows]
    HiHat = "x.x.x.x.x.x.x.x."
    Snare = "....X.......X..."
    Kick  = "X.......X.X....."
```

> **Comments are lost when saving.** You can add `#` comments when editing a file by hand (the
> example songs do), but *Speichern* (save) in the program rewrites the whole file without them.

## Song settings (top level)

| Key | Type | Default | Meaning |
|---|---|---|---|
| `name` | string | `"Neu"` | Song name, also used for the file names of save and export |
| `bpm` | number | `100.0` | Tempo in beats per minute, 30–400 (clamped on load; 0, negative or not a number gives `100`) |
| `steps_per_beat` | integer | `4` | Grid: `4` = 16ths, `3` = 8th triplets, `6` = 16th triplets, `2` = 8ths, `8` = 32nds. Any other value gives `4` |
| `swing` | number | `0.5` (`2/3` for triplet grids in files without `swing_version`) | Position of the off-beat note within its group: `0.5` straight, `0.667` triplet, `0.75` dotted (used range 0.5–0.8). The bar length does not change: an incomplete pair (or triplet group) at the end of an odd bar, e.g. the 7th 8th of a 7/8 bar, is played straight |
| `swing_on` | integer | `0` | What swings in a straight grid: `0` auto, `8` 8ths, `16` 16ths |
| `human` | number | `0.0` | Variation per hit, 0–2: at `1` up to ±10 ms in time (also early) and ±3 dB in level (ghost notes ±3.9 dB, accents ±1.8 dB). The timing drifts slowly and hits on the same step stay together; hi-hat and ride play the beats up to 3 dB louder than the notes between them. `2` doubles the spread (±20 ms), the beat accents stay as at `1`. `0` plays exactly on the grid |
| `swing_version` | integer | `1` | Written as `2` by current versions. Files without it that use a triplet grid and `swing = 0.5` are read as exact triplets (compatibility with v0.1) |
| `chain` | array of integers | `[1]` | Pattern order for song mode and export, 1-based. Invalid numbers are dropped |
| `kit` | string | `"CrocellKit"` | Kit name: a folder in `kits/` (e.g. `BlackPearl`) or `808 (Synth)` / `909 (Synth)` / `Taiko (Synth)`. If the kit is not installed, the program keeps the current kit; a taiko song then plays with `Taiko (Synth)` |
| `style` | string | `"drums"` | `"taiko"` makes the song a taiko piece: other track names (see *Track names*) and a score with one line per drum. Written only for taiko songs |
| `fx` | string | `"Clean"` | Master effect: `Clean`, `Room`, `Hall`, `Echo` (one 8th note at the song tempo), `Drive`, `Lo-Fi` |
| `fxmix` | number | `0.25` | Amount of the master effect, 0–1 |
| `master` | number | `0.8` | Master volume, 0–1.5 (soft limiter after it) |

### Export settings

| Key | Type | Default | Meaning |
|---|---|---|---|
| `repeats` | integer | `8` | How often the chain is written into the WAV, 1–999 (clamped on load) |
| `countin` | integer | `1` | Count-in bars before the song (ignored with `loop`), 0–4 (clamped on load) |
| `click` | boolean | `false` | Mix a metronome click into the export |
| `mono` | boolean | `false` | Mono output (playback and export) |
| `swap_lr` | boolean | `false` | Swap left and right channel (playback and export) |
| `loop` | boolean | `false` | Seamless loop export: no count-in, exactly whole bars, decay folded onto the start. Grace notes of a flam or drag on step 1 go to the end of the file |

## Patterns

Each `[[pattern]]` table is one pattern; their order gives the pattern numbers 1, 2, 3, … used in
`chain`. Up to 96 patterns can be edited in the program; the pattern buttons come in rows of 24, as
many rows as the song needs.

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
| `bpm` | number | – | Own tempo of this pattern (30–400). Without it the pattern plays at the song tempo `bpm`. Written only when set; the count-in uses the tempo of the first pattern of the chain |

Characters in a row:

| Character | Level |
|---|---|
| `.` (also `-`, `_`, space) | off |
| `o` | ghost note |
| `x` (also `*`) | normal |
| `X` (also `#`) | accent |

Rows of tracks without any note are left out when saving. A row longer than `steps` is cut off
(notes beyond `steps` are dropped on load), a shorter one is filled with rests.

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

Tracks without ornaments are left out of `orn` when saving; songs without ornaments have no `orn`
table at all.

### Conditions

The optional `cond` table says when a note plays. Each string lists `step=condition`, separated
by spaces; steps without a condition always play, and a condition only counts where the row has
a note.

| Condition | The note plays |
|---|---|
| `50%` (1–99 %) | with this probability, decided anew in each pass |
| `n:m` (`m` 2–9) | only in pass `n` of every `m` passes of the pattern, e.g. `4:4` every 4th time, `1:2` in the 1st, 3rd, 5th … |

Passes count how often the pattern has been played since *Play* (or since the start of the
export), the count-in does not count. In song mode a pattern counts on across the chain: with
`chain = [1, 1, 1, 2]` pattern 1 has passes 1–3, after the repeat 4–6. The WAV and the MIDI export
of a song make the same choices, and so does every new export; live playback chooses anew at each
start.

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

Tracks without conditions are left out of `cond` when saving.

### Ornament timing

The timing of the ornaments is set per song in the optional top-level table `[ornaments]`
(in the program: *Verzierungen* on the right). Only values that differ from the defaults are saved.

| Key | Default | Range | Meaning |
|---|---|---|---|
| `flam_ms` | `30` | 10–80 | Flam: grace note this many ms before the note |
| `drag_ms` | `45` | 15–80 | Drag: distance between its strokes; grace notes 2× and 1× this distance before the note |
| `buzz_ms` | `16` | 8–40 | Buzz roll: distance of the bounces (4–16 strokes per step) |
| `grace` | `1.0` | 0.2–1.5 | Volume of the flam and drag grace notes (factor) |

In fast grids the grace notes are moved closer together evenly so that they fit before the note.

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

They stand in quotation marks above the rests of the score and are heard when the song plays
(synthesised voices, *Su* is a short, sharp "tsu", *Hey* and *Tscha* are short shouts; *Klack* and *Kachi* are the sticks struck together). A recording of your own replaces a word: put it as
`su.wav`, `hey.wav` and so on into the folder `calls` next to the folder `kits` of your installed
kits. Calls play only in taiko songs; MIDI and MusicXML files do not contain them.

`arms` marks the arm that swings, `R` or `L` at a step. The marks stand as red discs above the
chu-daiko in the score and make no sound:

```toml
arms = ["1 R", "9 L"]
```

Unknown track names are ignored: in pattern rows with a warning, `[track.<name>]` tables silently.

## Tracks: mixer and effects

Each `[track.<name>]` table holds the mixer settings and effects of one track (names as above).
The program writes a table for every track. EQ and modulation keys appear only when the effect is
active, so a track without effects looks like this:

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
| `swap_lr` | boolean | `false` | Mirror the track left/right (stereo samples: channels swapped); written only when `true` |
| `feel_ms` | number | `0.0` | Every hit of the track this many ms later (negative: earlier), -40 … 40, also without `human`; written only when not 0 |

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
| `mod` | string | `"Aus"` | `Aus` (off), `Chorus` or `Flanger`. The value names follow the German GUI |
| `mod_mix` | number | Chorus `0.8`, Flanger `1.0` | Effect amount, 0–1 (1 = equal dry and wet) |
| `mod_rate` | number | Chorus `0.8`, Flanger `0.3` | LFO speed in Hz |
| `mod_depth` | number | Chorus `0.8`, Flanger `0.9` | Modulation depth, 0–1 |
| `mod_feedback` | number | Chorus `0.0`, Flanger `0.75` | Feedback, 0–0.9 (higher = more metallic) |

When `mod` is set, the defaults of that effect apply to every `mod_*` key that is missing.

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

## MusicXML import

*Import …* also reads scores in MusicXML (`.musicxml`, `.mxl`) from notation programs; see the
page *Notation*.

## Syllable import

*Import …* reads taiko pieces typed as syllables (`Don doko Don ka`) from a `.txt` file,
Ctrl+V from the clipboard; see *Typing a piece as syllables* on the page *Notation*. In scripts:
`song, notes = import_syllables("piece.txt")`, also with the text itself.

## Drum-JSON import

*Import …* (or pasting JSON text from the clipboard) converts compositions from browser drum
machines (OneMotion format) into a song and saves it as `<name>.toml` in the song folder. One
pattern per bar, identical bars share a pattern. The status line lists what could not be taken
over (unknown sounds, merged tracks, delays).

- Sound names go to the tracks by their name (kick, snare, hi-hat, tom, ride, crash, …). For the
  hi-hat, names with *open* go to `HHOpen`, names with *pedal* or *foot* to `HHPedal`, all others
  (e.g. *closed*) to `HiHat`. The slot variant 1 gives the open hi-hat, rim or ride bell, variant 2
  the hi-hat pedal.
- Velocity sets the level when the hits of a track differ: relative to the loudest hit of the
  track, from 85 % an accent, below 45 % a ghost note.
- `shuffle` is the swing ratio from 0.5 to 0.8 (values outside are clamped), or one of the
  integer codes `0` straight, `1` triplet (0.67), `2` 0.6, `3` dotted (0.75).
- A track with `repeat = n` repeats its first n slots, with their variants and flams.
- A missing or `null` `name` or `kit` gives the file name (`JSON-Import` from the clipboard) and
  CrocellKit.

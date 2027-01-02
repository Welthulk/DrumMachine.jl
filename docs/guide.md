# Guide

English | [Deutsch](de/guide.md)

Installing, starting and using DrumMachine. Pages of their own:
[notation](notation.md), [taiko](taiko.md), [song format](song-format.md),
[MIDI and e-drum kits](midi.md), [TD-27 settings](td27.md), [metronome](metronome.md), [WAV editor](wav-editor.md),
[setup player](player.md), [kits](../KITS.md), [all features](../FEATURES.md).

The interface is available in English and German (buttons *EN* / *DE* in the header). The **?** button
explains the controls, *Docs* shows these pages, *Info* the version and the kit licenses.

## Installation

Tested on Linux with Julia 1.13, runs on Windows too (MIDI untested there; macOS: see
[PLATFORMS.md](../PLATFORMS.md)). You need a graphics driver with OpenGL (for GLMakie) and a sound
card. PortAudio is installed by Julia itself.

1. **Install Julia**, easiest with [juliaup](https://github.com/JuliaLang/juliaup):

   ```bash
   curl -fsSL https://install.julialang.org | sh
   ```

2. **Install DrumMachine** from the Julia package registry:

   ```bash
   julia -t auto -e 'using Pkg; Pkg.add("DrumMachine"); using DrumMachine; DrumMachine.run()'
   ```

   Your songs and WAV exports are then stored in `~/.local/share/DrumMachine/songs`.

   **Or** get the repository and install the packages (takes a few minutes the first time):

   ```bash
   git clone https://github.com/Welthulk/DrumMachine.jl.git
   cd DrumMachine.jl
   julia --project=. -e 'using Pkg; Pkg.instantiate()'
   ```

   Songs and exports then go to the `songs/` folder of the checkout (also with `Pkg.develop`).

3. **Recommended system tool:** `zenity` (GNOME) or `kdialog` (KDE) for the file dialogs
   (`sudo apt install zenity`). Unpacking the kits (bsdtar) and the AAC export (ffmpeg) use the
   Julia packages `LibArchive_jll` and `FFMPEG_jll`, nothing to install.

Required packages and programs: [PLATFORMS.md](../PLATFORMS.md). Ways to help:
[SUPPORT.md](../SUPPORT.md).

## Start

Installed from the package registry:

```bash
julia -t auto -e 'using DrumMachine; DrumMachine.run()'
```

or with the start icon, see below. In a checkout of the repository:

```bash
./start_drum.sh
# or: julia -t auto --project=. run.jl
```

On Windows: `start_drum.bat` (double-click or from `cmd`), same options as `start_drum.sh`.

Start it from a regular terminal. Environments without OpenGL (e.g. VS Code as Flatpak) cannot open
the window.

## Fast start with a sysimage

A sysimage (`build/drummachine.so`) holds GLMakie and the audio packages compiled and makes the start
faster. `./start_drum.sh` offers to build it when it is missing or outdated. The build takes 5 to more
than 30 minutes, depending on the computer, and shows its progress. An update of DrumMachine leaves the
image valid.

| Option | Effect |
|---|---|
| `./start_drum.sh --build` | builds the image |
| `./start_drum.sh --no-image` | starts without it |
| `./start_drum.sh --player` | only the setup player, with high priority |
| `./start_drum.sh --help` | all options |

`julia tools/build_sysimage.jl --full` puts DrumMachine itself into the image too: a slightly faster
start, but a rebuild after every update.

Without an image DrumMachine is compiled again once after an update, which takes one to two minutes.

## Start icon and update

*Info* → *Create desktop icon* puts a start icon on the desktop and in the program menu (Linux and
Windows). *Info* → *Update* updates an installed package; in a git checkout it runs `git pull`.
*Info* → *Changelog* shows what changed. The program runs only once: a second start shows a notice.

## Grooves and example songs

*Load preset …* has 55 grooves, from rock and funk to jazz, latin, jungle and odd meters. *Load your
song …* lists your own songs and the example songs with form, fills and track effects, two of them for
taiko.

To delete one of your songs, right-click it in this list. The entry turns red, and a second right click
deletes the song; any other click cancels. The file is moved to the folder `deleted` inside your song
folder, so you can take it back. Example songs cannot be deleted.

## Editing patterns

- **Condition** (next to *Ornament*): a left click makes a note play only with a probability (e.g.
  50 %) or only in pass n of m (`4:4` = every 4th time). The cell shows `50` or `4:4`.
- **Tempo** and **Swing** (pattern row): a value of its own for the selected pattern, e.g. one bar of
  shuffle with *Swing* 67 in a straight song. 50 is straight, `Song` uses the setting of the song.
- **Edit …** (pattern row): undo and redo (Ctrl+Z, Ctrl+Y), copy a pattern and paste it into
  another pattern or song (Ctrl+C, Ctrl+V), double it to two bars, shift it by one step, clear it.
  *New: …* adds a variation as a new pattern: ghost notes, extra bass drum, open hi-hat at the end,
  crash on 1, half the hi-hat.
- **Grooves from the web**: copy a link of the musicca.com drum machine and press Ctrl+V, or import
  Drum-JSON files (OneMotion) with *Import …*; each becomes a new song.
- **Scores**: *Import …* also reads MusicXML files from MuseScore and other notation programs
  ([Notation](notation.md)).
- **Undo** goes back up to 100 steps and covers notes, ornaments, conditions, steps, pattern tempo
  and swing, chain, new and deleted patterns.
- **+ Fill** makes a fill from the current groove as a new pattern, in 7 styles.

## Tracks

Each track has volume (off, −30 to +12 dB), mute, solo, left/right swap, pitch (−12 to +12
semitones), *Feel* (every hit up to 40 ms earlier or later, e.g. a laid-back snare), a 3-band EQ and
chorus or flanger. Kits recorded with two toms get tom 2 from tom 1, 3 semitones lower. Closed, open
and pedal hi-hat cut each other off; closed hi-hat and pedal on the same step both ring.

## Songs and folders

*Song folder …* and *Export folder …* set your own folders for songs and for WAV and MIDI exports
(also `song_dir` and `export_dir` in the settings file, or the environment variables
`DRUMMACHINE_SONG_DIR` and `DRUMMACHINE_EXPORT_DIR`). In edit mode *Save* overwrites the loaded
song without asking. A read-only song, e.g. an example song of an installed package, is saved as a
new file. Exports get ASCII file names, so drum modules can read them.

## Notation and taiko

*Notation* shows the song as drum notation, with a cursor that follows the playback, a practice tempo,
print and video ([Notation](notation.md)). The menu *Drum kit / Taiko* there makes a song a taiko piece,
shown as a score with the spoken syllables. A piece can also be typed as syllables (`Don doko Don ka`)
and imported ([Taiko](taiko.md)).

## Against crackles and dropouts

- **GC pause** (transport row): holds Julia's garbage collection (GC) during playback for 2 to 20 min.
  It resumes on stop, when the time is up or below 1 GB of free memory.
- **Audio buffer**: if it crackles, choose a larger one under *Audio …* → *Buffer*, e.g. 150 ms (20 to
  500 ms; default 80 ms, Windows 150 ms). Play and stop react with this delay.
- **High priority**: *Audio …* → *High priority*, or start with `./start_drum.sh --prio`. On Linux this
  needs the rights once, see below. Without them the program runs with normal priority and says so.
- **Driver** (Windows): *Audio …* → *Driver* chooses WASAPI or MME.
- **Audio output**: *Audio …* lists the outputs, *Scan again* reads them again, e.g. after plugging in
  headphones. On Windows, *Default (system)* follows a changed default output by itself. If an output
  disappears, the sound goes on at another one within about a second.
- **Dropouts** are reported in the status line, and in the log.
- **ALSA messages** (Linux) are hidden; `DRUMMACHINE_ALSA_DEBUG=1` shows them, e.g. to find out why a
  sound card does not open.

The rights for the high priority on Linux come from PipeWire, for the group `pipewire`:

```bash
sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER
```

Then log out and in again; `ulimit -r` shows 95 instead of 0.

## Recording from an e-drum kit

Connect the drum module by USB, choose it in the *MIDI* menu and press *● Record*: a click plays, and
from your first hit on every bar is recorded into a new song. *Calibrate* sets the loud and soft limits
per pad. With a device in *Output*, *Play* lets the module play your patterns. The *MIDI* button writes
the song as a MIDI file. All details: [MIDI](midi.md) and [TD-27 settings](td27.md).

## Settings

The file is `~/.config/DrumMachine/settings.toml`. The program writes most of it itself.

| Key | Meaning |
|---|---|
| `language` | `"en"` or `"de"`, chosen in the header |
| `auto_kits` | `true` downloads the kits at the start, see [KITS.md](../KITS.md) |
| `[kit_gain]` | the gain per kit |
| `audio_latency`, `audio_api`, `prio` | buffer, driver and high priority, see *Against crackles and dropouts* |
| `audio_device` | the sound card output, chosen with *Audio …* |
| `gc_pause` | the GC pause in minutes |
| `song_dir` | own folder for songs, also chosen with *Song folder …* |
| `export_dir` | own folder for WAV and MIDI exports, otherwise the song folder; also chosen with *Export folder …* |
| `quit_confirm` | `true`: *QUIT* asks for a second click |
| `midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms` | MIDI recording and output, see [midi.md](midi.md) |
| `[player]` | the setup player's last setup, mode, master settings and MIDI output |
| `[metronome]` | the metronome |
| `[session]` | the last session |

## Log

The program writes `~/.local/state/DrumMachine/drummachine.log` (at most about 2 MB). In the *Info*
window *Copy log* copies the last 400 lines to the clipboard and *Open log* opens the file in the editor.
Please attach the log to bug reports.

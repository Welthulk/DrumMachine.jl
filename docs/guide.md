# Guide

English | [Deutsch](de/guide.md)

Everything about installing, starting and using DrumMachine that has no page of its own. The other
pages: [notation](notation.md), [song format](song-format.md), [MIDI and e-drum kits](midi.md),
[TD-27 settings](td27.md), [metronome](metronome.md), [WAV editor](wav-editor.md),
[setup player](player.md), [kits](../KITS.md), [all features](../FEATURES.md).

The interface is available in English and German (buttons *EN* / *DE* in the header; the default
follows the system language). The **?** button explains the controls, *Docs* shows these pages.
*Info* shows the version, author, date of the last change and the kit licenses.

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

Required Julia packages and programs and the known gaps for a port: [PLATFORMS.md](../PLATFORMS.md).
Ports are welcome, see [SUPPORT.md](../SUPPORT.md) for other ways to help (testing, songs, hardware).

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

If the sysimage `build/drummachine.so` (GLMakie and the audio packages, compiled) is missing,
`./start_drum.sh` asks whether to build it now (5 to more than 30 minutes, depending on the
computer; the build shows its step and the time, and from the second build on a bar measured by the
time the last one took). After that the script reports at every start whether it found the image,
and offers a rebuild after package updates or a Julia update (e.g. by juliaup). An update of
DrumMachine (`git pull`) leaves the image valid. Build directly: `./start_drum.sh --build`; start
without the image: `./start_drum.sh --no-image`; only the setup player (for the stage, always with
`--prio`): `./start_drum.sh --player`; all options: `./start_drum.sh --help`.

While the program loads, dots appear in the terminal. Started without a current sysimage after an
update, DrumMachine is compiled again once, which takes one to two minutes.

## Start icon and update

*Info* → *Desktop-Symbol anlegen* puts a start icon on the desktop and in the program menu (Linux
and Windows); *Info* → *Update* updates an installed package; in a git checkout it runs `git pull`.
*Info* → *Changelog* shows what changed in the last versions. The program runs only once: a second
start shows a notice. Started from the icon, a small window tells you that it is loading; in a git
checkout the icon uses the sysimage and asks in a window whether to build it when it is outdated.

## Grooves and example songs

55 grooves (rock, pop, country, funk, shuffle, blues, jazz, latin, reggae, hip-hop, R&B, drum and
bass, jungle, march, odd meters, one for *Einmessen*) are available under *Preset laden*. Worked-out
example songs with form, fills and track effects are in `songs/` (*Eigenen Song laden*), two of them
for taiko. Both menus open as a wide panel with everything in groups.

## Editing patterns

- **Condition** (next to *Verzierung*): a left click makes a note play only with a probability (e.g.
  50 %) or only in pass n of m (`4:4` = every 4th time). The cell shows `50` or `4:4`. Loops then
  sound less static, also together with *Human*.
- **Bearbeiten …** (pattern row): undo and redo (Ctrl+Z, Ctrl+Y), copy a pattern and paste it into
  another pattern or song (Ctrl+C, Ctrl+V), double it to two bars, shift it by one step, clear it.
  *Neu: …* adds a variation as a new pattern: ghost notes, extra bass drum, open hi-hat at the end,
  crash on 1, half the hi-hat.
- **Grooves from the web**: copy a link of the musicca.com drum machine and press Ctrl+V, or import
  Drum-JSON files (OneMotion) with *Import …*; each becomes a new song.
- **Scores**: *Import …* also reads the drum part of MusicXML files (`.musicxml`, `.mxl`) from
  MuseScore and other notation programs, with repeats and endings written out. *MusicXML* in the
  notation window writes a song as a score, *Drucken* prints the notation through a PDF
  ([notation.md](notation.md)).

## Notation and taiko

*Noten* shows the song as drum notation, with a cursor that follows the playback. The window has its
own Play button, a practice tempo from 50 to 150 % and a menu for the accents of hi-hat and ride.
*Video* writes the notation with the running cursor and the sound as an .mp4
([notation.md](notation.md)).

The menu *Schlagzeug / Taiko* in that window makes a song a taiko piece: the tracks are o-daiko,
chu-daiko, ko-daiko, shime, kane, chappa and suzu, and the notation becomes a score with one line
per drum and the spoken syllables (don, do ko, ka) above the notes. *Taiko Echo* and *Taiko Matsuri*
in `songs/` are examples. A piece can also be typed as syllables (`Don doko Don ka`) in a text file
and read with *Import …* or Ctrl+V.

## Against crackles and dropouts

- **GC pause** (transport row): holds Julia's garbage collection (GC) during playback for 2–20 min.
  It resumes on stop, when the time is up or below 1 GB of free memory.
- **Audio buffer**: play/stop react with the buffer, 80 ms by default (Windows: 150 ms). If it
  crackles, choose a larger one under *Audio …* → *Puffer*, e.g. 150 ms (20 to 500 ms, saved as
  `audio_latency` in seconds in `~/.config/DrumMachine/settings.toml`). It applies at once.
- **Driver (Windows)**: the sound goes through WASAPI, with MME as a fallback. *Audio …* → *Treiber*
  puts one of the two first (saved as `audio_api`) and switches at once.
- **High priority**: switch on *Audio …* → *Hohe Priorität* (saved as `prio = true`, applies at once
  and at every start), or start with `./start_drum.sh --prio` (`--player` includes it). On Linux the
  program then runs with `nice -15` and the audio thread with realtime priority 70, on Windows the
  program gets the priority class "high" (the audio thread is always "time critical" there). No
  value has to be entered, the program uses what the system allows. On Linux a normal user needs the
  rights once, see below. Without the rights the program runs with normal priority and says so. A
  setuid or sticky bit on the script does not help: Linux ignores setuid on scripts, and root rights
  are not needed.

The rights for the high priority on Linux come from PipeWire, for the group `pipewire` (the first
command only creates the group if it is missing):

```bash
sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER
```

Then log out and in again; `ulimit -r` shows 95 instead of 0.

## Recording from an e-drum kit

Connect the drum module by USB, choose it in the *MIDI* menu (transport panel) and press
*● Aufnahme*: a window opens, a click plays, and from your first hit on every bar is recorded into a
new song. *Einmessen* sets the loud and soft thresholds per pad from a groove you play along with.
The note table is made for the Roland TD-27; on Linux it has to be in USB driver mode GENERIC.
Details, note table and settings: [midi.md](midi.md). The *MIDI* button in the export row writes the
song as a MIDI file, e.g. for a DAW or MuseScore. Choose an output in *Ausgang* and *Play* sends
pattern or song to the module, with MIDI clock for its click (TD-27: Sync Mode EXTERNAL, Clock
Source USB MIDI). *Pegel* sets the velocity, *Kit* the kit number of the module. With *· nur Clock*
the pattern plays from the computer and the module only gets the tempo. The setup player plays MIDI
files through a MIDI output, e.g. back to the drum module ([player.md](player.md)).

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
| `song_dir` | own folder for songs, also chosen with *Song-Ordner …* |
| `export_dir` | own folder for WAV and MIDI exports, otherwise the song folder; also chosen with *Export-Ordner …* |
| `quit_confirm` | `true`: *STOPP* asks for a second click |
| `midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms` | MIDI recording and output, see [midi.md](midi.md) |
| `[player]` | the setup player's last setup, mode, master settings and MIDI output |
| `[metronome]` | the metronome |
| `[session]` | the last session |

## Log

The main window and the setup player write `~/.local/state/DrumMachine/drummachine.log`: warnings
and errors, and the start, audio, kit, MIDI, recording, calibration and export with time stamps. At
1 MB it becomes `drummachine.log.1` (an older one is deleted). The *Info* window shows the path;
*Log kopieren* there copies the last 400 lines to the clipboard, *Log öffnen* opens the file in the
editor. Please attach the log to bug reports.

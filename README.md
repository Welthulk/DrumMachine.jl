# DrumMachine.jl

[![main](https://img.shields.io/badge/dynamic/toml?url=https%3A%2F%2Fraw.githubusercontent.com%2FWelthulk%2FDrumMachine.jl%2Fmain%2FProject.toml&query=%24.version&label=main&color=orange)](https://github.com/Welthulk/DrumMachine.jl)
[![Release](https://img.shields.io/github/v/release/Welthulk/DrumMachine.jl?label=release)](https://github.com/Welthulk/DrumMachine.jl/releases)
[![CI](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://welthulk.github.io/DrumMachine.jl/dev/)
[![Julia](https://img.shields.io/badge/Julia-1.13-9558B2?logo=julia&logoColor=white)](https://julialang.org)
[![License](https://img.shields.io/github/license/Welthulk/DrumMachine.jl)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Windows-lightgrey)](PLATFORMS.md)

English | [Deutsch](README.de.md)

Step sequencer in Julia for drum practice: enter a groove, listen to it, export it as WAV and play along.

![Screenshot](docs/screenshot.png)

The interface is available in English and German (buttons *EN* / *DE* in the header; the default
follows the system language). The **?** button opens a short help, *Docs* the documentation.

## Installation

Tested on Linux with Julia 1.13, runs on Windows too (MIDI untested there; macOS: see [PLATFORMS.md](PLATFORMS.md)). You need a graphics driver with OpenGL (for GLMakie) and a
sound card. PortAudio is installed by Julia itself.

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
   (`sudo apt install zenity`). Unpacking the kits (bsdtar) and the AAC export (ffmpeg) use
   the Julia packages `LibArchive_jll` and `FFMPEG_jll`, nothing to install.

## Platforms

Developed and tested on Linux. It runs on Windows, MIDI is untested there; macOS is untested. Required Julia packages and
programs and the known gaps for a port are listed in [PLATFORMS.md](PLATFORMS.md). Ports are welcome,
see [SUPPORT.md](SUPPORT.md) for other ways to help (testing, songs, hardware).

## Start

```bash
./start_drum.sh
# or: julia -t auto --project=. run.jl
```

On Windows: `start_drum.bat` (double-click or from `cmd`), same options as `start_drum.sh`.

Start it from a regular terminal. Environments without OpenGL (e.g. VS Code as Flatpak)
cannot open the window.

Faster start: if the sysimage `build/drummachine.so` (GLMakie and the audio packages, compiled) is
missing, `./start_drum.sh` asks whether to build it now (5 to more than 30 minutes, depending on the
computer; the build shows its step and the time, and from the second build on a bar measured by the
time the last one took). After that the script reports at every start whether it found the image,
and offers a rebuild after package updates or a Julia update (e.g. by juliaup). An update of
DrumMachine (`git pull`) leaves the image valid. Build directly: `./start_drum.sh --build`; start without the image:
`./start_drum.sh --no-image`; only the setup player (for the stage, always with `--prio`):
`./start_drum.sh --player`; all options: `./start_drum.sh --help`.

While the program loads, dots appear in the terminal. Started without a current sysimage after an
update, DrumMachine is compiled again once, which takes one to two minutes.

*Info* → *Desktop-Symbol anlegen* puts a start icon on the desktop and in the program menu (Linux
and Windows); *Info* → *Update* updates an installed package; in a git checkout it runs `git pull`.
*Info* → *Changelog* shows what changed in the last versions. The program runs only once: a second
start shows a notice. Started from the icon, a small window tells you that it is loading; in a git
checkout the icon uses the sysimage and asks in a window whether to build it when it is outdated.

58 grooves (rock, pop, country, funk, shuffle, blues, jazz, latin, reggae, hip-hop, R&B, drum and
bass, jungle, march, odd meters, one for *Einmessen*) are available under *Preset laden*. Worked-out example songs with
form, fills and track effects are in `songs/` (*Eigenen Song laden*), one of them for taiko.

### Editing patterns

- **Condition** (next to *Verzierung*): a left click makes a note play only with a probability
  (e.g. 50 %) or only in pass n of m (`4:4` = every 4th time). The cell shows `50` or `4:4`.
  Loops then sound less static, also together with *Human*.
- **Bearbeiten …** (pattern row): undo and redo (Ctrl+Z, Ctrl+Y), copy a pattern and paste it into
  another pattern or song (Ctrl+C, Ctrl+V), double it to two bars, shift it by one step, clear it.
  *Neu: …* adds a variation as a new pattern: ghost notes, extra bass drum, open hi-hat at the end,
  crash on 1, half the hi-hat.
- **Grooves from the web**: copy a link of the musicca.com drum machine and press Ctrl+V, or import
  Drum-JSON files (OneMotion) with *Import …*; each becomes a new song.
- **Scores**: *Import …* also reads the drum part of MusicXML files (`.musicxml`, `.mxl`) from MuseScore and
  other notation programs, with repeats and endings written out. *MusicXML* in the notation window writes
  a song as a score, *Drucken* prints the notation through a PDF ([docs/notation.md](docs/notation.md)).

### Against crackles and dropouts

- **GC pause** (transport row): holds Julia's garbage collection (GC) during playback for
  2–20 min. It resumes on stop, when the time is up or below 1 GB of free memory.
- **Audio buffer**: play/stop react with the buffer, 80 ms by default (Windows: 150 ms). If it crackles, choose a
  larger one under *Audio …* → *Puffer*, e.g. 150 ms (20 to 500 ms, saved as `audio_latency`
  in seconds in `~/.config/DrumMachine/settings.toml`). It applies at once.
- **Driver (Windows)**: the sound goes through WASAPI, with MME as a fallback. *Audio …* →
  *Treiber* puts one of the two first (saved as `audio_api`) and switches at once.
- **High priority**: switch on *Audio …* → *Hohe Priorität* (saved as `prio = true`, applies at
  once and at every start), or start with `./start_drum.sh --prio` (`--player` includes it). On
  Linux the program then runs with `nice -15` and the audio thread with realtime priority 70, on
  Windows the program gets the priority class "high" (the audio thread is always "time critical" there). No value has to be
  entered, the program uses what the system allows. On Linux a normal user needs the rights once; PipeWire
  provides them for the group `pipewire`: `sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER`
  (the first command only creates the group if it is missing), then log out and in
  again (`ulimit -r` then shows 95 instead of 0). Without the rights the program runs with
  normal priority and says so. A setuid or sticky bit on the script does not help: Linux ignores
  setuid on scripts, and root rights are not needed.

### Recording from an e-drum kit

Connect the drum module by USB, choose it in the *MIDI* menu (transport panel) and press
*● Aufnahme*: a window opens, a click plays, and from your first hit on every bar is recorded
into a new song. *Einmessen* sets the
loud and soft thresholds per pad from a groove you play along with. The note table is made
for the Roland TD-27; on Linux it has to be in USB driver mode GENERIC. Details, note table and
settings: [docs/midi.md](docs/midi.md). The *MIDI* button in the export row writes the song as a MIDI
file, e.g. for a DAW or MuseScore. Choose an output in *Ausgang* and *Play* sends pattern or song
to the module, with MIDI clock for its click (TD-27: Sync Mode EXTERNAL, Clock Source USB MIDI). *Pegel* sets the
velocity, *Kit* the kit number of the module. With *· nur Clock* the pattern plays from the
computer and the module only gets the tempo. The setup player plays MIDI files through a MIDI
output, e.g. back to the drum module ([docs/player.md](docs/player.md)).

## Features

All features are listed in [FEATURES.md](FEATURES.md), the changes per version in
[CHANGELOG.md](CHANGELOG.md). The **?** button in the program explains the controls, *Docs* shows
the documentation ([docs/](docs)): song format, notation, WAV editor, metronome, setup player, MIDI recording and export. The same pages
are online: [welthulk.github.io/DrumMachine.jl](https://welthulk.github.io/DrumMachine.jl/dev/).
*Info* shows the version, author, date of the last change and the kit licenses.

*Noten* shows the song as drum notation, with a cursor that follows the playback. The window has its own Play button,
a practice tempo from 50 to 150 % and a menu for the accents of hi-hat and ride. *Video* writes the notation with the
running cursor and the sound as an .mp4 ([docs/notation.md](docs/notation.md)).

![Notation](docs/notation.png)

The menu *Schlagzeug / Taiko* in that window makes a song a taiko piece: the tracks are o-daiko, chu-daiko, ko-daiko,
shime, kane, chappa and suzu, and the notation becomes a score with one line per drum and the spoken syllables
(don, do ko, ka) above the notes. *Taiko Echo* in `songs/` is an example. A piece can also be typed as syllables
(`Don doko Don ka`) in a text file and read with *Import …* or Ctrl+V.

![Taiko score](docs/notation-taiko.png)

![Metronome](docs/metronome.png)

![WAV editor](docs/wav-editor.png)

![Setup player](docs/player.png)

![Setup editor](docs/setup-editor.png)

## Kits

Only BlackPearl is in the repository. The other kits are listed in the kit menu as
"(download, size)" and are downloaded and built when chosen (in the background, progress in the
status line); nothing is downloaded without that. If a download fails, the kit stays in the menu for another try.
*Kits …* next to the kit menu lists every kit with a progress bar and a button to download and
build it, or to build it again. List of
kits with sources, licenses and sizes, the gain per kit, the automatic download
(`auto_kits = true`) and building kits by hand: [KITS.md](KITS.md).

## Settings

`~/.config/DrumMachine/settings.toml` stores the language chosen in the header
(`language = "en"` or `"de"`), `auto_kits` (see [KITS.md](KITS.md)), the gain per kit
(`[kit_gain]`), `audio_latency` and `prio` (see above), the sound card output (`audio_device`, chosen with *Audio …*), the GC pause in minutes (`gc_pause`), own folders for songs (`song_dir`) and for WAV and MIDI exports (`export_dir`, otherwise the song folder; both can also be chosen with *Song-Ordner …* and *Export-Ordner …*), `quit_confirm = true` (*STOPP* asks for a second click), the MIDI recording
(`midi_device`, `midi_out_device`, `midi_out_mode`, `midi_out_level`, `midi_out_kit`, `[midi_map]`, `midi_ghost`, `midi_accent`, `[midi_levels]`, `midi_offset_ms`, see
[docs/midi.md](docs/midi.md)), the setup player's last setup, mode, master settings and MIDI output
(`[player]`), the metronome (`[metronome]`) and the last session (`[session]`).

## Log

The main window and the setup player write `~/.local/state/DrumMachine/drummachine.log`:
warnings and errors, and the start, audio, kit, MIDI, recording, calibration and export with
time stamps. At 1 MB it becomes `drummachine.log.1` (an older one is deleted). The *Info* window
shows the path; *Log kopieren* there copies the last 400 lines to the clipboard, *Log öffnen* opens
the file in the editor. Please attach
the log to bug reports.

## Citing

If you use DrumMachine.jl for a recording, a video, a lesson or a paper, a mention is welcome, for example:

> Drums made with DrumMachine.jl, https://github.com/Welthulk/DrumMachine.jl

For papers, with the version you used (shown in the *Info* window):

```bibtex
@software{drummachine_jl,
  author = {Schmitz, Udo},
  title  = {DrumMachine.jl: step sequencer, drum notation and sample kits in Julia},
  year   = {2026},
  url    = {https://github.com/Welthulk/DrumMachine.jl}
}
```

This is a request, not a condition of the license. The sample kits have licenses of their own, and most of them
ask for the name of their author: [KITS.md](KITS.md).

## License

Code: [AGPL-3.0](LICENSE) (up to 1.7.0: MIT). The samples are licensed as listed in [KITS.md](KITS.md).

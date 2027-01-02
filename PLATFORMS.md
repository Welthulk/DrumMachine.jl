# Platforms

English | [Deutsch](docs/de/platforms.md)

| System | State |
|---|---|
| Linux | developed and tested here (KDE Plasma on Wayland, Julia 1.13) |
| Windows | runs; MIDI (recording, output to a drum module) has not been tested yet |
| macOS | not tested |

Reports from Windows and macOS, issues and pull requests are welcome.

## Windows

- `start_drum.bat` starts the program with the sysimage, no bash needed.
- There are no file dialogs yet (only zenity and kdialog are supported). Songs are loaded from the lists.
- The sound goes through WASAPI, with MME as a fallback (*Audio …* → *Driver*).
- The MIDI output "Microsoft GS Wavetable Synth" always plays through the Windows default device, while
  DrumMachine plays through the output chosen under *Audio …*.
- High priority sets the priority class "high"; the audio thread is always time critical.

## macOS

- zenity is available via Homebrew. OpenGL is deprecated there but still available.
- The GC pause ends below 1 GB of free memory, which macOS often reports even when enough is available.
- The program runs with normal priority.

## Folders

Settings, kits, songs and the log are in `~/.config`, `~/.local/share` and `~/.local/state` on every
system, also on Windows and macOS.

## Julia packages

Installed automatically by `Pkg`:

| Package | Used for |
|---|---|
| GLMakie | window and graphics (needs OpenGL 3.3) |
| PortAudio | sound output |
| PortMidi_jll | MIDI input and output |
| WAV, FLAC_jll | reading samples, WAV export |
| LibArchive_jll | unpacking the downloaded kits |
| FFMPEG_jll | AAC export, video |
| JSON | Drum-JSON import |
| PrecompileTools | faster start |

## External programs

Optional, looked up in `PATH`:

| Program | Used for | Without it |
|---|---|---|
| `zenity` or `kdialog` | file dialogs | these dialogs do not open |
| `xdg-open` (macOS `open`, Windows `start`) | opening links | links do not open |
| `bash` | `start_drum.sh` | start with `julia -t auto --project=. run.jl` |

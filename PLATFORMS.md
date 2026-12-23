# Platforms

DrumMachine is developed and tested **on Linux** (KDE Plasma on Wayland, Julia 1.13). It also
**runs on Windows**; MIDI (recording, output to a drum module) has not been tested there yet.
**macOS has not been tested.** The main building blocks (Julia, GLMakie, PortAudio, PortMidi)
exist for all three systems, but some convenience functions rely on Linux tools (see the gaps
below). Reports from Windows and macOS, issues and pull requests are welcome.

**Julia packages** (installed automatically by `Pkg`):

| Package | Used for |
|---|---|
| GLMakie | window and graphics (needs OpenGL 3.3) |
| PortAudio | sound output (brings its own PortAudio library) |
| PortMidi_jll | MIDI input for recording from an e-drum kit (brings its own PortMidi library) |
| WAV, FLAC_jll | reading samples, WAV export |
| LibArchive_jll | unpacking the downloaded sample kits (bsdtar: zip and rar) |
| FFMPEG_jll | AAC export in the WAV editor |
| JSON | Drum-JSON import |
| PrecompileTools | faster start |
| Downloads, Markdown, Random, TOML | standard libraries |

**External programs** (optional, looked up in `PATH`):

| Program | Used for | Without it |
|---|---|---|
| `zenity` or `kdialog` | file dialogs: open file, JSON import, WAV editor | these dialogs do not open; songs can still be loaded from the lists |
| `xdg-open` | opening links (GitHub, Docs); macOS uses `open`, Windows `start` | links do not open |
| `bash` | `start_drum.sh` with the sysimage (Windows: `start_drum.bat`, no bash needed) | start with `julia -t auto --project=. run.jl` |

**Known gaps on Windows and macOS:**

- Windows: no file dialogs (only zenity/kdialog are supported); `start_drum.bat` starts
  with the sysimage (`--prio` and *Audio …* → *Hohe Priorität* set high process priority; the audio thread is always time critical). The sound goes through WASAPI, with MME as a fallback; *Audio …* → *Treiber* chooses which one comes first. *Info* → *Desktop-Symbol anlegen* creates a shortcut on the desktop and in the start menu.
- Windows: the MIDI output "Microsoft GS Wavetable Synth" is a software synthesizer of Windows. It
  always plays through the Windows default device, while DrumMachine plays through the output
  chosen under *Audio …*. With *Standard (System)* there, DrumMachine follows a change of the
  Windows default output by itself (checked once a second; a playing song goes on after a short gap);
  *Neu suchen* does it at once. If the output disappears while the program runs (monitor with
  speakers switched off), the sound is opened again on another output within about a second.
- macOS: zenity is available via Homebrew; OpenGL is deprecated there but still
  available. The GC pause ends below 1 GB of free memory, which macOS often reports even when
  enough RAM is available.
- MIDI uses PortMidi, which exists for all three systems; only Linux (ALSA) is tested. On Windows
  the program runs, recording and output through a drum module are untested.
- High priority (`start_drum.sh --prio`, *Audio …* → *Hohe Priorität*) and the realtime audio thread use
  Linux scheduling (`nice`, SCHED_FIFO); Windows gets the priority class "high" instead, on macOS the
  program runs with normal priority.
- Settings, built kits, the songs of an installed package and the log are stored in `~/.config`,
  `~/.local/share` and `~/.local/state` (XDG) on every system; the usual places would be `%APPDATA%` on Windows and
  `~/Library/Application Support` on macOS.

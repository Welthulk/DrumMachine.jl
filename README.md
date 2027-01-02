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

- **Grooves:** 12 tracks, ghost notes, accents, flams, rolls, swing and odd meters, up to 96 patterns per song, 55 presets
- **Notation:** the song as drum notation with a running cursor, for printing, as a video or as MusicXML
- **Taiko:** a score with one line per drum, spoken syllables and calls
- **Kits:** BlackPearl, 808, 909 and a taiko kit included, 14 downloads in the kit menu
- **E-drum kit:** recording by USB, playback through the module, made for the Roland TD-27
- **Practice and stage:** metronome, WAV editor and setup player

The interface is available in English and German. All features: [FEATURES.md](FEATURES.md).

## Installation

Tested on Linux, runs on Windows too (MIDI untested there); macOS is untested, see [PLATFORMS.md](PLATFORMS.md).
You need a graphics driver with OpenGL and a sound card.

1. Install Julia with [juliaup](https://github.com/JuliaLang/juliaup), on Linux:

   ```bash
   curl -fsSL https://install.julialang.org | sh
   ```

2. Install and start DrumMachine:

   ```bash
   julia -t auto -e 'using Pkg; Pkg.add("DrumMachine"); using DrumMachine; DrumMachine.run()'
   ```

After that, *Info* → *Desktop-Symbol anlegen* in the program puts a start icon on the desktop.
Running from a git checkout, a faster start, crackling sound: see the [guide](docs/guide.md).

![Notation](docs/notation.png)

## Documentation

The **?** button in the program explains the controls. The pages are also [online](https://welthulk.github.io/DrumMachine.jl/dev/).

| Page | Content |
|---|---|
| [Guide](docs/guide.md) | installation, start, editing patterns, crackles and dropouts, settings, log |
| [Notation](docs/notation.md) | drum notation, printing, video, MusicXML |
| [Taiko](docs/taiko.md) | taiko score, importing pieces written in syllables (`Don doko Don ka`) |
| [MIDI](docs/midi.md), [TD-27](docs/td27.md) | recording from an e-drum kit, playing through the module, MIDI files |
| [Metronome](docs/metronome.md), [WAV editor](docs/wav-editor.md), [Setup player](docs/player.md) | the other windows |
| [Song format](docs/song-format.md) | the song files, all keys |
| [Kits](KITS.md) | sample kits, sources and licenses |
| [Changelog](CHANGELOG.md) | changes per version |

Found a bug? Please open an [issue](https://github.com/Welthulk/DrumMachine.jl/issues) and attach the
[log](docs/guide.md#log). Other ways to help: [SUPPORT.md](SUPPORT.md).

## Citing

If you use DrumMachine.jl for a recording, a video, a lesson or a paper, a mention is welcome, for example:

> Drums made with DrumMachine.jl, https://github.com/Welthulk/DrumMachine.jl

<details>
<summary>BibTeX for papers</summary>

Please add the version you used (shown in the *Info* window).

```bibtex
@software{drummachine_jl,
  author = {Schmitz, Udo},
  title  = {DrumMachine.jl: step sequencer, drum notation and sample kits in Julia},
  year   = {2027},
  url    = {https://github.com/Welthulk/DrumMachine.jl}
}
```

</details>

This is a request, not a condition of the license. Most sample kits ask for the name of their author: [KITS.md](KITS.md).

## License

Code: [AGPL-3.0](LICENSE) (up to 1.7.0: MIT). The samples are licensed as listed in [KITS.md](KITS.md).

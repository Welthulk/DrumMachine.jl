# DrumMachine.jl

[![main](https://img.shields.io/badge/dynamic/toml?url=https%3A%2F%2Fraw.githubusercontent.com%2FWelthulk%2FDrumMachine.jl%2Fmain%2FProject.toml&query=%24.version&label=main&color=orange)](https://github.com/Welthulk/DrumMachine.jl)
[![Release](https://img.shields.io/github/v/release/Welthulk/DrumMachine.jl?label=release)](https://github.com/Welthulk/DrumMachine.jl/releases)
[![CI](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/Welthulk/DrumMachine.jl/actions/workflows/CI.yml)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://welthulk.github.io/DrumMachine.jl/dev/)
[![Julia](https://img.shields.io/badge/Julia-1.13-9558B2?logo=julia&logoColor=white)](https://julialang.org)
[![License](https://img.shields.io/github/license/Welthulk/DrumMachine.jl)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Windows-lightgrey)](PLATFORMS.md)

[English](README.md) | Deutsch

DrumMachine ist ein Step-Sequencer zum Schlagzeug-Üben: Du trägst einen Groove ein, hörst ihn dir an und spielst dazu. Für dein Drum-Modul kannst du ihn als WAV exportieren.

![Screenshot](docs/screenshot-de.png)

- **Grooves:** 13 Spuren, Ghost Notes, Akzente, Flams, Wirbel, Swing und ungerade Takte, bis zu 96 Patterns pro Song, 55 Presets
- **Noten:** der Song als Schlagzeugnoten mit laufender Marke, zum Drucken, als Video oder als MusicXML
- **Taiko:** Partitur mit einer Zeile pro Trommel, gesprochenen Silben und Rufen
- **Kits:** BlackPearl, 808, 909 und ein Taiko-Kit sind dabei, 14 Downloads im Kit-Menü
- **E-Drum:** Aufnahme per USB, Wiedergabe über das Modul, gemacht für das Roland TD-27
- **Üben und Bühne:** Metronom, WAV-Editor und Setup-Player

Die Oberfläche gibt es auf Deutsch und Englisch. Alle Funktionen: [Funktionen](docs/de/features.md).

## Installation

Getestet unter Linux, läuft auch unter Windows (MIDI dort ungetestet); macOS ist nicht getestet, siehe [Plattformen](docs/de/platforms.md).
Gebraucht werden ein Grafiktreiber mit OpenGL und eine Soundkarte.

1. Julia mit [juliaup](https://github.com/JuliaLang/juliaup) installieren, unter Linux:

   ```bash
   curl -fsSL https://install.julialang.org | sh
   ```

2. DrumMachine installieren und starten:

   ```bash
   julia -t auto -e 'using Pkg; Pkg.add("DrumMachine"); using DrumMachine; DrumMachine.run()'
   ```

Danach legt *Info* → *Desktop-Symbol anlegen* im Programm ein Startsymbol auf den Desktop.
Start aus einem git-Checkout, schnellerer Start, Knackser im Ton: siehe [Handbuch](docs/de/guide.md).

![Noten](docs/notation-de.png)

## Dokumentation

Die Bedienung erklärt der **?**-Button im Programm. Alle Seiten gibt es auch [online](https://welthulk.github.io/DrumMachine.jl/dev/de/).

| Seite | Inhalt |
|---|---|
| [Handbuch](docs/de/guide.md) | Installation, Start, Patterns bearbeiten, Knackser und Aussetzer, Einstellungen, Log |
| [Noten](docs/de/notation.md) | Schlagzeugnoten, Drucken, Video, MusicXML |
| [Taiko](docs/de/taiko.md) | Taiko-Partitur, Stücke in Silben (`Don doko Don ka`) importieren |
| [MIDI](docs/de/midi.md), [TD-27](docs/de/td27.md) | Aufnahme vom E-Drum, Wiedergabe über das Modul, MIDI-Dateien |
| [Metronom](docs/de/metronome.md), [WAV-Editor](docs/de/wav-editor.md), [Setup-Player](docs/de/player.md) | die übrigen Fenster |
| [Song-Format](docs/de/song-format.md) | die Song-Dateien, alle Schlüssel |
| [Kits](docs/de/kits.md) | Sample-Kits, Herkunft und Lizenzen |
| [Changelog](CHANGELOG.md) (englisch) | Änderungen je Version |

Fehler gefunden? Bitte ein [Issue](https://github.com/Welthulk/DrumMachine.jl/issues) anlegen und das
[Log](docs/de/guide.md#log) anhängen. Weitere Möglichkeiten zu helfen: [Unterstützen](docs/de/support.md).

## Zitieren

Wer DrumMachine.jl für eine Aufnahme, ein Video, den Unterricht oder eine Arbeit nutzt, darf es gern erwähnen, zum Beispiel so:

> Schlagzeug: DrumMachine.jl, https://github.com/Welthulk/DrumMachine.jl

<details>
<summary>BibTeX für schriftliche Arbeiten</summary>

Am besten mit der benutzten Version (steht im Fenster *Info*).

```bibtex
@software{drummachine_jl,
  author = {Schmitz, Udo},
  title  = {DrumMachine.jl: step sequencer, drum notation and sample kits in Julia},
  year   = {2027},
  url    = {https://github.com/Welthulk/DrumMachine.jl}
}
```

</details>

Das ist eine Bitte, keine Bedingung der Lizenz. Die meisten Sample-Kits verlangen die Nennung ihres Autors: [Kits](docs/de/kits.md).

## Lizenz

Code: [AGPL-3.0](LICENSE) (bis 1.7.0: MIT). Die Samples stehen unter den Lizenzen in [KITS.md](KITS.md).

# Plattformen

[English](../../PLATFORMS.md) | Deutsch

| System | Stand |
|---|---|
| Linux | Hier wird das Programm entwickelt und getestet (KDE Plasma mit Wayland, Julia 1.13) |
| Windows | Läuft. Nur MIDI (Aufnahme vom E-Drum, Ausgabe ans Modul) ist noch nicht getestet |
| macOS | nicht getestet |

Hast du das Programm unter Windows oder macOS ausprobiert? Dann schreib mir gern, wie es gelaufen ist.

## Windows

- Starte das Programm mit `start_drum.bat`.
- Datei-Dialoge gibt es noch nicht. Songs lädst du aus den Listen im Programm.
- Der Ton läuft über WASAPI, und wenn das nicht geht, über MME. Umstellen kannst du das unter *Audio …* →
  *Treiber*.
- Der MIDI-Ausgang "Microsoft GS Wavetable Synth" spielt immer über das Windows-Standardgerät,
  DrumMachine dagegen über den unter *Audio …* gewählten Ausgang.
- Mit *Hohe Priorität* läuft das Programm in der Windows-Prioritätsklasse „hoch“.

## macOS

- zenity gibt es über Homebrew. OpenGL ist dort veraltet, aber noch vorhanden.
- Die GC-Pause endet unter 1 GB freiem Speicher. macOS meldet das oft auch dann, wenn genug frei ist.
- Das Programm läuft mit normaler Priorität.

## Ordner

Einstellungen, Kits, Songs und Log liegen auf jedem System in `~/.config`, `~/.local/share` und
`~/.local/state`, auch unter Windows und macOS.

## Julia-Pakete

Diese Pakete werden automatisch mitinstalliert:

| Paket | Wofür |
|---|---|
| GLMakie | Fenster und Grafik (braucht OpenGL 3.3) |
| PortAudio | Tonausgabe |
| PortMidi_jll | MIDI-Eingang und -Ausgang |
| WAV, FLAC_jll | Samples lesen, WAV-Export |
| LibArchive_jll | heruntergeladene Kits entpacken |
| FFMPEG_jll | AAC-Export, Video |
| JSON | Drum-JSON-Import |
| PrecompileTools | schnellerer Start |

## Externe Programme

Diese Programme sind nicht zwingend nötig:

| Programm | Wofür | Ohne das Programm |
|---|---|---|
| `zenity` oder `kdialog` | Datei-Dialoge | die Dialoge öffnen sich nicht |
| `xdg-open` (macOS `open`, Windows `start`) | Links öffnen | Links öffnen sich nicht |
| `bash` | `start_drum.sh` | Start mit `julia -t auto --project=. run.jl` |

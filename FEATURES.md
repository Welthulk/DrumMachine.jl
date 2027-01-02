# Features

English | [Deutsch](docs/de/features.md)

What DrumMachine.jl can do, at a glance. Each section ends with a link to the details.

![Main window](docs/screenshot.png)

## Patterns and songs

- **Grid:** 16ths, 8ths, 32nds or triplets, 1 to 32 steps per pattern, so odd meters work too.
- **Dynamics:** ghost note, normal and accent for every note.
- **Ornaments:** flam, drag, double stroke, buzz roll.
- **Feel:** swing from straight to dotted, *Human* for small differences in time and level.
- **Conditions:** a note plays with a probability or only every 2nd, 3rd or 4th time.
- **Songs:** up to 96 patterns in a chain (`1x3 2`), each with its own tempo if you like.
- **Editing:** undo, copy and paste between songs, fills in 7 styles, 5 kinds of variations.
- **To start with:** 55 presets from rock to jungle, and example songs with form and fills.

More: [guide](docs/guide.md), [song format](docs/song-format.md)

## Sound

- **Kits:** BlackPearl is included. More recorded kits, 808, 909 and taiko are downloaded when you choose them.
- **12 tracks:** each with volume, mute, solo, pitch, timing, 3-band EQ, chorus or flanger.
- **Master effects:** room, hall, echo, drive, lo-fi, with a soft limiter.

More: [kits and licenses](KITS.md)

## Notation

![Notation window](docs/notation.png)

- **Sheet:** the song as drum notation with a running cursor. A click on a bar starts there, a double click opens it in the grid.
- **Practice:** tempo from 50 to 150 %, accents of hi-hat and ride on the downbeats or the upbeats.
- **Output:** print or PDF, MusicXML, and a video with cursor and sound.

More: [notation](docs/notation.md)

## Taiko

![Taiko score](docs/notation-taiko.png)

- **Score:** one line per drum, from o-daiko to suzu, with the spoken syllables above the notes.
- **Import:** type a piece in the spoken syllables (`Don doko Don ka`) and it becomes a song.
- **Extras:** calls, marks for the arms, right and left hand.

More: [taiko score and syllable import](docs/taiko.md)

## Practicing

- **Playback:** one pattern in a loop or the whole song, with count-in and click, 30 to 400 BPM.
- **Metronome:** time signatures up to 12/8, subdivisions, 9 sounds, gap trainer and tempo trainer.

More: [metronome](docs/metronome.md)

## E-drum kit and MIDI

- **Recording:** play on the e-drum kit and every bar becomes a pattern of a new song. Made for the Roland TD-27, other modules work through General MIDI.
- **Calibration:** play along with a groove, and the program sets the limits for soft and loud per pad.
- **Playing through the module:** notes, tempo and kit number go to the drum module.

More: [MIDI](docs/midi.md), [TD-27 settings](docs/td27.md)

## Import and export

- **Import:** MusicXML (MuseScore and others), Drum-JSON (OneMotion), musicca.com links, taiko syllables.
- **Export:** WAV, seamless WAV loops for drum modules, MIDI, MusicXML, PDF, MP4 video.
- **Song files:** plain text (TOML) that can be edited by hand.
- **Scripts:** build and export songs from Julia.

More: [song format](docs/song-format.md), [Julia API](https://welthulk.github.io/DrumMachine.jl/dev/api/)

## WAV editor

- **Editing:** cut, copy, paste, crop, reverse, fades, with undo.
- **Sound:** gain, normalize, EQ, effects.
- **Tools:** detect the BPM, put a count-in in front, save as WAV or AAC.

More: [WAV editor](docs/wav-editor.md)

## On stage

- **Setups:** songs, WAV files and MIDI files in a fixed order, prepared before the show.
- **Start:** by click, or automatically with a pause and countdown beeps.
- **Headphones:** music on one channel, click and beeps on the other.

More: [setup player](docs/player.md)

## Program

- **Languages:** English and German, with built-in help and documentation.
- **Systems:** developed on Linux, also runs on Windows ([platforms](PLATFORMS.md)).
- **Smooth playback:** buffer size, high priority and a pause for Julia's memory cleanup against crackles.
- **Convenience:** start icon, update button, last session restored, log file for bug reports.

More: [guide](docs/guide.md), [changelog](CHANGELOG.md)

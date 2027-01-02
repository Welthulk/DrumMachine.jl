# Setup player

English | [Deutsch](de/player.md)

The setup player is for the stage: it plays finished songs one after another while you play live. A
*setup* is an ordered list of songs (`.toml`), audio files (`.wav`) and MIDI files (`.mid`).

![Setup player](player.png)

## Starting

- On its own: `./start_drum.sh --player`. This includes high priority and a realtime audio thread; the
  rights for it are explained in the [guide](guide.md). The status line shows *realtime priority 70* or
  *no realtime priority*.
- From the main window: button *Player* in the header, or *Setup editor* next to it.

The player renders all songs of a setup in the background, as in the WAV export. A song can be played
as soon as its button shows its length. On stage only finished audio is played.

## Setup editor

![Setup editor](setup-editor.png)

| Control | Meaning |
|---|---|
| name, *Save* | name the setup and save it |
| *New*, *Load setup …* | start an empty setup or open a saved one |
| *Add song …* | add a song from the song list |
| *Add files (TOML/WAV/MIDI) …* | add files from any folder |
| ↑ ↓ ✕ | change the order, remove an entry |

Entries whose file is missing are red with ⚠. Loop WAVs (`<name> Loop.wav`) repeat endlessly on a drum
module and are not added; use the song itself.

Setups are stored in `~/.local/share/DrumMachine/setlists/<name>.toml` and can be edited by hand:

```toml
name = "Gig"

[[song]]
file = "/home/me/DrumMachine/songs/Rock 8tel.toml"   # absolute, or relative to the song folder
pause = 5.0                                          # seconds before the song (auto mode)
beep = true                                          # countdown beeps
```

## Player

| Control | Meaning |
|---|---|
| *Auto* | the setup runs through with pauses and beeps; clicking a song starts there |
| *Manual* | clicking a song plays it at once and stops after it |
| *▶ Start setup*, *■ Stop* | start from the first song, stop at once |
| *Pause (s)* | pause before the song, saved with the setup |
| ♪ | countdown beeps in the last 3 seconds of the pause |
| song button | title and length; yellow = pause before this song, orange = playing |

## Master

The master section adapts the sound to the room, on top of the effects of each song. It is remembered.

| Control | Meaning |
|---|---|
| *Volume* | −30 to +6 dB, with a soft limiter |
| EQ | low, mid (frequency adjustable) and high, ±12 dB each |
| *Reverb*, *Amount* | off, room, hall, cathedral |
| *Beep/count-in* | volume of the countdown beeps and the count-in |
| *Output* | stereo, or the music in mono on one channel and the beeps alone on the other |
| *MIDI output* | MIDI output for the MIDI files of the setup |

So that the audience does not hear the beeps, set *Output* to *Music left, beep right*: the left
channel goes to the PA, the right one to your headphones. A count-in inside a WAV file cannot be
separated, so export such files without count-in.

## MIDI files

A MIDI file (format 0 or 1, e.g. from the *MIDI* export or a DAW) behaves like a WAV file, with pause,
beeps and auto mode. Its notes go to the MIDI output, so the drum module or synthesizer plays them with
its own sounds, in time with the sound card. Volume, EQ and reverb do not apply to them.

- The chosen *MIDI output* is saved and opened again with the player. Without one, a MIDI file runs
  silently and the status line says so.
- A device plugged in later appears after choosing *off* and opening the menu again (also close the
  MIDI input of the main window).
- On stop, song change and close all notes are switched off.
- Tempo changes are followed. A broken file shows ⚠ and, when clicked, the reason.

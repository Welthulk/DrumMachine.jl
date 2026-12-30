# Notation

The notation window (button *Noten* in the header) shows the song as drum notation: one bar per
entry of the chain, the whole song on one sheet that scrolls. The notes are made from the grid, so
they always show what is played, also right after an edit. Nothing has to be entered twice.

![Notation](notation.png)

## What it shows

- Above each bar its number in the song and, smaller, the number of its pattern (`P3`). Bars with
  the same pattern show the same notes; an edit in the grid changes all of them.
- The time signature comes from the length of the pattern: 16 steps of 16ths are 4/4, 8 are 2/4,
  12 are 3/4, 14 are 7/8. It is shown at the start and wherever it changes.
- The header line gives the tempo, the grid and the number of bars. A pattern with its own tempo
  shows it next to the pattern number.
- While the song plays, the bar and the step that sound are highlighted. With *Mitlaufen* (follow)
  on, the sheet scrolls along so that the next rows stay in view.

## How to read it

One voice: all hits of a step share one stem. The stems point down to the beams below the staff,
one beam group per beat.

| Sign | Instrument |
|---|---|
| cross above the staff | hi-hat |
| cross in a circle above the staff | open hi-hat |
| cross below the staff | hi-hat pedal |
| cross on the top line | ride |
| diamond on the top line | ride bell |
| bold cross on a short line above the staff | crash |
| cross in the third space | side stick |
| head in the third space | snare |
| head in the bottom space | bass drum |
| head in the top space, on the fourth line, in the second space | tom 1, tom 2, floor tom |

| Sign | Meaning |
|---|---|
| `>` above a note | accent |
| head in parentheses | ghost note |
| small note with a slash before the note | flam |
| two small notes before the note | drag |
| `z` on the stem | buzz roll |
| two notes of half the length | double stroke |
| `50%`, `1:4` below the beam | condition of the note |
| `3` or `6` below the beam | triplet, sextuplet |

Accents on hi-hat and ride are left out when they only mark a steady pulse: loud on every beat
(or on every 8th) and softer between. An accent sign on every beat of every bar would only make
the page harder to read. All other accents are shown.

The note values come from the hits: a note lasts until the next hit or the end of the beat, rests
fill the remainder. With the steps `x..x` of a beat in the 16th grid the page shows a dotted 8th
and a 16th.

## Using it

| Action | Effect |
|---|---|
| *Play* | plays the song from the selected bar, or from the beginning. The main window switches to song mode |
| *Tempo* | practice tempo, 50 to 150 % of the tempo of the song. The song keeps its tempo; the slider is back at 100 % when the window closes |
| *Hi-Hat/Ride* | accents of hi-hat and ride in all patterns: *Downbeat betont* (loud on the beats, normal between), *Upbeat betont* (loud on the off-beats) or *gleich laut* (all hits normal). Ghost notes stay. Ctrl+Z in the main window takes the change back |
| click on a bar | selects the bar: the main window shows its pattern, and *Play* in song mode starts at this bar. While the song plays it jumps there |
| click on the selected bar, Esc | clears the selection, *Play* starts at the beginning |
| space bar | play / stop, as the *Play* button |
| mouse wheel, Page up / down, Home, End | scroll |
| *Größe* (size) | size of the notes; the rows are filled anew |
| *Video* | writes the notation as a video into the export folder, see below |
| *MusicXML* | writes the notation as a `.musicxml` file into the export folder, see below |
| *Drucken* (print) | writes the notation as a PDF into the export folder and opens it for printing, see below |
| *Mitlaufen* (follow) | scroll along while playing |

The accent menu changes the song, as if the levels had been set in the grid; save the song to
keep the change. The menu shows *eigene Betonung* (own accents) when the hi-hat and ride of the
song follow none of the three schemes. With *Downbeat betont* the page shows no accent signs on
the hi-hat (see above), the line under the title names the scheme instead. The practice tempo
applies to playing only: exports, recordings and the calibration use the tempo of the song.

The size is saved in the settings (`notation_size`). The window closes with the main window.

## Printing

*Drucken* writes `<song name>.pdf` into the export folder and opens it in the PDF viewer of the
system; print it from there. The pages are black on white: the rows of the window broken into
pages, the title on the first page, the song name and the page number at the foot. The notes
have the size set in the window (*Größe* 11 gives about three bars of 16ths in a row). The file
holds lines and text, no pictures, so it is sharp at any size and small (150 kB for 38 bars).

The paper is A4. For US Letter put `notation_paper = "letter"` into the settings file.

From a script:

```julia
using DrumMachine
export_notation_pdf("groove.pdf", preset("Funk: Ghost Notes"); paper = :a4, sp = 5.5)
```

`sp` is the staff space in points (1/72 inch).

## MusicXML

MusicXML is the exchange format of notation programs (MuseScore, Sibelius, Dorico, Guitar Pro).
The program reads the drum part of a score as a song and writes a song as a score.

### Reading

*Import …* in the main window takes `.musicxml`, `.xml` and the packed `.mxl`, several files at
once; Ctrl+V takes MusicXML text from the clipboard. Each file becomes a song in the song folder.
The status line lists what could not be taken over.

| In the score | In the song |
|---|---|
| bar | one pattern; equal bars share a pattern |
| repeat signs, endings (1., 2.), D.C., D.S., Fine, Coda | written out in the chain |
| instrument of a note (its MIDI number, General MIDI) | track; without a number the name of the instrument decides, without an instrument the place on the staff and the note head (the usual drum key) |
| accent | accent |
| note head in parentheses | ghost note |
| one small note before a note | flam |
| two small notes before a note | drag |
| buzz sign (`z`) on the stem | buzz roll |
| three slashes on the stem | buzz roll on every step of the note |
| one or two slashes on the stem | the note played in 8ths or 16ths |
| two notes of half a step on one drum | double stroke |
| time signature | number of steps of the pattern |
| tempo mark at the start of a bar | tempo of the song, later ones the tempo of the pattern |
| sign "repeat the bar before" | the bar again |

The grid of the song is the coarsest one that holds all notes: 16ths, 32nds, 8th triplets or
16th triplets. In 6/8, 9/8 and 12/8 the dotted quarter is the beat, so the song gets a triplet
grid. Limits:

- A song has one grid. A score that mixes 16ths and triplets fits none; the notes that do not fit
  are moved to the nearest step, and the status line says how many.
- A pattern has at most 32 steps. A longer bar (5/4 in 32nds) is split into several patterns.
- Instruments without a track (cowbell, tambourine) are left out and named. Second crash, china
  and splash go to the crash, a third tom to the nearest tom.
- MusicXML counts the drum numbers from 1, but some programs write the MIDI note itself. The
  names of the instruments show which is meant; the status line says when a file was read that way.
- Only the drum part is read: the part with the most drum notes. Dynamics marks (*p*, *f*,
  crescendo) and tempo changes inside a bar are not taken over.

### Writing

*MusicXML* in the notation window writes `<song name>.musicxml` into the export folder: the
chain as one drum part in one voice, with the note values of the notation window. Accents, ghost
notes, flam, drag, buzz roll, double strokes, triplets, time signatures and tempo changes are in
the file. Not in the file: count-in, repeats of the chain, conditions and the sound settings. A
triplet grid is written as quarter beats with triplets.

A file written by the program reads back as the same bars, with the same grid and swing.

From a script:

```julia
using DrumMachine
song, notes = import_musicxml("score.mxl")
export_musicxml("groove.musicxml", preset("Funk: Ghost Notes"))
```

## Video

*Video* writes `<song name>.mp4` into the export folder: the sheet with the cursor on the step
that sounds, scrolling along row by row, and the song as sound. The sound is the same as in the
WAV export (count-in, repeats and click as set in the main window, never a loop). During the
count-in the beats are shown as numbers; the line at the bottom shows the bar and the time.

The file is 1280×720 pixels at 30 pictures per second, H.264 with AAC sound, so it plays on
phones and can be sent through messengers. The notes have the size set in the window. A song of
3:40 minutes takes about 40 seconds and gives a file of about 18 MB. The window can still be
used meanwhile; the status line shows the progress.

From a script:

```julia
using DrumMachine
song = load_song("my song.toml")
notation_video("my song.mp4", song, first(available_kits()); sp = 12)
```

`size = (1280, 720)`, `fps = 30` and `sp` (staff space in pixels) set the picture. The function
needs a display, because the pictures are drawn in a hidden window.

# Notation

English | [Deutsch](de/notation.md)

The button *Notation* in the header shows the song as drum notation: one bar per entry of the chain,
the whole song on one sheet that scrolls. The notes are made from the grid and follow every edit.

![Notation](notation.png)

## What it shows

- Above each bar its number and, smaller, the number of its pattern (`P3`). Bars with the same
  pattern change together.
- The time signature comes from the length of the pattern: 16 steps of 16ths are 4/4, 12 are 3/4,
  14 are 7/8.
- The header line gives the tempo, the grid and the number of bars. A pattern with its own tempo
  shows it next to the pattern number. Where the swing changes, the new value stands there too.
- While the song plays, the bar and the step that sound are highlighted.

## How to read it

All hits of a step share one stem, with one beam group per beat.

| Sign | Instrument |
|---|---|
| cross above the staff | hi-hat |
| cross in a circle above the staff | open hi-hat |
| cross below the staff | hi-hat pedal |
| cross on the top line | ride |
| diamond on the top line | ride bell |
| bold cross on a short line above the staff | crash |
| bold cross on the top line | ride crash (the ride struck like a crash) |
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

Accents on hi-hat and ride are left out when they only mark a steady pulse (loud on every beat,
softer between). All other accents are shown.

## Taiko

The first menu in the window sets the song to *Drum kit* or *Taiko*. A taiko song is shown as a score
with one line per drum and the spoken syllables above the notes. The score, and how to import a piece
typed as syllables (`Don doko Don ka`): [Taiko](taiko.md).

## Using it

| Action | Effect |
|---|---|
| *Play*, space bar | plays the song from the selected bar, or from the beginning |
| *Tempo* | practice tempo, 50 to 150 %. The song keeps its tempo, exports are not affected |
| *Drum kit / Taiko* | drum notation or taiko score, saved with the song |
| *Hi-Hat/Ride* | accents of hi-hat and ride in all patterns: *Downbeat accented*, *Upbeat accented* or *even*. Ghost notes stay. This changes the song; Ctrl+Z in the main window takes it back |
| click on a bar | selects it: the main window shows its pattern and *Play* starts there. A playing song jumps there |
| double click, or Enter with a bar selected | opens the pattern in the step sequencer, with the clicked step marked |
| right click on a line (taiko only) | menu of the calls (*Su*, *Hey*, *Tscha*, *Klack* ...) |
| click on the selected bar, Esc | clears the selection |
| mouse wheel, Page up / down, Home, End | scroll |
| *Size* | size of the notes, saved for the next time |
| *Follow* | scrolls along while playing |
| *Video*, *MusicXML*, *Print* | write a file into the export folder, see below |

## Printing

*Print* writes `<song name>.pdf` into the export folder and opens it in the PDF viewer of the system;
print it from there. The pages are black on white, the notes have the size set in the window. The
paper is A4; for US Letter put `notation_paper = "letter"` into the settings file.

From a script (`sp` is the staff space in points):

```julia
using DrumMachine
export_notation_pdf("groove.pdf", preset("Funk: Ghost Notes"); paper = :a4, sp = 5.5)
```

## Video

*Video* writes `<song name>.mp4` into the export folder: the sheet with the running cursor and the
sound of the song, as in the WAV export (count-in, repeats and click as set in the main window). The
file has 1280×720 pixels at 30 pictures per second (H.264 with AAC) and plays on phones. A song of
3:40 minutes takes about 40 seconds and 18 MB. The window can be used meanwhile.

From a script (needs a display; `size`, `fps` and the staff space `sp` in pixels set the picture):

```julia
using DrumMachine
notation_video("my song.mp4", load_song("my song.toml"), first(available_kits()); sp = 12)
```

## Reading MusicXML

MusicXML is the exchange format of notation programs (MuseScore, Sibelius, Dorico, Guitar Pro).
*Import …* in the main window reads the drum part of `.musicxml`, `.xml` and packed `.mxl` files,
several at once; Ctrl+V takes MusicXML text from the clipboard. Each file becomes a song. The status
line lists what could not be taken over.

| In the score | In the song |
|---|---|
| bar | one pattern; equal bars share a pattern |
| repeat signs, endings, D.C., D.S., Fine, Coda, "repeat the bar before" | written out in the chain |
| instrument of a note | track, found by its MIDI number, its name or its place on the staff |
| accent, note head in parentheses | accent, ghost note |
| one or two small notes before a note | flam, drag |
| buzz sign (`z`) or three slashes on the stem | buzz roll |
| one or two slashes on the stem | the note played in 8ths or 16ths |
| time signature | number of steps of the pattern |
| tempo mark at the start of a bar | tempo of the song, later ones the tempo of the pattern |

Limits:

- A song has one grid, the coarsest that holds all notes. Where a score mixes 16ths and triplets,
  the notes that do not fit move to the nearest step.
- A bar of more than 32 steps is split into several patterns. 6/8, 9/8 and 12/8 get a triplet grid.
- Instruments without a track (cowbell, tambourine) are left out. China and splash go to the crash.
- Only the part with the most drum notes is read, without dynamics marks (*p*, *f*) and tempo
  changes inside a bar.

## Writing MusicXML

*MusicXML* in the notation window writes `<song name>.musicxml` into the export folder: the chain as
one drum part, with accents, ghost notes, ornaments, triplets, time signatures and tempo changes. Not
in the file: count-in, repeats of the chain, conditions and sound settings. A taiko song is written
without the syllables.

```julia
using DrumMachine
song, notes = import_musicxml("score.mxl")
export_musicxml("groove.musicxml", preset("Funk: Ghost Notes"))
```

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

## Taiko

The first menu in the window sets the song to *Schlagzeug* (drum kit) or *Taiko*. In a taiko song
the 12 tracks are the drums of an ensemble, and the notation is a score with one line per drum:

| Line | Tracks in the grid | Notes |
|---|---|---|
| Kane, Chappa, Suzu (together: Narimono) | *Kane chan*, *Kane chi*, *Chappa*, *Suzu* | diamond: ringing kane, cross: damped kane, bold cross above the line: chappa, cross below: suzu |
| Shime | *Shime*, *Shime Ka* | head on the line: skin, cross above: rim |
| Ko-Daiko (small drum) | *Ko-Daiko*, *Ko-Daiko Ka* | the same |
| Chu-Daiko (middle drum) | *Chu-Daiko*, *Chu-Daiko Ka* | the same |
| O-Daiko (large drum) | *O-Daiko*, *O-Daiko Ka* | the same |

![Taiko score](notation-taiko.png)

Only drums that play somewhere in the song get a line. *Taiko Echo* and *Taiko Matsuri*
in `songs/` are examples.

Above the notes stand the syllables the strokes are spoken with (kuchi shoga):

| Stroke | right hand | left hand |
|---|---|---|
| skin, a quarter or longer | don | kon |
| skin, an 8th | do | ko |
| skin, shorter | do | go |
| skin, ghost note | tsu | ku |
| rim | ka | ra |
| shime, a quarter or longer | ten | ken |
| shime, shorter | te | ke |

The kane is *chan* (ringing, short: *cha*) and *chi*, *ki* (damped), the chappa *jan*, the suzu
*shan*. Accents are in capitals. *su* marks a rest that is counted: a beat that starts with a rest
before a stroke, and an empty first or third beat before a stroke on the next.

Words the players call out, such as *Su*, *Hey* or *Tscha*, and the sticks struck together
(*Klack*) are set with a right click in the score. The line you click is the drum whose player
calls; a small menu opens for this place (the nearest half beat). A click on a word sets it, the
same word again or *kein Ruf* (no call) removes it. *Klack* can stand together with a word, and
each line can have its own call at the same time. The calls stand in quotation marks above the
line, over a stroke above its syllable. They sound from where the drum stands and are silent when
its skin track is muted. Other words can be set in the song file (`calls`, see
[Song format](song-format.md)) and are then in the menu, too. In a song with calls the counted
*su* is left out.

The arm that swings can be marked, also on a rest: red discs with *R* or *L* above the chu-daiko
(or the lowest drum if none plays). They are set in the song file (`arms`, see
[Song format](song-format.md)) or typed as a line of their own, see below. They are shown in the
window, in the video and in print and make no sound.

Groups speak differently. With `taiko_rim = "taka"` in the settings file the rim is *ta* and *ka*,
and *tak* for a long stroke. With `taiko_shime = "don"` the shime is spoken like the other drums
(*don*, *do ko*). With `taiko_sync = "yokata"` the figure short, long, short (an 8th, a quarter, an
8th, starting on the beat) is *yo ka ta* instead of *do kon ko*.

The song does not say which hand plays; the program works it out from the rhythm. A stroke is
played with the right hand unless it comes less than a quarter after the one before, then the
hands alternate; a group of faster strokes within a beat starts with the right hand again
(*do do go*). In swung rhythms the right hand stays on the beats. Where a
piece wants the left hand, put the ornament `l` on the note (menu *Verzierung*).

The left hand sounds a little different. The short *ko* between two strokes of the right hand is light
(3 dB softer) on every drum, so that *don do ko* is heard as an even pulse of the right hand with a
stroke in between, not as a stroke and a double stroke. A long or accented *kon* is only a little
softer and lower than *don*, less on the o-daiko and not at all on the shime. The switch *Kon klingt etwas anders* at the
bottom right of the notation window turns that off (`taiko_kon = false` in the settings file); it
also applies to WAV and video exports.

### Typing a piece as syllables

A taiko piece can be typed in any text editor the way it is spoken. *Import …* in the main window
reads the text file (`.txt`); Ctrl+V takes the text from the clipboard. Both make a new song.

```
Titel: Übung
Tempo: 110

Shime:     ten teke ten teke x2

Teil 1:
Shime:     ten teke ten teke x4
O-Daiko:   DON - don - x4
Chu:       ||: don ka don ka | don doko kara ka :||

Teil 2:
Shime+Chu: DOKO doko DOKO doko | "Hey" doko DON -
```

| Typed | Plays |
|---|---|
| `don` `kon` `ten` `ken`, `tak` | skin (`kon`, `ken` left hand) and rim, until the next beat |
| `do` `ko` `te` `ke`, `ta` `ka` `ra` | the same for half a beat: `doko`, `teke`, `taka` and `kara` fill one beat |
| `do don do don` | syncopated: half a beat, a beat, half a beat, a beat |
| `ka` alone (`don ka don ka`) | rim, until the next beat |
| `tsu` `ku` | ghost note |
| `chan`, `chi` `ki`, `jan`, `shan` | kane ringing, kane damped, chappa, suzu |
| `-` | rest until the next beat, also `su`, `yo`, `da`, `hup`; `sore` and `iya` are two beats |
| `.` | rest of half a beat: `do . ko` |
| `"Su"` | rest until the next beat with the word called out |
| `(doko)` | twice as fast, `do(doko)` is an 8th and two 16ths |
| `dongo`, `kakka` | swung pair (triplet, long and short) |
| `DON`, `doKon`, `>don` | accent |
| `yo ka ta` | the figure short, long, short on the skin, two beats together (also `jo ga da`); `yo` alone is a rest |
| `<don`, `<doko` | soft (ghost note, in the score *tsu*, *ku*) |
| `klack`, `kachi` | the sticks struck together, until the next beat |

Words can be joined (`dokodon`, `dondoko`), capitals inside a line only matter for accents.

- `|` is the bar line. It fills the bar with rests, and so does the end of a line: `don doko don |`
  is a bar of four beats. A line without bar lines is cut into bars.
- `||: … :||` is played twice, `||: … :|| x3` three times. `x3` at the end of a line without repeat
  signs repeats the line.
- `Shime:`, `Chu:`, `Ko:`, `O:`, `Kane:`, `Chappa:`, `Suzu:` name the drum, `Shime+Chu:` two that
  play the same. Lines of different drums below each other sound together. A line without a name
  belongs to the drum before it, at the start to the chu-daiko.
- `Arme:` (or `Arms:`) is a line for the arms: `Arme: R - L -` tells which arm swings on which beat.
  It makes no sound, see below.
- An empty line or a heading (`Teil 2:`) starts the next section; there all drums begin together.
- `Titel:` (or `Title:`), `Tempo:`, `Takt: 3/4` and `Kit:` stand at the top. `Tempo:` and `Takt:`
  can change further down. Everything after `#` is a comment.

The status line names words that were not understood; each counts as a rest until the next beat. A
line without any syllable is skipped. To change a piece, edit the text and import it again; the
song from before stays, the new one gets a number behind its name.

*Taiko* also chooses a taiko kit: *Taiko* if it is installed, otherwise *Taiko (Synth)*. The
recordings of *Taiko* are downloaded from the kit menu (14 MB, see [KITS.md](https://github.com/Welthulk/DrumMachine.jl/blob/main/KITS.md)).
*Taiko 2* (8 MB) in the same menu has own recordings of a taiko group; choose it in the kit menu. The
menu *Shime/Kane* sets the accents of shime and kane, as *Hi-Hat/Ride* does in a drum song.

## Using it

| Action | Effect |
|---|---|
| *Play* | plays the song from the selected bar, or from the beginning. The main window switches to song mode |
| *Tempo* | practice tempo, 50 to 150 % of the tempo of the song. The song keeps its tempo; the slider is back at 100 % when the window closes |
| *Schlagzeug / Taiko* | drum notation or taiko score, saved with the song, see above |
| *Hi-Hat/Ride* | accents of hi-hat and ride in all patterns: *Downbeat betont* (loud on the beats, normal between), *Upbeat betont* (loud on the off-beats) or *gleich laut* (all hits normal). Ghost notes stay. Ctrl+Z in the main window takes the change back |
| click on a bar | selects the bar: the main window shows its pattern, and *Play* in song mode starts at this bar. While the song plays it jumps there |
| double click on a bar, or Enter with a bar selected | opens the pattern of the bar in the step sequencer: the main window comes to the front, the clicked step is marked in the grid, a playing song stops. The status line names the other bars that play the same pattern, as an edit changes them too |
| right click on a line of the score (taiko only) | menu of the calls (*Su*, *Hey*, *Tscha*, *Klack* ...) for this drum and place. Ctrl+Z in the main window takes the change back |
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

A file written by the program reads back as the same bars, with the same grid and swing. A taiko
song is written as one part with the names of the drums, without the syllables, and reads back as
a taiko song.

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

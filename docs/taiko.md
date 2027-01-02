# Taiko

English | [Deutsch](de/taiko.md)

Taiko pieces as a score, and how to import a piece written in the spoken syllables
(`Don doko Don ka`), the way taiko groups write it down.

![Taiko score](notation-taiko.png)

## Importing syllables

The spoken syllables are called kuchi shoga. To import a piece written that way:

1. Type the piece in any text editor and save it as `.txt`.
2. Choose *Import …* in the main window. Or copy the text and press Ctrl+V there.
3. It becomes a new song, and the notation window shows it as a score.

```
Title: Exercise
Tempo: 110

Shime:     ten teke ten teke x2

Part 1:
Shime:     ten teke ten teke x4
O-Daiko:   DON - don - x4
Chu:       ||: don ka don ka | don doko kara ka :||

Part 2:
Shime+Chu: DOKO doko DOKO doko | "Hey" doko DON -
```

Use Latin letters. Japanese characters, pictures and PDFs are not read, such a piece has to be typed.

| Typed | Plays |
|---|---|
| `don` `kon` `ten` `ken` | skin, right and left hand, until the next beat |
| `tak`, `ka` alone (`don ka don ka`) | rim, until the next beat |
| `do` `ko` `te` `ke`, `ta` `ka` `ra` | half a beat: `doko`, `teke`, `taka` and `kara` fill one beat |
| `do don do don` | syncopated: half a beat, a beat, half a beat, a beat |
| `yo ka ta` | short, long, short on the skin, two beats together (also `jo ga da`) |
| `(doko)` | twice as fast, `do(doko)` is an 8th and two 16ths |
| `dongo`, `kakka` | swung pair (long and short) |
| `DON`, `doKon`, `>don` | accent |
| `<don`, `<doko`, `tsu`, `ku` | soft (ghost note) |
| `chan`, `chi` `ki`, `jan`, `shan` | kane ringing, kane damped, chappa, suzu |
| `-` | rest until the next beat, also `su`, `yo`, `da`, `hup`; `sore` and `iya` are two beats |
| `.` | rest of half a beat: `do . ko` |
| `"Su"` | rest until the next beat with the word called out |
| `klack`, `kachi` | the sticks struck together, until the next beat |

Words can be joined (`dokodon`, `dondoko`).

- `|` is the bar line. It fills the bar with rests, and so does the end of a line. A line without bar
  lines is cut into bars.
- `||: … :||` is played twice, `||: … :|| x3` three times. `x3` at the end of a line repeats the line.
- `Shime:`, `Chu:`, `Ko:`, `O:`, `Kane:`, `Chappa:`, `Suzu:` name the drum, `Shime+Chu:` two that
  play the same. Lines below each other sound together. A line without a name belongs to the drum
  before it, at the start to the chu-daiko.
- `Arms: R - L -` tells which arm swings on which beat. It is shown in the score and makes no sound.
- An empty line or a heading (`Part 2:`) starts the next section.
- `Title:`, `Tempo:`, `Time: 3/4` and `Kit:` stand at the top. `Tempo:` and `Time:` can change
  further down. Everything after `#` is a comment.

The status line names words that were not understood; each counts as a rest. To change a piece, edit
the text and import it again. The song from before stays.

## The score

The first menu in the [notation window](notation.md) sets the song to *Drum kit* or *Taiko*. In a
taiko song the 12 tracks are the drums of an ensemble, with one line per drum that plays:

| Line | Tracks in the grid | Notes |
|---|---|---|
| Kane, Chappa, Suzu (together: Narimono) | *Kane chan*, *Kane chi*, *Chappa*, *Suzu* | diamond: ringing kane, cross: damped kane, bold cross above the line: chappa, cross below: suzu |
| Shime | *Shime*, *Shime Ka* | head on the line: skin, cross above: rim |
| Ko-Daiko (small drum) | *Ko-Daiko*, *Ko-Daiko Ka* | the same |
| Chu-Daiko (middle drum) | *Chu-Daiko*, *Chu-Daiko Ka* | the same |
| O-Daiko (large drum) | *O-Daiko*, *O-Daiko Ka* | the same |

*Taiko Echo* and *Taiko Matsuri* are example songs. Above the notes stand the spoken syllables,
accents in capitals:

| Stroke | right hand | left hand |
|---|---|---|
| skin, a quarter or longer | don | kon |
| skin, an 8th | do | ko |
| skin, shorter | do | go |
| skin, ghost note | tsu | ku |
| rim | ka | ra |
| shime, a quarter or longer | ten | ken |
| shime, shorter | te | ke |

*su* marks a rest that is counted. Groups speak differently, so the settings file can change this:

| Setting | Effect |
|---|---|
| `taiko_rim = "taka"` | the rim is *ta* and *ka*, *tak* for a long stroke |
| `taiko_shime = "don"` | the shime is spoken like the other drums |
| `taiko_sync = "yokata"` | the figure short, long, short is *yo ka ta* instead of *do kon ko* |

## Hands

The program works out the hands from the rhythm: the right hand plays unless a stroke comes less than
a quarter after the one before, then the hands alternate. Where a piece wants the left hand, put the
ornament `l` on the note (menu *Ornament*).

The left hand sounds a little softer, above all the short *ko* between two strokes of the right hand.
The switch *Kon sounds a little different* at the bottom right of the notation window turns that off,
also for exports.

Red discs with *R* or *L* above the chu-daiko mark the arm that swings, also on a rest. They come from
the line `Arms:` in the syllables or from `arms` in the song file.

## Calls

A right click on a line of the score opens a menu with the words the players call out (*Su*, *Hey*,
*Tscha*) and the sticks struck together (*Klack*). A click on a word sets it at the nearest half
beat, the same word again or *no call* removes it. *Klack* can stand together with a word. The calls
are heard when the song plays. Other words, and recordings of your own, are set in files, see
[Song format](song-format.md).

## Kits and accents

*Taiko* also chooses a taiko kit: *Taiko* if it is installed, otherwise *Taiko (Synth)*. *Taiko* (14 MB)
and *Taiko 2* (8 MB, own recordings of a taiko group) are downloaded from the kit menu. The menu
*Shime/Kane* sets the accents of shime and kane, as *Hi-Hat/Ride* does in a drum song.

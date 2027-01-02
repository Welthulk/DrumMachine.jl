# WAV editor

English | [Deutsch](de/wav-editor.md)

The button *WAV Editor* in the header opens an editor for WAV files, for example for a groove you just
exported. The last export of the session is loaded right away.

![WAV editor](wav-editor.png)

## Opening and saving

- *Open …* loads any WAV: 8 to 32 bit, mono or stereo, any sample rate. *Open last export* loads the
  last WAV exported in this session.
- *Save* overwrites the open file, *Save as …* asks for a new name, *Save selection …* saves only the
  selection, for example a single bar.
- *Format*: 16 bit, 24 bit, 32-bit float or AAC (.m4a). AAC is for messengers: *Save* then writes an
  .m4a next to the WAV and leaves the WAV unchanged.
- *Channels*: mono or stereo.

Saved files contain no extra metadata, because the Roland TD-27 rejects such files. It also shows only
16 characters of a file name, so saving warns about long names.

A dot after the file name marks unsaved changes. Opening another file then needs a second click.
**Closing the window does not ask, so save first.**

## Selecting and playing

| Action | Effect |
|---|---|
| click | sets the cursor |
| drag, Shift + click | selects a range, extends it |
| mouse wheel, *+* / *−* / *All* / *Selection* | zoom |
| slider below the waveform | scrolls when zoomed in |
| *Play*, *Play selection*, *Loop* | plays from the cursor or the selection, *Loop* repeats it |

Playback bypasses the master effect and the limiter: the file is heard as it will be saved.

## Editing

Edits apply to the selection. Without one, level and effect edits apply to the whole file; *Cut*,
*Delete*, *Crop* and *Silence* need a selection.

| Button | Effect |
|---|---|
| *Cut* / *Copy* / *Paste* | paste inserts at the cursor, or before the selection |
| *Delete* | removes the selection |
| *Crop* | keeps only the selection |
| *Silence*, *Reverse* | silences or reverses the selection |
| *Fade in* / *Fade out* | curve *linear* or *smooth* (better on drums) |
| *Normalize* | scales the peak to 0, -0.1, -1, -3 or -6 dBFS |
| *Apply gain* | changes the level, -24 to +24 dB |
| *Apply effect* | Room, Hall, Echo (one 8th at the BPM of the count-in row), Chorus, Flanger or Drive |
| *Apply EQ* | 3 bands, ±12 dB |
| *insert at cursor* | inserts silence of the given length |
| *Count-in … prepend* | puts 1 to 8 clicks at the given BPM before the audio |
| *Detect BPM* | estimates the tempo. Very syncopated grooves can give a related tempo, so check it |

Every edit can be undone (*Undo*, up to 30 steps and 1 GB) and redone.

## Keyboard

| Key | Action |
|---|---|
| Space | play / stop |
| Ctrl+Z / Ctrl+Y | undo / redo |
| Ctrl+X / Ctrl+C / Ctrl+V | cut / copy / paste |
| Delete | delete selection |
| Ctrl+A / Esc | select all / clear selection |
| Home / End | cursor to start / end |
| Ctrl+S | save |

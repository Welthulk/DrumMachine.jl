# MIDI

English | [Deutsch](de/midi.md)

Record from an electronic drum kit, let the module play your patterns, and export songs as MIDI files.
The kit is connected by USB, no MIDI interface is needed. The defaults are made for the Roland TD-27
(settings on the module: [td27.md](td27.md)); other modules work through General MIDI notes or your own
note table. On Windows, MIDI has not been tested yet.

## Connecting

1. Connect the module to the computer with a USB cable. On Linux the TD-27 must be in USB driver mode
   GENERIC (then switch it off and on again).
2. Choose it in the *MIDI* menu in the transport panel. The choice is saved.
3. Hit a pad: the status line shows track, note number and velocity.

If the module was switched off or replugged while its input was open, press *↻*. It searches again and
also rereads the MIDI settings.

## Recording

1. Press *● Record*. A window opens with tempo, grid, bar length (2/4 to 7/4) and the length of the
   recording: free or 2 to 32 bars.
2. Press *Start*. A click plays, and nothing is recorded before your first hit, so there is time to get
   to the kit.
3. From the first hit on, every bar is recorded. The window shows the bar in large letters.
4. Free recordings end after 8 seconds without a hit, or with *Stop* or the space bar.
5. The recording is loaded as a new song. Keep it with *Save*, or get your previous song back with
   *Undo* in the result window (backup: `~/.local/state/DrumMachine/vor_aufnahme.toml`).

How the hits become a song:

- Every hit goes to the nearest step, without swing. A hit just before a bar line goes to step 1 of the
  next bar.
- Every bar becomes a chain entry, equal bars share a pattern. Beyond 24 different patterns a bar takes
  the most similar one.
- Velocity sets the level: below `midi_ghost` (45) a ghost note, from `midi_accent` (105) on an accent.
- The status line shows how far each hit is from its step, e.g. `→ bar 3, step 5 (+12 ms)`.

*Monitor* also plays the kit sound of each hit. It is late by the audio buffer, so for playing use the
sound of the module.

## Calibrate

Pads respond differently, and so does every player. *Calibrate* finds the velocity limits per track from
your playing:

1. Choose the MIDI input and press *Calibrate*. Your song is put aside and this groove plays at 80 BPM:

   ```
            1 e + a 2 e + a 3 e + a 4 e + a
   HiHat    X . x . X . x . X . x . X . x .
   Snare    . . . . x . o . . . . . x . o .
   Kick     x . . . . . . . x . . . . . . .
   ```

2. Play along, loud and soft as written. The first 8 bars after your first hit are for settling in.
3. Stop playing for 6 seconds and the measurement ends. Your song comes back as it was.
4. The result window shows each hit with the old and the new limits, and your timing. *Apply* saves
   both (`[midi_levels]`, `midi_offset_ms`), *Discard* changes nothing.

Only tracks with at least 8 hits are changed. Toms and cymbals are not in the groove; set them by hand
in `[midi_levels]` if needed. Run it again after changing the trigger settings of the module.

## Note table

Factory notes of the TD-27 and the track they go to:

| Pad | Notes | Track |
|---|---|---|
| Kick | 36 | Kick |
| Snare head, rim | 38, 40 | Snare |
| Snare cross stick | 37 | Side Stick |
| Tom 1 head, rim | 48, 50 | Tom 1 |
| Tom 2 head, rim | 45, 47 | Tom 2 |
| Tom 3 head, rim | 43, 58 | Floor Tom |
| Hi-hat open bow, edge | 46, 26 | HH Open |
| Hi-hat closed bow, edge | 42, 22 | HiHat |
| Hi-hat pedal | 44 | HH Pedal |
| Crash 1 bow, edge | 49, 55 | Crash |
| Crash 2 bow, edge | 57, 52 | Crash |
| Ride bow | 51 | Ride |
| Ride edge | 59 | Ride Crash |
| Ride bell | 53 | Ride Bell |

Also read for other modules: 35 Kick, 39 Snare, 41 Floor Tom. Your own assignments go into `[midi_map]`,
with the track ids `Kick`, `Snare`, `Rim`, `HiHat`, `HHOpen`, `HHPedal`, `Tom`, `Tom2`, `FloorTom`,
`Ride`, `RideBell`, `Crash`, `RideCrash`, or `"off"` to ignore a note.

## Settings

In `~/.config/DrumMachine/settings.toml`, read at the start and with *↻*:

```toml
midi_device = "TD-27 MIDI 1"     # MIDI input, set by the menu
midi_ghost = 45                  # velocity below this: ghost note
midi_accent = 105                # velocity from this on: accent
midi_offset_ms = 0               # timing correction in ms, positive = hits count earlier
midi_out_device = "TD-27 MIDI 1" # MIDI output, set by the menu Output
midi_out_level = 100             # velocity of the notes sent in %
midi_out_mode = "notes"          # "notes": notes and clock, "clock": clock only
midi_out_kit = 0                 # kit of the module (1 to 128), 0 = none

[midi_levels]                    # per track: [ghost below, accent from]; set by Calibrate
HiHat = [36, 66]

[midi_map]
"40" = "Rim"                     # snare rim as side stick
"60" = "Crash"                   # an extra pad on note 60
"26" = "off"                     # ignore the open hi-hat edge
```

The top-level keys have to come before the tables in square brackets.

**Timing:** DrumMachine subtracts the delay of the audio buffer from every hit. If hits still land too
late or too early by the same amount, *Calibrate* corrects it, or you set `midi_offset_ms` by hand: if
most hits show about `+15 ms`, set 15.

## Playing through the module

With a device chosen in *Output*, *Play* sends the pattern or the chain to the module instead of playing
the kit. Count-in and click still come from the sound card.

- *Level* (10 to 100 %) makes the playback quieter than your own playing. It scales the velocity,
  because the TD-27 does not take MIDI volume.
- *Kit* (1 to 128) is the kit of the module, sent as program change. Empty sends nothing. The module
  plays one kit at a time, so it applies to your pads as well.
- The MIDI clock goes along, so the click of the module can follow the tempo ([td27.md](td27.md)).
- *· clock only*: each output is in the menu a second time. Then only the clock goes out and the kit
  sound of DrumMachine plays the pattern, while you play the module's kit along.
- If the module stops answering, choose *off* and the output again.

Notes are sent on channel 10 with velocity 35, 90 and 120 for ghost note, normal and accent, scaled by
track volume and *Human*.

## MIDI file export

The *MIDI* button next to *Export WAV* writes `<name>.mid` into the export folder, for a DAW, MuseScore
or a drum module. It uses the settings of the WAV export: chain, repeats, count-in, click and *Loop*.

- Format 0, 960 ticks per quarter note, channel 10. One note per track, the first of the table above
  for each pad; click 33, beat 1 34.
- Swing, ornaments, tempo changes and time signatures are in the file. Muted tracks are left out.
- Controller 4 before each hi-hat note tells Roland modules whether the hi-hat is open or closed.
- With a number in *Kit* the file starts with that program change.
- Without count-in, a flam or drag on step 1 gets a short pickup bar, as in the WAV export.
- Triplet bars that do not fill whole 8ths have no exact time signature; the status line warns. Pad
  such patterns to whole beats.

From a script: `export_midi("groove.mid", song)`. The [setup player](player.md) plays MIDI files through
a MIDI output.

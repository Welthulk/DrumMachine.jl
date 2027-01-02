# Features

Overview of what DrumMachine.jl can do. Details are in the [guide](docs/guide.md) and in [docs/](docs).
Changes per version: [CHANGELOG.md](CHANGELOG.md).

## Grid and patterns

- Grid in 16ths, 8th triplets, 16th triplets, 8ths or 32nds.
- 1 to 32 steps per pattern, so odd meters work (12 steps for 3/4, 20 for 5/4, 28 for 7/4).
- Three dynamics per note: ghost (`o`), normal (`x`), accent (`X`). Each level plays at one loudness, the accent at least 6 dB above normal, the ghost note at least 8 dB below.
- *Human* per song (0 to 200 %): at 100 % level (up to ±3 dB, more for ghost notes, less for accents) and timing (up to ±10 ms, also early) per hit, at 200 % twice that. The timing drifts slowly instead of jumping from hit to hit, hits on the same step stay together, hi-hat and ride play the beats louder than the notes between them, and the kit picks the recording that was played about as loud as the hit.
- Ornaments per note: double stroke, buzz roll, flam, drag, and a sign for the left hand in the taiko score. Timing per song in ms, volume of the grace notes adjustable.
- Swing from straight to dotted (50 to 80 %), on 8ths or 16ths or automatic. The bar length stays the same: an incomplete swing pair or triplet group at the end of an odd bar is played straight.
- Conditions per note: plays with a probability (10 to 90 %) or only in pass n of m (`4:4` = every 4th time, `1:2`, `3:3` …). WAV and MIDI export make the same choices, live playback chooses anew at each start.
- Up to 96 patterns per song, played in a chain (`1x3 2` = 1 1 1 2). The pattern buttons come in rows of 24, as many rows as the song needs.
- Undo and redo in the pattern editor (Ctrl+Z, Ctrl+Y, 100 steps): notes, ornaments, conditions, steps, pattern tempo, chain, new and deleted patterns.
- Copy and paste a pattern (Ctrl+C, Ctrl+V), also between songs; the clipboard holds the pattern as text in the song format.
- Double a pattern (16 to 32 steps, the second bar a copy to vary), shift it by one step.
- 5 variations as a new pattern: ghost notes on the snare (each with 50 %), extra bass drum, open hi-hat at the end of the bar, crash on 1, half the hi-hat.
- Own tempo per pattern, so the tempo can change within a song.
- *+ Fill* creates a fill pattern from the current groove, 7 styles. In odd meters kick and accents fall on the beats of the bar.
- 55 presets: rock, pop, country, funk, shuffle, blues, jazz, latin, reggae, hip-hop, R&B, drum and bass, jungle, march, odd meters, one for *Einmessen*.
- Preset menu and song menu: wide panels like the kit menu, presets grouped by style, songs grouped into own songs and example songs; long lists scroll with the mouse wheel.
- Example songs with form, fills and track effects in `songs/`, two of them for taiko (*Taiko Echo*, *Taiko Matsuri*).

## Sound

- 12 tracks: kick, snare, side stick, hi-hat closed, open and pedal, tom 1, tom 2, floor tom, ride, ride bell, crash. Kits recorded with two toms get tom 2 from tom 1, 3 semitones lower.
- Kits from sample libraries (AVL, DrumGizmo, Virtuosity), several velocity layers and round robins, plus 808, 909 and taiko synth kits. BlackPearl is included, the others are downloaded when chosen in the kit menu or with `auto_kits = true` (see [KITS.md](KITS.md)). A failed download stays in the menu for another try; a lock file keeps two DrumMachine processes from building the same kit.
- Kit menu: a wide panel with all kits in two or more columns, in groups (drum kits, synthesizer, taiko, kits to download); kits whose names start with the same word get a group of their own from three kits on.
- Kit window (*Kits …* next to the kit menu): every downloadable kit with size, state and a progress bar (download, unpacking, building); one button per kit downloads and builds it, or builds it again.
- Taiko songs: the 12 tracks are o-daiko, chu-daiko, ko-daiko and shime (skin and rim), kane (ringing and damped), chappa and suzu, with two kits of recordings (*Taiko*, 14 MB, and *Taiko 2*, 8 MB) or a synth kit.
- Gain per kit.
- Per track: volume in dB (off, −30 to +12 dB), mute, solo, left/right swap, pitch (−12 to +12 semitones, slider next to the volume), *Feel* (every hit up to 40 ms earlier or later, e.g. a laid-back snare), 3-band EQ, chorus or flanger. Pan in the song file.
- Master effects: room, hall, echo (one 8th note at the song tempo), drive, lo-fi. Master volume with soft limiter.
- Hi-hat choke: closed, open and pedal hi-hat cut each other off.

## Playing and practicing

- Pattern mode (loops the pattern being edited) and song mode (plays the chain).
- Notation window: the song as drum notation, made from the grid, the whole song on one scrolling sheet with bar numbers. Shows accents, ghost notes, flam, drag, buzz roll, double strokes, triplets, conditions and time signatures of odd bars. The cursor follows the playback. A click on a bar shows its pattern in the grid and makes song mode start there. A double click (or Enter) goes to the step sequencer: main window in front, pattern open, clicked step marked. Own Play button, practice tempo from 50 to 150 % (the song keeps its tempo) and a menu that sets the accents of hi-hat and ride in all patterns: on the downbeats, on the upbeats or even. Video export: the sheet with the running cursor and the sound of the song as .mp4 (1280×720, H.264 with AAC), also from scripts with `notation_video`.
- Taiko score: one line per drum with the spoken syllables (don, kon, do ko, ka ra, ten, chan, su) above the notes; the hands follow from the rhythm or are set by hand, and the left hand sounds a little softer and lower (can be switched off). In the notation window, in the video and in print.
- Taiko pieces typed as syllables (`Don doko Don ka`): import from a text file or the clipboard, with several drums, repeats, accents, calls, swing, tempo and time signature.
- The syncopated figure short, long, short can be typed as `yo ka ta` and shown so in the taiko score (setting `taiko_sync`).
- Marks for the arms in the taiko score: red discs with R or L above the notes, also on rests, set in the song file or typed with the syllables.
- Calls in taiko songs (Su, Hey, Tscha, Klack): set for a drum with a right click on its line in the score or in the song file, Klack also together with a word, shown above the rests, heard in the playback, replaceable by own recordings.
- Count-in, click, tempo 30 to 400 BPM by slider or input field.
- Metronome in its own window: time signatures up to 12/8 with accent groups, subdivisions, accents, 9 sounds (click, beep, woodblock, cowbell, claves, sticks and three kit sounds), gap trainer (play n bars, mute m bars), tempo trainer (+x BPM every n bars).

## E-drum kit: recording, playing through the module, MIDI export

- Hits from an e-drum module are recorded into a new song, connected by USB, no MIDI interface needed. Note table for the Roland TD-27, General MIDI as fallback, own assignments in `[midi_map]`.
- *● Aufnahme* opens a recording window (tempo, grid, bar length 2/4 to 7/4, Start/Stop) readable from the kit. A click plays; recording begins with the first hit, so there is time to get to the kit, and ends after 8 s without a hit. The window shows the bar number and the bar being played.
- Every bar played becomes a chain entry, equal bars share a pattern (at most 24, further bars take the most similar). A hit just before a bar line goes to step 1 of the next bar; two hits on one step keep the louder level.
- Result window with all bars and their patterns; *Übernehmen* loads the recording as a new song and backs up the previous one (`vor_aufnahme.toml`).
- Velocity sets ghost note, normal or accent (thresholds `midi_ghost`, `midi_accent`, per track in `[midi_levels]`).
- *Einmessen*: loads a calibration pattern (80 BPM, hi-hat loud and soft, snare backbeat with ghost notes, kick) and opens a live window readable from the kit: waiting for the first hit, 8 bars warm-up, measuring until a 6 s pause. The result window shows per track the hits along the velocity axis with old and new thresholds and the share recognized, plus a timing histogram; *Übernehmen* saves the thresholds (`[midi_levels]`) and the timing offset (`midi_offset_ms`). The song comes back afterwards.
- Audio output latency is compensated, `midi_offset_ms` for fine tuning; the status line shows each hit's offset in ms.
- MIDI input menu, opened again at the next start. *↻* searches for devices again and rereads the MIDI settings. Notes without a track show their number in the status line.
- *Mithören* plays the kit sound of each hit, delayed by the audio buffer.
- MIDI output (menu *Ausgang*): *Play* sends pattern or song in a loop to the module (channel 10, TD-27 notes, controller 4 before hi-hat notes) instead of the kit sound, timed like the sound card. *Pegel* scales the velocity (10 to 100 %), since the TD-27 does not take MIDI volume. MIDI clock with Start and Stop, so the module's click follows the tempo (TD-27: Sync Mode EXTERNAL). Mode *· nur Clock*: only the clock goes out and the kit sound plays the pattern, so you play the module's kit along with other sounds. Field *Kit* (1 to 128): kit of the module as program change on channel 10, also written into the MIDI export. Saved as `midi_out_device`, `midi_out_mode`, `midi_out_level` and `midi_out_kit`; shared with the setup player.
- Details: [docs/midi.md](docs/midi.md).

## Against crackles and dropouts

- GC pause: Julia's garbage collection (GC) is held during playback for 2 to 20 min, against crackles at fast tempos.
- High priority: *Audio …* → *Hohe Priorität* (`prio = true`, applies at once and at every start) or `start_drum.sh --prio` (implied by `--player`). Linux: the program runs with `nice -15` and the audio thread with realtime priority 70; needs the group `pipewire` once (`sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER`), no value to enter. Windows: priority class "high" for the program; the audio thread is always "time critical" there.
- Audio buffer adjustable: *Audio …* → *Puffer*, 20 to 500 ms, 80 ms by default, 150 ms on Windows (`audio_latency` in the settings file, in seconds). Applies at once, a playing song goes on after a short gap.
- Dropouts are reported: if the sound card got its audio too late while something plays, the status line shows it with the longest times (thread not running, waiting for the engine, computing, sound card). The log keeps this and a summary per played passage (load in percent, level before the limiter).
- Setup player: songs are rendered in advance, no GC pause needed.
- After an audio device error *Play* and *● Aufnahme* open the sound card again.

## Export

- WAV like an audio CD (44.1 kHz, 16 bit), stereo or mono, left/right swapped if needed.
- Repeats, count-in bars and click as part of the export.
- WAV and MIDI files without count-in start with a pickup bar when step 1 has a flam or drag (a 16th, longer for a long flam or drag at a fast tempo), so the grace notes come before the beat.
- Loop export for drum modules: no count-in, exactly whole bars, at least 8 bars with *Human* or conditions, decay folded onto the start, flam and drag grace notes before step 1 at the end (Roland TD-27: Loop Type = LOOP).
- ASCII file names for drum modules.
- MIDI file (`.mid`, format 0, channel 10, TD-27 and General MIDI notes) for a DAW or MuseScore, with swing, pattern tempo, time signatures, ornaments, count-in and click (notes 33 and 34). Same settings as the WAV export. Triplet bars that fill whole 8ths get a signature in 8ths (9 steps at 6 per beat give 3/8). Controller 4 before each hi-hat note (127 closed and pedal, 0 open) for Roland modules. The status line warns when a bar has no exact time signature.

## WAV editor

- Cut, copy, paste, delete, crop, silence, reverse, with undo and redo (30 steps, at most 1 GB).
- Fade in and out, normalize, gain, effects (room, hall, echo …), 3-band EQ.
- Insert silence, prepend a count-in, detect the BPM.
- Save as WAV with 16 bit, 24 bit or 32 bit float, or as AAC (.m4a) for messengers.

## Setup player (stage)

- Setup editor: songs (`.toml`), WAV files and MIDI files (`.mid`, `.midi`) in order, saved as setups. Loop WAVs are not accepted.
- MIDI files play like a WAV (pause, beeps, auto mode) but through a MIDI output (menu *MIDI-Ausgang*, e.g. a drum module by USB, saved as `midi_out`). The audio thread sends the notes, timed for the moment the sound card plays the same point, so MIDI files and WAVs in one setup stay in time. Format 0 and 1 with tempo changes. All Notes Off on stop, song change and close.
- Songs are rendered in advance, on stage only finished audio is played.
- Auto mode with pause and 3-2-1 countdown beeps before each song, or manual mode: a click plays the song at once.
- Master volume, 3-band EQ, reverb (room, hall, cathedral).
- Music in mono on one channel, beeps and count-in on the other (for the headphones), or both in stereo.
- Runs on its own (`start_drum.sh --player`, which includes `--prio`: realtime priority for the audio thread if the user has the rights) or from the main window. The status line shows whether realtime priority is active.
- Closing the player stops preparing songs and frees the prepared audio.

## Files and import

- Songs are plain TOML files, readable and editable by hand ([docs/song-format.md](docs/song-format.md)). Invalid values (tempo, grid, repeats, count-in) are corrected on load.
- Songs and exports go to `~/.local/share/DrumMachine/songs` for a package installed with Pkg, to `songs/` for a git checkout or `Pkg.develop`. *Song-Ordner …* (or `song_dir` in the settings file, `DRUMMACHINE_SONG_DIR`) sets another folder; the example songs are listed as well. *Export-Ordner …* (or `export_dir`, `DRUMMACHINE_EXPORT_DIR`) sets an own folder for WAV and MIDI exports. A read-only song (e.g. an example song of an installed package) does not turn on edit mode; *Speichern* then writes a new file.
- Edit mode: *Speichern* overwrites the loaded song without asking; an error shows in the status line.
- MusicXML import (`.musicxml`, `.xml`, packed `.mxl`) from MuseScore and other notation programs: the drum part becomes a song, one pattern per bar, with repeats, endings, D.C., D.S. and Coda written out in the chain; accents, ghost notes, flam, drag, rolls, time signatures and tempo changes are taken over, and a report lists what was not.
- Printing: the notation as a PDF in pages (A4 or US Letter), black on white, opened in the PDF viewer for printing; also from scripts with `export_notation_pdf`.
- MusicXML export: the chain as a drum part with the note values of the notation window, also from scripts with `export_musicxml`.
- Drum-JSON import from browser drum machines (OneMotion), several files at once or from the clipboard.
- Links of the musicca.com drum machine become a song with Ctrl+V: tempo, meter (4/4, 3/4, 5/4, 6/8), swing, muted rows.
- The last session is restored at start.
- Julia API for scripts: build songs from text rows, presets and fills, render or export them as WAV or MIDI, read and write WAV files ([API reference](https://welthulk.github.io/DrumMachine.jl/dev/api/)).

## Program

- Interface in English and German, follows the system language.
- Built-in help (`?`) and documentation viewer (*Docs*): one button per document, sections longer than 40 lines split into pages, ◀ ▶ and the arrow keys turn pages.
- *Info* window with version, author, date of the last change, the kit licenses and the path of the log; *Log kopieren* copies its last 400 lines to the clipboard, *Log öffnen* opens the file in the editor. *Update* updates the installed package or, in a git checkout, runs `git pull` (both from the next start), *Desktop-Symbol anlegen* puts a start icon on the desktop and in the program menu (Linux and Windows), *Changelog* shows the changes of the last 18 versions, one page per version.
- The program runs only once: a second start shows a notice and ends, however it was started. Started from the icon, a small window says that the program is loading until the main window is there. In a git checkout the icon runs the start script (`--icon`): it uses the sysimage and asks in a window whether to build it when it is missing or stale; a window stays open while it is built.
- Audio window (*Audio …*): buffer and high priority (see above), on Windows the menu *Treiber* (WASAPI or MME first, `audio_api`, switches at once), and the sound card output chosen from a list (`audio_device`), *Neu suchen* reads the devices again, e.g. after plugging in headphones or a mixer. On Windows, *Standard (System)* follows a changed Windows default output by itself; a playing song goes on there after a short gap. If the output disappears (monitor with speakers switched off, headphones unplugged), the sound is opened again on another output within about a second.
- Log file `~/.local/state/DrumMachine/drummachine.log` for bug reports: warnings and errors with backtrace, start (version, Julia, system, threads), audio (buffer, reported latency, realtime priority), kits, MIDI devices, recording, calibration, exports, songs. At 1 MB it becomes `drummachine.log.1`, so at most about 2 MB are kept. Scripts using the package write no log.
- No ALSA device messages in the terminal on Linux (also not after an update, when the package is compiled again; with the sysimage `start_drum.sh` filters them). `DRUMMACHINE_ALSA_DEBUG=1` shows them, e.g. to find out why a sound card does not open.
- Closing the main window also closes the player and the metronome and saves their settings.
- *STOPP* in the header exits the program at once, without asking about unsaved edits in the setup and WAV editor; a running recording is dropped. `quit_confirm = true` in the settings file asks for a second click within 3 s.
- Windows: title bar and border of every window in black with white title text, independent of the colours set in Windows (exact colours on Windows 11, the dark title bar on Windows 10).
- Optional sysimage for a fast start (`start_drum.sh --build`, on Windows `start_drum.bat --build`). The image contains GLMakie and the audio packages, so it stays valid after an update of DrumMachine. The script offers a rebuild after package updates or a Julia update; declined, it starts without the image. `julia tools/build_sysimage.jl --full` puts DrumMachine itself into the image too: a slightly faster start, but a rebuild after every update. A "no" to the build question of the icon start is remembered: it starts without the image and asks again only after `--build`. The build takes 5 to more than 30 minutes, depending on the computer, and shows its step (1 of 3 to 3 of 3) and the time it runs, in the terminal and in the window of the icon start; from the second build on the window has a bar measured by the time the last build took.
- Dots in the terminal while the program loads; without a current sysimage after an update a note that DrumMachine is compiled again once (one to two minutes).
- Developed and tested on Linux. Runs on Windows, MIDI is untested there; macOS is untested. See [PLATFORMS.md](PLATFORMS.md).

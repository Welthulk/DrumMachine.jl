# Changelog

## 2.3.0 (2027-01-02)

- Added swing per pattern: the new field *Swing* in the pattern row takes 50 to 80 %, `Song` uses the swing of the song. The notes show where the swing changes.
- Added deleting your own songs in the menu *Load your song …*: right-click a song, then right-click it again. The file is moved to the folder `deleted` in your song folder.

## 2.2.6 (2027-01-02)

- Added the track *Ride Crash*: the ride struck with the shaft of the stick like a crash. It works in all kits, and in the notes it is a bold cross on the top line.
- Changed MIDI: the edge of the ride on an electronic kit (note 59) now plays *Ride Crash* instead of *Ride*. MIDI files, MusicXML and recording know the track too.

## 2.2.5 (2027-01-02)

- Changed the website: the menu on the left shows only the pages of the chosen language, and the first page has the links *English* and *Deutsch* too.
- Removed the red marks for the arms (`Arme:` in typed syllables, `arms` in song files) from the taiko score.

## 2.2.4 (2027-01-02)

- Added the documentation in German, on the website and in the *Docs* window when the program runs in German.
- Added a documentation page for taiko: how to write a piece in syllables (`Don doko Don ka`) and import it.
- Changed the documentation: about a third shorter, the English pages use the English button names, and the feature list has pictures.
- Fixed closed hi-hat and pedal on the same step: the pedal cut off the hi-hat, now both are heard.

## 2.2.3 (2027-01-02)

- Changed the menus for presets and songs: they open as wide panels like the kit menu, with the presets grouped by style and your own songs separate from the example songs.
- Fixed the number of presets in the guide (55).

## 2.2.2 (2027-01-02)

- Added the taiko example song `Taiko Matsuri`, set for the kit `Taiko 2`.
- Removed the example songs `Rule the World Grundgroove`, `Tom-Sawyer-Stil (Rush)` and `Wild-Thing-Stil (808)`.
- Removed the presets `Rock: Tom-Sawyer-Stil (Rush)`, `Rock: Wild-Thing-Stil (808)` and `Shuffle: Rule-the-World-Stil (Tears for Fears, 12/8)`, 55 presets.
- Changed the README: it is shorter, the details are in `docs/guide.md`.

## 2.2.1 (2027-01-01)

- Changed the kit menu: it opens as a wide panel that shows all kits at once in two or more columns, in groups (drum kits, synthesizer, taiko, kits to download). A click beside it or `Esc` closes it. The long list with the search field is gone.
- Changed the list of kits in `KITS.md`: `Taiko (Synth)` has a line of its own, and the taiko kits name their author.

## 2.2.0 (2027-01-01)

- Added taiko songs: the menu `Schlagzeug / Taiko` in the notation window turns a song into a taiko piece. The 12 tracks are then O-Daiko, Chu-Daiko, Shime, Ko-Daiko (skin and rim), Kane, Chappa and Suzu, and the notation is a score with one line per drum and the spoken syllables (don, do ko, ka) above the notes. It works in the window, in the video and in print. See `docs/notation.md`.
- Added three taiko kits: `Taiko` (recordings from two sample libraries, 14 MB) and `Taiko 2` (own recordings of a taiko group, 8 MB) in the kit menu, and `Taiko (Synth)`, which needs no download.
- Added the taiko example song `Taiko Echo`.
- Added calls to taiko songs: a right click on a line of the taiko score sets Su, Hey, Tscha or Klack (the sticks struck together) for this drum or removes it. The calls stand above the notes and are heard in the playback. Other words can be set in the song file, see `docs/song-format.md`.
- Added the import of taiko pieces typed as syllables: a text file with lines like `Shime+Chu: ||: Don doko Don ka :||` becomes a song, with `Import …` or `Ctrl+V`. See `docs/notation.md`.
- Added marks for the arms to the taiko score: red discs with R or L above the notes tell which arm swings. They are typed as a line `Arme: R - L -` or set in the song file.
- Added `yo ka ta` for the syncopated figure short, long, short: typed with the other syllables, and shown in the score with `taiko_sync = "yokata"` in the settings file.
- Added the way from the notation to the step sequencer: a double click on a bar, or `Enter` with a bar selected, brings the main window to the front with the pattern of this bar and marks the clicked step. The status line names the other bars with the same pattern.
- Added the sign `l` (left hand) to the ornaments. It changes the syllable in the taiko score.
- Added the sound of the left hand to taiko songs: the short ko in "don do ko" is played lighter, a long kon a little softer and lower than don. The switch `Kon klingt etwas anders` in the notation window turns it off.

## 2.1.1 (2026-12-31)

- Fixed the main window disappearing after a video export from the notation window. The program kept running without a window and could not be started again.

## 2.1.0 (2026-12-30)

- Added MusicXML import: `Import …` reads the drum part of `.musicxml`, `.xml` and `.mxl` files from MuseScore and other notation programs as a song. Repeats, endings, D.C., D.S. and Coda are written out in the chain. Accents, ghost notes, flam, drag, rolls, time signatures and tempo changes are taken over; the status line lists what was not. See `docs/notation.md`.
- Added MusicXML export: the button `MusicXML` in the notation window writes the song as a drum part for notation programs. Scripts can use `import_musicxml` and `export_musicxml`.
- Added printing: the button `Drucken` in the notation window writes the notation as a PDF (A4, in pages, black on white) and opens it for printing. `notation_paper = "letter"` in the settings switches to US Letter. Scripts can use `export_notation_pdf`.
- Changed the button `JSON-Import …` to `Import …`. It takes MusicXML and Drum-JSON files.

## 2.0.0 (2026-12-30)

- Added a notation window (button `Noten`): the song as drum notation, made from the grid, the whole song on one scrolling sheet with bar numbers. It shows accents, ghost notes, flam, drag, buzz roll, double strokes, triplets, conditions and the time signatures of odd bars. A cursor follows the playback. See `docs/notation.md`.
- Added bar selection in the notation window: a click on a bar shows its pattern in the grid, and `Play` in song mode starts at that bar. While the song plays, the click jumps there.
- Added a `Play` button and a `Tempo` slider to the notation window. The slider plays the song at 50 to 150 % of its tempo for practising; the song itself keeps its tempo.
- Added a menu `Hi-Hat/Ride` to the notation window. It sets the accents of hi-hat and ride in all patterns: loud on the downbeats, loud on the upbeats, or all hits even. Ghost notes stay, and `Ctrl+Z` takes the change back.
- Added a `Video` button to the notation window. It writes the notation with the running cursor and the sound of the song as an `.mp4` (1280×720, AAC sound) into the export folder, for phones and messengers. Scripts can use `notation_video`.
- Changed the number of patterns per song from 24 to 96. The pattern buttons come in rows of 24; a song with more than 24 patterns gets a second, third or fourth row, and the window grows with them. Breaking: versions before 2.0.0 show only the first 24 patterns of such a song.

## 1.8.4 (2026-12-23)

- Changed the sysimage: it contains the packages only and no longer DrumMachine itself, so it stays valid after an update of DrumMachine. Since 1.8.0 every update asked for a rebuild, which can take more than 25 minutes on Windows. After an update Julia compiles DrumMachine once at the start, as it does without the image. `julia tools/build_sysimage.jl --full` still builds an image with DrumMachine in it.
- Changed the build question of the icon start: a "no" is remembered, the program then starts without the sysimage and does not ask at every start. `--build` of the start script builds it later.
- Changed the texts about the build time to 5 to more than 30 minutes.

## 1.8.3 (2026-12-23)

- Added a progress display to the sysimage build: the terminal and the window of the icon start show the step (1 to 3) and the time the build runs. From the second build on the window has a bar measured by the time the last build took on this computer.
- Changed the texts about the build time from "a few minutes" to 5 to 30 minutes, depending on the computer.

## 1.8.2 (2026-12-23)

- Changed the audio output on Windows: WASAPI instead of MME, with MME as a fallback if the device cannot be opened. The new menu *Treiber* in the window *Audio …* puts one of the two first (saved as `audio_api`) and switches at once, so you can compare them while a song plays. An output that only the other driver has gives way to the default output. The window shows which one is open.
- Changed the audio thread on Windows: it always runs with the priority "time critical". *Hohe Priorität* raises the whole program in addition.
- Added a report of audio dropouts: when the sound card got its audio too late while something plays, the status line says so, with the times that show where it was lost. The log gets the same and a summary of every played passage with load and level.
- Added the buttons *Log kopieren* and *Log öffnen* to the info window: the first copies the last 400 lines of the log to the clipboard, the second opens the log file in the editor.
- Changed the default audio buffer on Windows from 80 to 150 ms.

## 1.8.1 (2026-12-22)

- Added the audio buffer and high priority to the window *Audio …*: *Puffer* from 20 to 500 ms and the switch *Hohe Priorität*. Both are saved and apply at once, a playing song goes on after a short gap. Until now this needed `audio_latency` in the settings file and a start with `--prio`. If it crackles, e.g. on Windows, try 150 ms and high priority.

## 1.8.0 (2026-12-22)

- Changed the audio output on Windows: with *Standard (System)* DrumMachine now follows when you choose other speakers in Windows or plug in headphones. A playing song goes on there after a short gap.
- Changed the windows on Windows: title bar and border are black with white title text, whatever colours are set in Windows.
- Added the button *Changelog* to the info window: the changes of the last 18 versions, one page per version.
- Changed the start: DrumMachine runs only once. A second start shows a notice and ends, however it was started.
- Changed the desktop icon: while the program loads, a small window says so; it closes when the main window is there. In a git checkout the icon now starts with the sysimage and asks in a window whether to build it when it is missing or outdated. Click *Info* → *Desktop-Symbol anlegen* once more to get this for an existing icon.
- Changed *Info* → *Update* in a git checkout: it runs `git pull` and shows the new version instead of only telling you to do so. Local changes are never overwritten.
- Fixed the error "Audio-Thread beendet" when the output disappears, e.g. a monitor with speakers is switched off or headphones are unplugged: the sound is opened again on another output within about a second.
- Added dots in the terminal while the program loads. Started without a current sysimage after an update, it says that DrumMachine is compiled again once, which takes one to two minutes.
- Changed the sysimage: it now contains DrumMachine itself, so loading takes about 0.9 s instead of 1.4 s and nothing is compiled at the start. After an update of DrumMachine `start_drum.sh` and `start_drum.bat` offer to build the image again (about 6 minutes); if you decline, the program starts without the image. The image grows from 1.0 to about 1.5 GB. An image built before 1.8.0 has to be built again once.

## 1.7.3 (2026-12-22)

- Added `start_drum.bat` for Windows: starts with the sysimage, builds it on request, same options as `start_drum.sh`.

## 1.7.2 (2026-12-22)

- Added the button *Kits …* next to the kit menu: a window with every downloadable kit, its size, a progress bar and a button to download and build it, or to build it again.
- Added the button *Audio …*: choose the sound card output, saved as `audio_device`. *Neu suchen* reads the devices again, so headphones or a mixer plugged in later can be used without a restart.
- Added *Update* and *Desktop-Symbol anlegen* to the info window. The icon starts DrumMachine from the desktop and the program menu on Linux and Windows.
- Fixed the DrumGizmo kits (DRSKit, MuldjordKit, Aasimonster, ShittyKit, Sommerhack, Crocell mixes) not building on Windows.
- Changed the message for a MIDI output like "Microsoft GS Wavetable Synth" on Windows: it says that this output sounds through the Windows default device.

## 1.7.1 (2026-12-21)

- Changed the license of the code from MIT to AGPL-3.0. Versions up to 1.7.0 remain under MIT.

## 1.7.0 (2026-12-19)

- Added a pitch slider next to each track's volume: tunes the instrument from −12 to +12 semitones, saved with the song and used in the WAV export.
- Changed the start: the main window is built in about 0.5 s instead of 1.4 s, the other windows open faster as well.
- Fixed many ALSA error messages in the terminal after an update. `DRUMMACHINE_ALSA_DEBUG=1` shows them again.

## 1.6.2 (2026-12-19)

- Added import of musicca.com drum machine links: copy the link, press Ctrl+V, and the groove becomes a new song.
- Fixed the kit menu and the MIDI menus opening upwards with a short list when many kits are installed. They now open downwards.

## 1.6.1 (2026-12-18)

- Fixed the online documentation, which was not built for 1.6.0.

## 1.6.0 (2026-12-18)

- Added conditions per note (*Bedingung*): a note plays with a probability from 10 to 90 % or only in pass n of m, e.g. every 4th time. Saved in the song as `cond`.
- Added undo and redo in the pattern editor (Ctrl+Z, Ctrl+Y).
- Added menu *Bearbeiten …*: copy and paste a pattern (Ctrl+C, Ctrl+V, also into another song), double it to two bars, shift it by one step, clear it.
- Added 5 variations that make a new pattern from the current one: ghost notes, bass drum, open hi-hat at the end, crash on 1, half the hi-hat.
- Changed the loop export: with *Human* or conditions the loop has at least 8 bars, so the same deviations do not come back every bar.

## 1.5.3 (2026-11-30)

- Added *Song-Ordner …* and *Export-Ordner …* to choose the folder for songs and for WAV and MIDI exports (`song_dir`, `export_dir`).
- Added button *STOPP* that exits the program without asking. `quit_confirm = true` in `settings.toml` asks for a second click.

## 1.5.2 (2026-11-30)

- Added presets *Funk: James-Brown-Stil* and *Funk: James-Brown-Stil (offene Hi-Hat)*, 58 presets.

## 1.5.1 (2026-11-28)

- Changed *Human*: up to 200 % (each hit up to ±20 ms and ±6 dB off).
- Changed *Feel*: up to 40 ms earlier or later.

## 1.5.0 (2026-11-28)

- Changed *Human*: the timing drifts slowly like a drummer instead of jumping from hit to hit, hits on the same step stay together, hi-hat and ride play the beats louder, ghost notes vary more than accents.
- Changed: louder and softer hits also change the sound, not only the volume. The kit picks a recording played about as loud.
- Added *Feel* per track (track effects): every hit of the track up to 20 ms earlier or later, e.g. a laid-back snare.
- Changed `PLATFORMS.md`: DrumMachine runs on Windows too. MIDI is not tested there yet.

## 1.4.0 (2026-11-28)

- Added a second entry per device in the menu *Ausgang*: *· nur Clock* sends only the tempo to the module, the pattern plays from the computer. Your own playing and the pattern then have different sounds.
- Added field *Kit*: picks the kit of the module by number (1 to 128). The MIDI export writes it into the file too.
- Added a page with the settings on the Roland TD-27 (*Docs*, `docs/td27.md`). For the click of the module, Clock Source has to be USB MIDI.

## 1.3.0 (2026-11-20)

- Added: *Play* can send your pattern or song to the e-drum module instead of the computer speakers (menu *Ausgang*). You hear it in the headphones of the module and play along.
- Added slider *Pegel* to make that playback quieter than your own playing.
- Added: the click of the module follows the tempo of DrumMachine (TD-27: set Sync Mode to EXTERNAL).

## 1.2.0 (2026-11-20)

- Changed *● Aufnahme*: records what you play into a new song, bar by bar. Tempo, grid, time signature and length are set in a window, the take ends when you stop playing.
- Added *Einmessen*: you play a short groove along and DrumMachine sets loud and soft for each pad and the timing.
- Added a second tom track, 12 tracks.
- Added *Human*: small differences in loudness and timing, so a groove sounds less mechanical.
- Added a log file for bug reports, its path is in the *Info* window.
- Added a setting for your own song folder.
- Changed: an open window comes to the front when its button is pressed again.
- Fixed uneven loudness in kits with many recordings.
- Fixed the beat display of the metronome window.

## 1.1.0 (2026-11-19)

- Added recording from an e-drum kit by USB, made for the Roland TD-27 (*● Aufnahme*, menu *MIDI*).
- Added *Mithören*: your hits also play the sound of the chosen kit.
- Added MIDI export, e.g. for a DAW or MuseScore.
- Added MIDI files in the setup player, played by the drum module.
- Changed the *Docs* window: one button per document, long sections split into pages.
- Fixed ornaments on the first and last step in exports, the echo effect and restarting the audio after a device error.
- Fixed about 30 smaller errors.

## 1.0.0 (2026-11-18)

First version in the Julia registry.

- Added the metronome window with time signatures, subdivisions, accents and tempo trainer.
- Added the setup player for the stage: songs and WAV files in order with pauses and countdown beeps, and a setup editor.
- Added ornaments per note: double stroke, buzz roll, flam, drag.
- Added an own tempo per pattern, up to 24 patterns per song, 32nd grid and tempos up to 400 BPM.
- Added nine free kits, downloaded when chosen in the kit menu.
- Added the import of grooves from browser drum machines.
- Added track volume in dB and L⇄R per track.
- Added presets for drum and bass, jungle, marches and more.
- Added: the last session is restored at start.

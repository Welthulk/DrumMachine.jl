# GLMakie GUI: step grid, transport, patterns/chain, save/load, WAV export.

using GLMakie

const SONG_DIR = normpath(joinpath(@__DIR__, "..", "songs"))     # example songs shipped with the package

"""
Folder from environment variable `env`, else from settings key `key`, else `default()`; created if
missing. A set folder that cannot be created (unplugged drive, no permission) falls back to the default.
"""
function setting_dir(env::AbstractString, key::AbstractString, default)
    d = get(ENV, env, "")
    isempty(d) && (d = string(get(load_settings(), key, "")))
    if !isempty(d)
        d = abspath(expanduser(d))
        try
            mkpath(d)
            return d
        catch e
            @warn "Folder not usable, using the default" key path = d exception = e
        end
    end
    d = default()
    mkpath(d)
    return d
end

"""
Folder for the user's songs: the package's `songs/` in a writable checkout (git clone,
`Pkg.develop`), otherwise (package installed with Pkg) `~/.local/share/DrumMachine/songs`.
`song_dir` in the settings file overrides it, `DRUMMACHINE_SONG_DIR` overrides both.
"""
song_dir() = setting_dir("DRUMMACHINE_SONG_DIR", "song_dir",
                         () -> songs_writable(SONG_DIR) ? SONG_DIR : joinpath(data_dir(), "songs"))

"""
Folder for WAV and MIDI exports: `export_dir` in the settings file, `DRUMMACHINE_EXPORT_DIR`
overrides it; without either the song folder ([`song_dir`](@ref)).
"""
export_dir() = setting_dir("DRUMMACHINE_EXPORT_DIR", "export_dir", song_dir)

"""
True if the package's song folder `dir` may hold the user's songs: it is writable, not inside a
depot's `packages/` folder and its shipped `.toml` files are writable. Pkg leaves the folders of an
installed package writable but makes the files read-only, and replaces the folder on an update.
"""
function songs_writable(dir)
    d = abspath(dir)
    any(p -> startswith(d, joinpath(abspath(p), "packages") * Base.Filesystem.path_separator), DEPOT_PATH) &&
        return false
    dir_writable(d) || return false
    return all(f -> !endswith(f, ".toml") || iswritable(joinpath(d, f)), readdir(d))
end

"True if files can be created in `dir`."
function dir_writable(dir)
    isdir(dir) || return false
    probe = joinpath(dir, ".write_test_$(getpid())")
    try
        touch(probe); rm(probe)
        return true
    catch
        return false
    end
end

"Path of song `name`: the user's folder first, then the example songs."
function song_file(name::AbstractString)
    for d in unique([song_dir(), SONG_DIR])
        f = joinpath(d, name * ".toml")
        isfile(f) && return f
    end
    return joinpath(song_dir(), name * ".toml")
end

# Color palette (dark)
const C_BG      = Makie.to_color("#121418")     # window background
const C_PANEL   = Makie.to_color("#1b1e24")     # panels
const C_LINE    = Makie.to_color("#2c313a")     # panel borders, separators
const C_TEXT    = Makie.to_color("#e3e6eb")
const C_TEXT2   = Makie.to_color("#8c94a0")     # secondary text
const C_DIM     = Makie.to_color("#4a505b")     # inactive labels
const C_OFF_A   = Makie.to_color("#2b3038")     # step off, beat 1/3/…
const C_OFF_B   = Makie.to_color("#23272e")     # step off, beat 2/4/…
const C_HEAD    = Makie.to_color("#33547c")     # playhead on an empty step
const C_LEVEL   = (Makie.to_color("#8a5126"), Makie.to_color("#e8771e"), Makie.to_color("#ffb763"))
const C_LEVEL_H = (Makie.to_color("#b06a33"), Makie.to_color("#ff9640"), Makie.to_color("#ffd59e"))
const C_BTN     = Makie.to_color("#272b33")
const C_BTN_H   = Makie.to_color("#323843")
const C_BTN_A   = Makie.to_color("#3d4450")
const C_INPUT   = Makie.to_color("#16191e")
const C_ACTIVE  = Makie.to_color("#e8771e")
const C_ACT_DIM = Makie.to_color("#9c5418")
const C_MUTE    = Makie.to_color("#c9483f")
const C_SOLO    = Makie.to_color("#d4ad2a")

const DM_THEME = Theme(
    fontsize = 14, textcolor = C_TEXT, backgroundcolor = C_BG,
    Label = (color = C_TEXT,),
    Button = (buttoncolor = C_BTN, buttoncolor_hover = C_BTN_H, buttoncolor_active = C_BTN_A,
              labelcolor = C_TEXT, labelcolor_hover = C_TEXT, labelcolor_active = C_TEXT,
              strokewidth = 0, cornerradius = 6),
    Slider = (color_active = C_ACTIVE, color_active_dimmed = C_ACT_DIM, color_inactive = C_OFF_A),
    Toggle = (framecolor_inactive = C_OFF_A, framecolor_active = C_ACTIVE, buttoncolor = C_TEXT),
    Menu = (cell_color_inactive_even = C_BTN, cell_color_inactive_odd = C_BTN, cell_color_hover = C_BTN_H,
            cell_color_active = C_ACT_DIM, selection_cell_color_inactive = C_BTN, textcolor = C_TEXT,
            dropdown_arrow_color = C_TEXT2),
    Textbox = (boxcolor = C_INPUT, boxcolor_hover = C_INPUT, boxcolor_focused = C_INPUT,
               bordercolor = C_LINE, bordercolor_hover = C_DIM, bordercolor_focused = C_ACTIVE,
               textcolor = C_TEXT, textcolor_placeholder = C_DIM, cursorcolor = C_ACTIVE),
)

"Sets a toggle only if its value changes (otherwise the display flips)."
set_toggle!(t, v::Bool) = (t.active[] == v || (t.active[] = v); t)

"Background panel for one row of the main layout."
panel!(pos) = Box(pos, color = C_PANEL, strokecolor = C_LINE, strokewidth = 1, cornerradius = 10,
                  tellwidth = false, tellheight = false)

const HELP_TEXT = """
EINGABE
  Linksklick            Schlag an / aus
  Rechtsklick           Ghost  →  normal  →  Akzent
  L⇄R (pro Spur)        Instrument links/rechts spiegeln (Wiedergabe und WAV); zusammen mit
                        dem globalen L ⇄ R lässt sich jedes Instrument auf seine Seite legen
  Spur-Regler           Lautstärke der Spur in dB, ganz links = aus, bis +12 dB. Sehr laute
                        Spuren drückt der Limiter am Ende: dann lieber die anderen leiser
  Tonhöhe (daneben)     Stimmung der Spur in Halbtönen, −12 bis +12, wird im Song gespeichert
  Verzierung            Auswahl unter dem Pattern: Linksklick setzt sie auf den Schlag,
                        nochmal = entfernen. 2 Doppelschlag (zwei 32tel), z Buzz-Roll,
                        f Flam, r Drag (zwei Vorschläge). 5-Stroke-Roll im 16tel-Raster:
                        2 auf „3+“ und „a“, Akzent auf „4“. l (linke Hand): in Taiko-
                        Stücken kon statt don, in der Partitur und als Nuance im Klang
  Bedingung             Auswahl daneben: Linksklick = Schlag spielt nur mit x % Wahrscheinlichkeit
                        oder im n. von m Durchläufen (4:4 = jedes 4. Mal), nochmal = immer
  Verzierungen (rechts) Abstände von Flam, Drag und Buzz in ms und Lautstärke der Vorschläge,
                        gelten für den ganzen Song und werden mit ihm gespeichert
  Spurname              Vorhören      M / S   Stumm / Solo (gilt auch für den Export)
  Spur-Effekte          Spurname anklicken: Feel (Spur früher oder später, ±40 ms), EQ und
                        Chorus / Flanger für diese Spur, wird im Song gespeichert

TRANSPORT
  Leertaste             Play / Stop
  Modus Pattern         spielt das angezeigte Pattern in Schleife
  Modus Song            spielt die Kette in Schleife, das Raster zeigt das laufende Pattern
  Einzähler             Klick-Takt(e) vor dem Start
  BPM                   Regler oder Zahl eintippen (30–400)
  GC-Pause              hält die Speicherbereinigung von Julia (Garbage Collection, GC)
                        beim Abspielen bis zu x min an, gegen Knackser bei schnellen Tempi;
                        läuft bei Stop, nach Ablauf der Zeit oder unter 1 GB freiem Speicher
                        wieder (beim Ablauf mitten im Spielen ist ein Knackser möglich)
  ● Aufnahme            Fenster: Tempo, Raster, Takt, Start; Klick läuft, ab dem ersten Schlag
                        wird Takt für Takt in einen neuen Song aufgenommen, 8 s Pause beenden.
                        MIDI = Eingang (z. B. TD-27 per USB), ↻ sucht neu, Mithören spielt den
                        Kit-Klang mit (Docs → MIDI)
  Ausgang, Pegel        MIDI-Ausgang: Play schickt Pattern oder Song in Schleife ans Modul
                        (Kanal 10, Noten wie TD-27), der Kit-Klang schweigt. Dazu MIDI-Clock:
                        der Klick des Moduls folgt dem Tempo (TD-27: Docs → TD-27 settings).
                        „· nur Clock“: nur das Tempo geht raus, das Pattern spielt der Kit-Klang.
                        Kit = Kit-Nr. des Moduls (Program Change, auch im MIDI-Export).
                        Pegel = Anschlagstärke der gesendeten Noten (10–100 %)
  Einmessen             lädt und spielt das Pattern „Einmessen“, Fenster zeigt die Messung;
                        8 Takte einspielen, dann laut und leise wie notiert spielen; 6 s Pause
                        beenden; Ergebnisfenster: Grenzen pro Spur und Timing übernehmen

RASTER & SWING
  Raster                16tel, 8tel-Triolen, 16tel-Triolen, 8tel oder 32tel
  Swing                 Lage der Off-Beat-Note: 50 % gerade, 67 % Triole, 75 % punktiert, bis 80 %
  Auto / 8tel / 16tel   worauf im geraden Raster geswingt wird
  Human                 0 % exakt; bei 100 % bis ±3 dB und ±10 ms pro Schlag, bei 200 % doppelt;
                        das Timing wandert langsam, HiHat und Ride betonen die Zählzeiten

PATTERNS & KETTE
  1 … 96                Pattern bearbeiten   + Kopie / + Leer / Löschen
  Bearbeiten …          Strg+Z / Strg+Y rückgängig / wiederholen, Strg+C / Strg+V Pattern kopieren /
                        einfügen (auch in andere Songs), verdoppeln, verschieben; „Neu: …“ = Variation
  + Fill                neues Pattern: Groove mit Fill am Ende, nochmal klicken = anderer Fill
  Steps                 Länge des Patterns (z. B. 12 für 3/4, 20 für 5/4)
  Tempo                 eigenes Tempo nur für das gewählte Pattern (30–400), „Song“ oder
                        leer = Song-Tempo; der BPM-Regler oben ändert nur das Song-Tempo
  Swing                 eigener Swing nur für das gewählte Pattern (50–80 %, 50 = gerade),
                        „Song“ oder leer = Swing-Regler oben
  Kette                 Reihenfolge für Song-Modus und Export, z. B. „1x3 2“ = 1 1 1 2

NOTEN, WAV-EDITOR, METRONOM, PLAYER & DOCS
  Noten                 der Song als Schlagzeugnoten (eigenes Fenster), die Marke läuft mit;
                        Klick auf einen Takt: Pattern im Raster, Play im Song-Modus startet dort;
                        eigener Play-Knopf, Tempo 50–150 % zum Üben (der Song behält sein Tempo),
                        Betonung von Hi-Hat und Ride: Downbeat, Upbeat oder gleich laut;
                        Schlagzeug / Taiko: Taiko macht den Song zum Taiko-Stück, die Spuren
                        heißen O-Daiko, Shime, Kane …, die Partitur hat eine Zeile pro Trommel;
                        Video: Noten mit laufender Marke und Ton als .mp4 in den Export-Ordner;
                        MusicXML: die Noten als .musicxml für MuseScore und andere Notenprogramme;
                        Drucken: die Noten als PDF (A4, mehrere Seiten), geöffnet zum Drucken
  WAV-Editor            exportierte WAVs schneiden, Fades, Effekte, Einzähler (eigenes Fenster)
  Docs                  Dokumentation: Song-Dateiformat, Noten, WAV-Editor, Metronom, Player, MIDI
  Metronom              Klick mit Taktart, Unterteilung, Betonung, Klang, Lücken- und Tempo-Trainer
  Player, Setup-Editor  Setup-Player für die Bühne: Songs, WAVs und MIDI-Dateien der Reihe nach
                        abspielen, Auto mit Pausen und Countdown-Beeps oder Manuell per Klick,
                        eigener Master (Lautstärke, EQ, Hall), MIDI-Ausgang für MIDI-Dateien;
                        allein: ./start_drum.sh --player
  STOPP                 beendet das Programm sofort (quit_confirm = true: erst nach zweitem Klick)

DATEI
  Neu / Duplizieren     neuer Groove bzw. Kopie, das Original bleibt erhalten
  Speichern             <Name>.toml im Song-Ordner – vorhandene Dateien erst nach zweitem Klick
  Bearbeiten            an: „Speichern“ überschreibt die geladene Datei ohne Rückfrage
  Preset / Song laden   Groove-Bibliothek bzw. eigene Songs; zweimal Rechtsklick auf einen
                        eigenen Song löscht ihn (er bleibt im Unterordner „deleted“)
  Datei öffnen …        Song (.toml) aus einem beliebigen Verzeichnis laden
  Import …              Noten aus MusicXML (.musicxml, .mxl; MuseScore und andere Notenprogramme),
                        Taiko-Stücke als getippte Silben (.txt, „Don doko Don ka“)
                        oder Drum-JSON aus Browser-Drum-Machines als Songs übernehmen, mehrere
                        Dateien auf einmal; Strg+V importiert aus der Zwischenablage, auch einen
                        musicca-Link
  Song-Ordner …         Ordner für eigene Songs wählen
  Export-Ordner …       Ordner für WAV und MIDI wählen (sonst der Song-Ordner)

EXPORT
  Wiederholungen        wie oft die Kette hintereinander geschrieben wird
  Einzähler, Klick      Takte vorweg bzw. Metronom auf jedem Schlag
  Stereo | Mono         wirkt auf Wiedergabe und WAV
  L ⇄ R                 linken und rechten Kanal tauschen (Wiedergabe und WAV)
  Loop                  nahtlose Schleife ohne Einzähler, Datei „<Name> Loop.wav“;
                        am TD-27: SONG → [F2] SETUP → Loop Type = LOOP
  WAV exportieren       <Name>.wav im Export-Ordner, 44,1 kHz, 16 Bit
  MIDI                  <Name>.mid (DAW, MuseScore), Kanal 10, Noten wie TD-27, mit Kit

START (im Terminal, Optionen kombinierbar)
  ./start_drum.sh       Hauptfenster, mit Sysimage für schnellen Start
  --player              nur der Setup-Player (Bühne), mit --prio
  --prio                hohe Priorität: nice -15, Audio-Thread in Echtzeit (70), kein Wert
                        nötig; einmalig: sudo groupadd -f pipewire &&
                        sudo usermod -aG pipewire \$USER, dann neu anmelden
  --no-image / --build  ohne Sysimage starten / Sysimage neu bauen
  --help                alle Optionen
  Knackt es: GC-Pause; im Fenster „Audio …“ größerer Puffer und hohe Priorität
"""

# English quick help (labels as shown in the English GUI).
const HELP_TEXT_EN = """
INPUT
  Left click            note on / off
  Right click           ghost  →  normal  →  accent
  L⇄R (per track)       mirror the instrument left/right (playback and WAV); together with the
                        global L ⇄ R every instrument can be put on its own side
  Track slider          track volume in dB, far left = off, up to +12 dB. The limiter at the
                        end holds back very loud tracks: then turn the others down instead
  Pitch (next to it)    tuning of the track in semitones, −12 to +12, saved with the song
  Ornament              choice below the pattern: left click puts it on the note, again =
                        remove. 2 double stroke (two 32nds), z buzz roll, f flam,
                        r drag (two grace notes). 5-stroke roll in the 16th grid:
                        2 on “3+” and “a”, accent on “4”. l (left hand): in taiko pieces
                        kon instead of don, in the score and as a nuance in the sound
  Condition             choice next to it: left click = the note plays only with x % probability
                        or in pass n of m (4:4 = every 4th time), again = always
  Ornaments (right)     distances of flam, drag and buzz in ms and volume of the grace notes,
                        apply to the whole song and are saved with it
  Track name            preview      M / S   mute / solo (also applies to the export)
  Track effects         click a track name: Feel (track earlier or later, ±40 ms), EQ and
                        chorus / flanger for this track, saved with the song

TRANSPORT
  Space                 play / stop
  Mode: Pattern         loops the pattern shown in the grid
  Mode: Song            loops the chain, the grid follows the playing pattern
  Count-in              count-in bar(s) before playback starts
  BPM                   slider, or type a number (30–400)
  GC pause              holds Julia's garbage collection (GC) during playback for up to
                        x min, against crackles at fast tempos; resumes on stop, when the
                        time is up or below 1 GB of free memory (if the time runs out while
                        playing, a single crackle is possible)
  ● Record              window: tempo, grid, bar, Start; a click plays, from the first hit on
                        every bar is recorded into a new song, a pause of 8 s ends it. MIDI =
                        input (e.g. TD-27 by USB), ↻ searches again, Monitor plays the kit
                        sound too (Docs → MIDI)
  Output, Level         MIDI output: Play sends pattern or song in a loop to the module
                        (channel 10, TD-27 notes), the kit is silent. Also MIDI clock: the
                        module's click follows the tempo (TD-27: Docs → TD-27 settings).
                        "· clock only": only the tempo is sent, the kit sound plays the pattern.
                        Kit = kit number of the module (program change, also in the MIDI export).
                        Level = velocity of the notes sent (10–100 %)
  Calibrate             loads and plays the pattern "Einmessen", a window shows the take;
                        8 bars warm-up, then play loud and soft as written; a 6 s pause ends
                        it; result window: apply thresholds per track and timing

GRID & SWING
  Grid                  16ths, 8th triplets, 16th triplets, 8ths or 32nds
  Swing                 position of the off-beat: 50 % straight, 67 % triplet, 75 % dotted, up to 80 %
  Auto / 8ths / 16ths   which subdivision swings in a straight grid
  Human                 0 % exact; at 100 % up to ±3 dB and ±10 ms per hit, at 200 % twice;
                        the timing drifts slowly, hi-hat and ride accent the beats

PATTERNS & CHAIN
  1 … 96                edit pattern   + Copy / + Empty / Delete: new copy, new empty, delete
  Edit …                Ctrl+Z / Ctrl+Y undo / redo, Ctrl+C / Ctrl+V copy / paste the pattern
                        (also into another song), double, shift, clear; “New: …” = variation
  + Fill                new pattern: groove with a fill at the end, click again = other fill
  Steps                 pattern length (e.g. 12 for 3/4, 20 for 5/4)
  Tempo                 own tempo for the selected pattern only (30–400), “Song” or
                        empty = song tempo; the BPM slider at the top changes the song tempo
  Swing                 own swing for the selected pattern only (50–80 %, 50 = straight),
                        “Song” or empty = swing slider at the top
  Chain                 order for song mode and export, e.g. “1x3 2” = 1 1 1 2

NOTATION, WAV EDITOR, METRONOME, PLAYER & DOCS
  Notation              the song as drum notation (own window), the cursor follows the playback;
                        click on a bar: its pattern in the grid, Play in song mode starts there;
                        own Play button, tempo 50–150 % for practising (the song keeps its tempo),
                        accents of hi-hat and ride: downbeat, upbeat or even;
                        Drum kit / Taiko: Taiko makes the song a taiko piece, the tracks are
                        called O-Daiko, Shime, Kane …, the score has one line per drum;
                        Video: the notation with running cursor and sound as .mp4 in the export folder;
                        MusicXML: the notation as .musicxml for MuseScore and other notation programs;
                        Print: the notation as a PDF (A4, in pages), opened for printing
  WAV Editor            cut exported WAVs, fades, effects, count-in (own window)
  Docs                  documentation: song file format, notation, WAV editor, metronome, player, MIDI
  Metronome             click with time signature, subdivision, accents, sound, gap and tempo trainer
  Player, Setup editor  setup player for the stage: songs, WAVs and MIDI files in order, auto
                        with pauses and countdown beeps or manual by click, own master (volume,
                        EQ, reverb), MIDI output for MIDI files; alone: ./start_drum.sh --player
  QUIT                  exits the program at once (quit_confirm = true: only after a second click)

FILE
  New / Duplicate       new groove or copy, the original stays untouched
  Save                  <name>.toml in the song folder, existing files only after a second click
  Edit                  on: “Save” overwrites the loaded file without asking
  Load preset / song    groove library or your own songs; two right clicks on one of your
                        songs delete it (it stays in the subfolder “deleted”)
  Open file …           load a song (.toml) from any folder
  Import …              take over scores in MusicXML (.musicxml, .mxl; MuseScore and other notation
                        programs), taiko pieces typed as syllables (.txt, "Don doko Don ka")
                        or compositions from browser drum machines (Drum-JSON) as songs,
                        several files at once; Ctrl+V imports from the clipboard, also a link
                        of the musicca drum machine
  Song folder …         choose the folder for your songs
  Export folder …       choose the folder for WAV and MIDI (otherwise the song folder)

EXPORT
  Repeats               how many times the chain is written
  Count-in, Click       count-in bars and metronome on every beat
  Stereo | Mono         applies to playback and WAV
  L ⇄ R                 swap left and right channel (playback and WAV)
  Loop                  seamless loop without count-in, file “<name> Loop.wav”;
                        on the TD-27: SONG → [F2] SETUP → Loop Type = LOOP
  Export WAV            <name>.wav in the export folder, 44.1 kHz, 16 bit
  MIDI                  <name>.mid (DAW, MuseScore), channel 10, TD-27 notes, with kit

START (in the terminal, options can be combined)
  ./start_drum.sh       main window, with sysimage for a fast start
  --player              only the setup player (stage), with --prio
  --prio                high priority: nice -15, realtime audio thread (70), no value
                        needed; once: sudo groupadd -f pipewire &&
                        sudo usermod -aG pipewire \$USER, then log in again
  --no-image / --build  start without sysimage / rebuild the sysimage
  --help                all options
  If it crackles: GC pause; in the window "Audio …" a larger buffer and high priority
"""

"""
    last_change_date(dir) -> String

Date of the last change as "YYYY-MM-DD": the last commit when running from a git checkout,
otherwise the newest date in CHANGELOG.md (installed package). `""` if neither is found.
"""
function last_change_date(dir::AbstractString = normpath(joinpath(@__DIR__, "..")))
    if isdir(joinpath(dir, ".git")) && Sys.which("git") !== nothing
        d = try readchomp(pipeline(`git -C $dir log -1 --format=%cs`; stderr = devnull)) catch; "" end
        occursin(r"^\d{4}-\d\d-\d\d$", d) && return d
    end
    f = joinpath(dir, "CHANGELOG.md")
    isfile(f) || return ""
    m = match(r"^## .*?(\d{4}-\d\d-\d\d)"m, read(f, String))
    return m === nothing ? "" : String(m[1])
end

"Path with the home folder shortened to ~."
home_path(p::AbstractString) = startswith(p, homedir()) ? "~" * p[length(homedir())+1:end] : p

"Text of the info window (German / English)."
function info_text(lang::Symbol = LANG[]; date::AbstractString = last_change_date())
    v = "DrumMachine.jl  " * app_version()
    lang == :en ? """
$v
Author: welthulk           Last change: $date

Step sequencer for drum practice: enter grooves, preview them, export WAV or MIDI.
With metronome, WAV editor and Drum-JSON import.

Code: AGPL-3.0             $(REPO_URL)
Log (attach to bug reports): $(home_path(log_path()))

KITS
  BlackPearl         AVL Drumkits (bandshed.net)                        CC BY-SA 3.0
  CrocellKit         DrumGizmo, stereo mix by Henry Järvinen            CC BY 4.0
  VirtuosityDrums    Versilian Studios / Karoryfer                      CC0
  RedZeppelin, BlondeBop, BlondeBopHotRods, BuskmansHoliday
                     AVL Drumkits (bandshed.net)                        CC BY-SA 3.0
  DRSKit, MuldjordKit, Aasimonster, ShittyKit, Sommerhack
                     DrumGizmo (drumgizmo.org), stereo mix by us        CC BY 4.0
  CrocellClose/Studio/Room/Vintage/LoFi
                     CrocellKit (DrumGizmo), own mixes of the mics      CC BY 4.0
  Taiko              S. Christian Collins, Subaqueous; VCSL (CC0)       CC BY-SA 4.0
  Taiko 2            own recordings; drums of the kit Taiko             CC BY-SA 4.0
  808 / 909, Taiko (Synth)   synthesized

GREETINGS
  Greetings to OneMotion (onemotion.com/drum-machine), a fine drum machine
  in the browser. Compositions saved there (JSON) can be taken over here
  with "Import …".
  DrumMachine.jl is an independent project and not affiliated with OneMotion.

  Thanks to the Julia and Makie communities
  (GLMakie, PortAudio.jl, WAV.jl, JSON.jl).
""" : """
$v
Autor: welthulk            Letzte Änderung: $date

Step-Sequencer zum Schlagzeug-Üben: Grooves eintragen, vorhören, als WAV oder MIDI exportieren.
Mit Metronom, WAV-Editor und Drum-JSON-Import.

Code: AGPL-3.0             $(REPO_URL)
Log (für Fehlermeldungen):  $(home_path(log_path()))

KITS
  BlackPearl         AVL Drumkits (bandshed.net)                        CC BY-SA 3.0
  CrocellKit         DrumGizmo, Stereo-Mix von Henry Järvinen           CC BY 4.0
  VirtuosityDrums    Versilian Studios / Karoryfer                      CC0
  RedZeppelin, BlondeBop, BlondeBopHotRods, BuskmansHoliday
                     AVL Drumkits (bandshed.net)                        CC BY-SA 3.0
  DRSKit, MuldjordKit, Aasimonster, ShittyKit, Sommerhack
                     DrumGizmo (drumgizmo.org), Stereo-Mix von uns      CC BY 4.0
  CrocellClose/Studio/Room/Vintage/LoFi
                     CrocellKit (DrumGizmo), eigene Mischungen          CC BY 4.0
  Taiko              S. Christian Collins, Subaqueous; VCSL (CC0)       CC BY-SA 4.0
  Taiko 2            eigene Aufnahmen; Trommeln des Kits Taiko          CC BY-SA 4.0
  808 / 909, Taiko (Synth)   synthetisiert

GRÜSSE
  Ein Gruß an OneMotion (onemotion.com/drum-machine), eine feine Drum-Machine
  im Browser. Dort gespeicherte Kompositionen (JSON) lassen sich hier über
  „Import …“ übernehmen.
  DrumMachine.jl ist ein unabhängiges Projekt und nicht mit OneMotion verbunden.

  Dank an die Julia- und Makie-Gemeinschaft
  (GLMakie, PortAudio.jl, WAV.jl, JSON.jl).
"""
end

"""
Figure of the info window: version, licenses, greetings; buttons for GitHub, changelog, update,
desktop icon and for copying the log. `screen`: the window once it is shown (its clipboard is used).
"""
info_figure(; screen = Ref{Any}(nothing)) = with_theme(DM_THEME) do
    f = Figure(size = (820, 600), figure_padding = 16)
    panel!(f[1, 1])
    Label(f[1, 1], info_text(); font = "DejaVu Sans Mono", fontsize = 13, justification = :left,
          halign = :left, valign = :top, color = C_TEXT, padding = (22, 22, 20, 20),
          tellwidth = false, tellheight = false)
    row = f[2, 1] = GridLayout(tellwidth = false, halign = :left)
    gh = Button(row[1, 1], label = "GitHub ↗")
    on(_ -> open_url(REPO_URL), gh.clicks)
    log = Button(row[1, 2], label = "Changelog")
    on(_ -> show_changelog(), log.clicks)
    upd = Button(row[1, 3], label = L("Update"))
    icon = Button(row[1, 4], label = L("Desktop-Symbol anlegen"))
    logcopy = Button(row[1, 5], label = L("Log kopieren"))
    logopen = Button(row[1, 6], label = L("Log öffnen"))
    msg = Label(row[2, 1:6], " ", color = C_TEXT2, halign = :left, justification = :left,     # own row: room for the buttons
                word_wrap = true, width = 760)
    busy = Ref(false)
    on(upd.clicks) do _
        busy[] && return
        busy[] = true
        msg.text[] = L("Suche Update … (kann einige Minuten dauern)")
        @async try
            msg.text[] = update_package()
        catch e
            msg.text[] = L("Update fehlgeschlagen: {1}", sprint(showerror, e))
        finally
            busy[] = false
        end
    end
    on(_ -> (msg.text[] = create_desktop_icon()), icon.clicks)
    on(_ -> (msg.text[] = copy_log(screen[])), logcopy.clicks)
    on(_ -> (msg.text[] = open_log()), logopen.clicks)
    f
end

"""
Copies the end of the log (see `log_tail`) to the clipboard and returns the status text. The
clipboard of window `screen` is read back: "copied" is only said when the text is really in it;
otherwise a program of the system is tried (see `set_clipboard_text`).
"""
function copy_log(screen; text::AbstractString = log_tail())
    isempty(text) && return L("Noch kein Log vorhanden: {1}", home_path(log_path()))
    n = count(==('\n'), text) + 1
    ok = screen === nothing ? set_clipboard_text(nothing, text) :
         (set_clipboard_text(screen, text) && clipboard_holds(screen, text)) || set_clipboard_text(nothing, text)
    logev("log copied"; lines = n, ok)
    return ok ? L("Log kopiert: die letzten {1} Zeilen, einfügen mit Strg+V (nur auf diesem Rechner). Datei: {2}", n, home_path(log_path())) :
                L("Zwischenablage nicht erreichbar. Das Log liegt hier: {1}", home_path(log_path()))
end

"Opens the log file in an editor (Windows: Notepad, else the system's program for it); returns the status text."
function open_log(path::AbstractString = log_path())
    isfile(path) || return L("Noch kein Log vorhanden: {1}", home_path(path))
    ok = if Sys.iswindows()
        try
            Base.run(`notepad $path`; wait = false); true
        catch
            false
        end
    else
        open_url(path)
    end
    return ok ? L("Log geöffnet: {1}", home_path(path)) : L("Das Log lässt sich nicht öffnen, es liegt hier: {1}", home_path(path))
end

"Opens the info window."
function show_info()
    ref = Ref{Any}(nothing)
    fig = info_figure(screen = ref)
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Info")), fig)
    ref[] = screen
    set_icon!(screen)
    return screen
end

"The quick help in two pages (it does not fit into one window): controls, then tools and start."
help_pages(lang::Symbol) = lang == :en ? split_help(HELP_TEXT_EN, "PATTERNS & CHAIN") : split_help(HELP_TEXT, "PATTERNS & KETTE")
function split_help(t::AbstractString, at::AbstractString)
    k = findfirst("\n" * at, t)
    return k === nothing ? (String(t), "") : (String(t[1:first(k)]), String(t[first(k)+1:end]))
end

"Figure with the quick help, switchable between German and English and between the two pages."
help_figure(lang::Symbol = LANG[]) = with_theme(DM_THEME) do
    f = Figure(size = (920, 900), figure_padding = 16)      # longest line ~100 chars, ≤ 50 lines per page
    bar = f[1, 1] = GridLayout(halign = :left, tellwidth = false)
    de = Button(bar[1, 1], label = "Deutsch", width = 90)
    en = Button(bar[1, 2], label = "English", width = 90)
    pg1 = Button(bar[1, 3], label = "1", width = 40)
    pg2 = Button(bar[1, 4], label = "2", width = 40)
    pagelab = Label(bar[1, 5], "", color = C_TEXT2, fontsize = 13, padding = (8, 0, 0, 0))
    Label(bar[1, 6], "DrumMachine.jl $(app_version())", color = C_TEXT2, fontsize = 12,
          padding = (14, 0, 0, 0))
    colgap!(bar, 6); colgap!(bar, 2, 20)
    panel!(f[2, 1])
    cur = Ref(lang); page = Ref(1)
    txt = Observable(help_pages(lang)[1])
    Label(f[2, 1], txt; font = "DejaVu Sans Mono", fontsize = 13, justification = :left,
          halign = :left, valign = :top, color = C_TEXT, padding = (22, 22, 20, 20),
          tellwidth = false, tellheight = false)
    function show!()
        l = cur[]; p = page[]
        txt[] = help_pages(l)[p]
        for (b, on_) in ((de, l == :de), (en, l == :en), (pg1, p == 1), (pg2, p == 2))
            b.buttoncolor[] = on_ ? C_ACTIVE : C_BTN; b.labelcolor[] = on_ ? C_BG : C_TEXT
        end
        pagelab.text[] = l == :en ? (p == 1 ? "Controls" : "Patterns, tools, file, export, start") :
                                    (p == 1 ? "Bedienung" : "Patterns, Werkzeuge, Datei, Export, Start")   # i18n-ok: page titles follow the language chosen in the help
    end
    show!()
    on(_ -> (cur[] = :de; show!()), de.clicks)
    on(_ -> (cur[] = :en; show!()), en.clicks)
    on(_ -> (page[] = 1; show!()), pg1.clicks)
    on(_ -> (page[] = 2; show!()), pg2.clicks)
    rowsize!(f.layout, 1, Fixed(36))
    f
end

"Opens a window with the quick help."
function show_help()
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Hilfe")), help_figure())
    set_icon!(screen)
    return screen
end

const REPO_URL = "https://github.com/Welthulk/DrumMachine.jl"
const ICON_DIR = normpath(joinpath(@__DIR__, "..", "assets", "icon"))

"Version from Project.toml, e.g. \"v0.6.1\"."
app_version() = "v" * string(something(pkgversion(@__MODULE__), v"0.0.0"))

"""
    single_start() -> Bool

The program runs only once. `true` if this process may open its window: run.jl has claimed the
start already, or no other DrumMachine is running and it is claimed now. Otherwise a notice window
says that it is running, and `false` is returned. Covers every start, also an icon made before
1.8.0 and `DrumMachine.run()` typed in the REPL (there after loading, run.jl answers at once).
"""
function single_start()
    DrumStart.claim_instance() && return true
    DrumStart.notice(L("DrumMachine läuft bereits oder wird gerade gestartet."))
    return false
end

"Set once the first window of the program is on screen; run.jl closes its loading window then."
const WINDOW_SHOWN = Base.Event()

"""
Sets the practice-pad icon (assets/icon) as the window icon (may have no effect on macOS/Wayland)
and, on Windows, the black window frame (`dark_frame!`). Called for every window of the program
once it is shown, so it also sets `WINDOW_SHOWN`.
"""
function set_icon!(screen)
    notify(WINDOW_SHOWN)
    dark_frame!(screen)
    try
        files = filter(endswith(".png"), readdir(ICON_DIR; join = true))
        isempty(files) && return
        GLMakie.GLFW.SetWindowIcon(screen.glscreen, map(GLMakie.Makie.load_icon, files))
    catch e
        @debug "Window icon not set" exception = e
    end
    return
end

"""
    dark_frame!(screen)

Windows: title bar and border of the window in black with white title text, whatever colours are
set in Windows (light theme, accent colour on title bars). Windows 11 takes the exact colours;
Windows 10 (from 1809) only knows the dark title bar. No effect on other systems.
"""
function dark_frame!(screen)
    @static if Sys.iswindows()
        try
            hwnd = GLMakie.GLFW.GetWin32Window(screen.glscreen)
            attr!(id, value) = ccall((:DwmSetWindowAttribute, "dwmapi"), Int32, (Ptr{Cvoid}, UInt32, Ref{UInt32}, UInt32),
                                     hwnd, UInt32(id), UInt32(value), UInt32(4))
            attr!(20, 1) == 0 || attr!(19, 1)       # DWMWA_USE_IMMERSIVE_DARK_MODE (19 before Windows 10 2004)
            attr!(34, 0x00000000)                   # DWMWA_BORDER_COLOR, 0x00bbggrr (Windows 11)
            attr!(35, 0x00000000)                   # DWMWA_CAPTION_COLOR
            attr!(36, 0x00ffffff)                   # DWMWA_TEXT_COLOR
            # Windows 10 paints the title bar anew only when the frame changes or the window is (de)activated
            ccall((:SetWindowPos, "user32"), Int32, (Ptr{Cvoid}, Ptr{Cvoid}, Int32, Int32, Int32, Int32, UInt32),
                  hwnd, C_NULL, 0, 0, 0, 0, UInt32(0x0037))   # NOSIZE | NOMOVE | NOZORDER | NOACTIVATE | FRAMECHANGED
            active = ccall((:GetForegroundWindow, "user32"), Ptr{Cvoid}, ()) == hwnd
            for a in (!active, active)              # WM_NCACTIVATE, ending with the real state
                ccall((:SendMessageW, "user32"), Int, (Ptr{Cvoid}, UInt32, UInt, Int), hwnd, UInt32(0x0086), UInt(a), 0)
            end
        catch e
            @debug "Window frame not set to black" exception = e
        end
    end
    return
end

"""
    raise_window!(screen) -> Bool

Brings an open window to the front: restores it when minimized, then gives it the focus (X11).
Wayland does not let a program take the focus; there the window asks for attention (taskbar)
and `false` is returned.
"""
function raise_window!(screen)
    try
        G = GLMakie.GLFW
        w = screen.glscreen
        G.GetWindowAttrib(w, G.ICONIFIED) != 0 && G.RestoreWindow(w)
        G.ShowWindow(w)
        if G.GetPlatform() == G.PLATFORM_WAYLAND
            G.RequestWindowAttention(w)
            return false
        end
        ccall((:glfwFocusWindow, GLMakie.GLFW.libglfw), Cvoid, (Ptr{Cvoid},), w.handle)
        return true
    catch e
        @debug "Window not raised" exception = e
        return false
    end
end

"Opens `url` in the default browser."
function open_url(url::AbstractString)
    cmd = Sys.isapple() ? `open $url` : Sys.iswindows() ? `cmd /c start "" $url` : `xdg-open $url`
    try
        Base.run(pipeline(cmd; stdout = devnull, stderr = devnull); wait = false)
        return true
    catch
        return false
    end
end

const RASTER_OPTS = [("16tel (4 pro Schlag)", 4), ("Triolen (3 pro Schlag)", 3),   # i18n-ok: shown via Ls()
                     ("16tel-Triolen (6 pro Schlag)", 6), ("8tel (2 pro Schlag)", 2),   # i18n-ok: shown via Ls()
                     ("32tel (8 pro Schlag)", 8)]   # i18n-ok: shown via Ls()
const SWING_OPTS = [("Auto", 0), ("auf 8tel", 8), ("auf 16tel", 16)]   # i18n-ok: shown via Ls()
# Track volume slider in dB; the lowest position means off. The song keeps the linear factor (`vol`).
const VOL_DB = -30:0.5:12
vol_to_db(v) = v <= 0 ? first(VOL_DB) : clamp(round(2 * 20log10(v)) / 2, first(VOL_DB) + 0.5, last(VOL_DB))
db_to_vol(d) = d <= first(VOL_DB) ? 0f0 : Float32(10^(d / 20))
vol_label(d) = d <= first(VOL_DB) ? "−∞ dB" : (d > 0 ? "+" : "") * string(round(d, digits = 1)) * " dB"
# Track pitch slider in semitones (the song keeps `pitch` as a number, a JSON import may bring fractions).
const PITCH_ST = -12:1:12
pitch_label(v) = v == 0 ? "±0" : v > 0 ? "+$(round(Int, v))" : "−$(round(Int, -v))"

const ORN_MARKS = ("2", "z", "f", "r", "L")      # cell label per ornament (see ORN_CHARS)
# conditions offered in the menu *Bedingung* (codes, see `cond_string`); 0 = plain notes
const COND_OPTS = UInt8[0, 90, 75, 50, 25, 10, cond_nm(1, 2), cond_nm(2, 2), cond_nm(1, 3), cond_nm(2, 3), cond_nm(3, 3),
                        cond_nm(1, 4), cond_nm(2, 4), cond_nm(3, 4), cond_nm(4, 4), cond_nm(1, 8), cond_nm(8, 8)]
"Cell label of a condition: `50` (probability in %) or `4:4`."
cond_mark(c) = c == 0 ? "" : c < COND_NM ? string(Int(c)) : cond_string(c)
const UNDO_MAX = 100                             # undo steps of the pattern editor
const PATTERN_CLIP = Ref("")                     # last copied pattern: Ctrl+V without a system clipboard
# entries of the menu *Bearbeiten …*: (label, action)
const EDIT_ACTIONS = [("Rückgängig (Strg+Z)", :undo), ("Wiederholen (Strg+Y)", :redo),   # i18n-ok: shown via Ls()
                      ("Pattern kopieren (Strg+C)", :copy), ("Pattern einfügen (Strg+V)", :paste),   # i18n-ok: shown via Ls()
                      ("Verdoppeln (2 Takte)", :double), ("◀ 1 Schritt früher", :left),   # i18n-ok: shown via Ls()
                      ("▶ 1 Schritt später", :right), ("Leeren", :clear)]   # i18n-ok: shown via Ls()
const STEP_OPTS = [3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 15, 16, 18, 20, 21, 24, 28, 30, 32]
const MAXPATTERNS = 96
const PATROW = 24                                        # pattern buttons per row
const PATROW_H = 36                                      # height of one row of pattern buttons (with gap)

"Number of pattern buttons shown for a song with `n` patterns: whole rows of `PATROW`, at least one."
pattern_buttons(n::Integer) = PATROW * clamp(cld(n, PATROW), 1, cld(MAXPATTERNS, PATROW))

"Count syllables for the header row: 1 e + a / 1 + a / 1 la li + la li / 1 + (32nds: 1 e + a on every other step)."
function count_labels(steps::Int, spb::Int)
    syl = spb == 4 ? ("", "e", "+", "a") : spb == 3 ? ("", "+", "a") : spb == 6 ? ("", "la", "li", "+", "la", "li") :
          spb == 2 ? ("", "+") : spb == 8 ? ("", "", "e", "", "+", "", "a", "") : ntuple(_ -> "", spb)
    [((s - 1) % spb == 0 ? string((s - 1) ÷ spb + 1) : syl[(s-1)%spb+1]) for s in 1:steps]
end

"""
Dialog program: kdialog under KDE (zenity 4 goes through the portal there and loses the preselected
filter), otherwise zenity, else kdialog; `nothing` if neither is installed.
"""
function dialog_prog()
    has(p) = Sys.which(p) !== nothing
    kde = contains(uppercase(get(ENV, "XDG_CURRENT_DESKTOP", "")), "KDE")
    kde && has("kdialog") && return "kdialog"
    has("zenity") && return "zenity"
    has("kdialog") && return "kdialog"
    return nothing
end

"kdialog filter: `kind` preselected, all files as second choice."
kdialog_filter(pat, kind) = "$pat|$kind ($pat)\n*|$(L("Alle Dateien"))"

"""
    pick_file(startdir; title, ext, kind, save = false, name = "") -> String or nothing

Opens the system file dialog (zenity or kdialog) for files with extension `ext` (e.g. "toml",
"wav"; `kind` is the label shown for the filter). With `save = true` it asks for a file name to
save to (`name` is the suggestion, zenity also confirms overwriting). Returns the chosen path,
`""` on cancel, or `nothing` if no dialog program is installed. Blocks only the calling task,
the GUI keeps running.
"""
function pick_file(startdir::AbstractString; title::AbstractString, ext::AbstractString,
                   kind::AbstractString, save::Bool = false, name::AbstractString = "")
    dir = isdir(startdir) ? startdir : homedir()
    start = joinpath(dir, name)
    prog = dialog_prog()
    cmd = if prog == "zenity"
        args = ["zenity", "--file-selection", "--title=$title", "--filename=$start",
                "--file-filter=$kind (*.$ext) | *.$ext", "--file-filter=$(L("Alle Dateien")) | *"]
        save && append!(args, ["--save", "--confirm-overwrite"])
        Cmd(args)
    elseif prog == "kdialog"
        Cmd(["kdialog", "--title", title, save ? "--getsavefilename" : "--getopenfilename", start,
             kdialog_filter("*.$ext", kind)])
    else
        return nothing
    end
    out = IOBuffer()
    p = Base.run(pipeline(ignorestatus(cmd); stdout = out, stderr = devnull))   # `run` is the GUI here
    success(p) || return ""                       # cancel
    return strip(String(take!(out)))
end

"""
    pick_files(startdir; title, exts, kind) -> Vector{String} or nothing

File dialog for several files with one of the extensions `exts`. Empty on cancel, `nothing` if
no dialog program is installed.
"""
function pick_files(startdir::AbstractString; title::AbstractString, exts, kind::AbstractString)
    dir = isdir(startdir) ? startdir : homedir()
    pat = join(("*.$e" for e in exts), " ")
    prog = dialog_prog()
    cmd = if prog == "zenity"
        Cmd(["zenity", "--file-selection", "--multiple", "--separator=\n", "--title=$title",
             "--filename=$(dir)/", "--file-filter=$kind ($pat) | $pat", "--file-filter=$(L("Alle Dateien")) | *"])
    elseif prog == "kdialog"
        Cmd(["kdialog", "--title", title, "--multiple", "--separate-output", "--getopenfilename", dir,
             kdialog_filter(pat, kind)])
    else
        return nothing
    end
    out = IOBuffer()
    p = Base.run(pipeline(ignorestatus(cmd); stdout = out, stderr = devnull))
    success(p) || return String[]
    return filter(!isempty, strip.(split(String(take!(out)), r"\n|\\n")))
end

"""
    pick_dir(startdir; title) -> String or nothing

Folder dialog. Returns the chosen folder, `""` on cancel, `nothing` if no dialog program is installed.
"""
function pick_dir(startdir::AbstractString; title::AbstractString)
    dir = isdir(startdir) ? startdir : homedir()
    prog = dialog_prog()
    cmd = if prog == "zenity"
        Cmd(["zenity", "--file-selection", "--directory", "--title=$title", "--filename=$(dir)/"])
    elseif prog == "kdialog"
        Cmd(["kdialog", "--title", title, "--getexistingdirectory", dir])
    else
        return nothing
    end
    out = IOBuffer()
    p = Base.run(pipeline(ignorestatus(cmd); stdout = out, stderr = devnull))
    success(p) || return ""
    return strip(String(take!(out)))
end

"Text in the clipboard (GLFW of the window, else wl-paste / xclip), \"\" if not available."
function clipboard_text(screen)
    try
        screen === nothing || return GLMakie.GLFW.GetClipboardString(screen.glscreen)
    catch
    end
    for cmd in (`wl-paste --no-newline`, `xclip -selection clipboard -o`)
        Sys.which(cmd.exec[1]) === nothing && continue
        try
            return read(pipeline(cmd; stderr = devnull), String)
        catch
        end
    end
    return ""
end

"""
Puts `txt` into the clipboard: GLFW of the window `screen`, else (or with `screen = nothing`) a
program of the system: wl-copy or xclip, on Windows clip.exe. `false` if not possible.
"""
function set_clipboard_text(screen, txt::AbstractString)
    try
        screen === nothing || (GLMakie.GLFW.SetClipboardString(screen.glscreen, txt); return true)
    catch
    end
    if Sys.iswindows()                       # clip.exe takes UTF-16 with a byte order mark
        try
            open(pipeline(`clip`; stderr = devnull), "w") do io
                write(io, UInt8[0xff, 0xfe]); write(io, transcode(UInt16, String(txt)))
            end
            return true
        catch
            return false
        end
    end
    for cmd in (`wl-copy`, `xclip -selection clipboard`)
        Sys.which(cmd.exec[1]) === nothing && continue
        try
            open(pipeline(cmd; stderr = devnull), "w") do io
                write(io, txt)
            end
            return true
        catch
        end
    end
    return false
end

"Does the clipboard of window `screen` hold `txt` (line ends aside)? Checked after copying something the user relies on."
function clipboard_holds(screen, txt::AbstractString)
    try
        return replace(GLMakie.GLFW.GetClipboardString(screen.glscreen), "\r\n" => "\n") == replace(txt, "\r\n" => "\n")
    catch
        return false
    end
end

"File dialog for loading a song (.toml)."
pick_song_file(startdir::AbstractString = song_dir()) =
    pick_file(startdir; title = L("Song laden"), ext = "toml", kind = "Songs")

"Names of the song files in the folder `d`."
songs_in(d) = isdir(d) ? [splitext(f)[1] for f in readdir(d) if endswith(f, ".toml")] : String[]

"Example songs of the package. In a checkout they lie in the same folder as the own songs."
const EXAMPLE_SONGS = ("Double-Time Swing (Whiplash-Stil)", "Funk Ghost Notes", "Hip Workout", "Jazz 5-4 Swing",
                       "Karnevalsmarsch (Spielmannszug-Stil)", "Rock 8tel", "Shuffle", "Taiko Echo", "Taiko Matsuri")

"Names of the own songs: those in the song folder `dir`, without the example songs of the package."
own_songs(dir = song_dir()) = filter(n -> abspath(dir) != abspath(SONG_DIR) || !(n in EXAMPLE_SONGS), songs_in(dir))

"""
    remove_song(name, dir = song_dir()) -> path

Moves the own song `name` into the folder `deleted` of the song folder, from where it can be taken
back by hand. A song of the same name that is already there stays (`name 2`, `name 3`, …).
"""
function remove_song(name::AbstractString, dir::AbstractString = song_dir())
    bin = mkpath(joinpath(dir, "deleted"))
    k = 1; to = joinpath(bin, name * ".toml")
    while ispath(to)
        k += 1; to = joinpath(bin, "$name $k.toml")
    end
    return mv(joinpath(dir, name * ".toml"), to)
end

"Names of the own songs and the example songs."
list_songs() = sort(unique([songs_in(song_dir()); songs_in(SONG_DIR)]))

"Kit number of the drum module from the field *Kit*: 1 to 128; 0 (no program change) for empty, `–` or 0; `nothing` if invalid."
function module_kit(s::AbstractString)
    t = strip(s)
    (isempty(t) || t in ("-", "–")) && return 0
    k = tryparse(Int, t)
    return k !== nothing && 0 <= k <= 128 ? k : nothing
end
valid_module_kit(s) = module_kit(s) !== nothing

"Own tempo of a pattern from the tempo field: 0 for empty or \"Song\", `nothing` if invalid."
function parse_pattern_bpm(s::AbstractString)
    t = lowercase(strip(s))
    (isempty(t) || t in ("song", lowercase(L("Song")), "-", "–", "0")) && return 0.0
    v = tryparse(Float64, replace(t, "," => "."))
    return v !== nothing && BPM_RANGE[1] <= v <= BPM_RANGE[2] ? v : nothing
end
"Text of the tempo field; parses back to exactly `p.bpm` (no rounding, else showing would change it)."
pattern_bpm_string(p::Pattern) = p.bpm <= 0 ? L("Song") : isinteger(p.bpm) ? string(Int(p.bpm)) : string(p.bpm)

"Own swing of a pattern from the swing field (`62` or `62 %`): 0 for empty or \"Song\", `nothing` if invalid."
function parse_pattern_swing(s::AbstractString)
    t = lowercase(strip(replace(s, "%" => "")))
    (isempty(t) || t in ("song", lowercase(L("Song")), "-", "–", "0")) && return 0.0
    v = tryparse(Float64, replace(t, "," => "."))
    return v !== nothing && 50 <= v <= 80 ? swing_value(v / 100) : nothing
end
"Text of the swing field; parses back to exactly `p.swing`."
function pattern_swing_string(p::Pattern)
    p.swing <= 0 && return L("Song")
    p.swing == 2 / 3 && return "67 %"
    v = round(100p.swing; digits = 2)
    return string(isinteger(v) ? Int(v) : v, " %")
end

"Short summary for the status line, e.g. `100 BPM · Swing 63 % (Auto) · Kette 1 1 2`."
function song_summary(s::Song)
    pct = round(Int, 100s.swing)
    sw = s.steps_per_beat in (3, 6) ? (s.swing == 2 / 3 ? L("exakte Triolen") : L("Triolen-Swing {1} %", pct)) :
         s.swing == 0.5 ? L("kein Swing") :
         L("Swing {1} % ({2})", pct, s.swing_on == 0 ? L("Auto") : L("auf {1}tel", s.swing_on))
    any(p -> p.swing > 0, s.patterns) && (sw = L("{1} (Patterns mit eigenem Swing)", sw))
    bpm = has_pattern_tempo(s) ? L("{1} BPM (Patterns mit eigenem Tempo)", round(Int, s.bpm)) : "$(round(Int, s.bpm)) BPM"
    return L("{1} · {2} · Kette {3}", bpm, sw, chain_string(s.chain))
end

"""
    hold_layout!(fig) -> fig

Stops `fig` from laying out its whole window again for every widget added; that took most of
the time to build a window (1.4 of 1.9 s for the main window). `release_layout!` at the end of
the builder computes the layout once, with the same result.
"""
hold_layout!(fig::Figure) = (fig.layout.block_updates = true; fig)

"Computes the layout of `fig` held by `hold_layout!`, once."
function release_layout!(fig::Figure)
    fig.layout.block_updates = false
    GLMakie.Makie.GridLayoutBase.update!(fig.layout)
    return fig
end

"Duration as `m:ss`, rounded to whole seconds (59.7 s gives \"1:00\")."
fmt_time(sec) = ((m, s) = divrem(round(Int, sec), 60); string(m, ":", lpad(s, 2, '0')))

"""
    run(; song = nothing, block = true)

Starts the drum machine. Without `song` it continues with the song and state of the last session
(see `load_session`), on the very first start with the preset "Rock: 8tel". `block=false` returns
immediately (for the REPL) and returns `(fig, eng)`.
"""
function run(; song::Union{Song,Nothing} = nothing, block::Bool = true, audio::Bool = true)
    GLMakie.activate!(title = "DrumMachine.jl")
    set_lang!(initial_lang())
    single_start() || return nothing
    start_log!(what = "main window")
    apply_prio_setting!()
    session = new_session()
    if song === nothing                                    # continue where the last session ended
        last = load_session()
        session.restore[] = last
        song = last === nothing ? preset("Rock: 8tel") : last.song
    end
    gcpause_set!(gcpause_setting())
    firststart = session.restore[] === nothing && isempty(load_settings())
    fig, eng, tick! = build_gui(song; audio, session)
    # a window of its own: `display(fig)` would take GLMakie's shared one, which `save` and the
    # video of the notation (`notation_video`) also use; they would empty and hide the main window
    screen = display(GLMakie.Screen(), fig)
    session.screen[] = screen
    set_icon!(screen)
    cur_tick = Ref{Function}(tick!)
    # switching the language rebuilds the window with the same engine (song and playback stay)
    session.rebuild[] = () -> begin
        newfig, _, newtick! = build_gui(eng.song; audio, eng, session)
        display(screen, newfig)
        cur_tick[] = newtick!
        fig = newfig
    end
    # with `auto_kits = true`: build missing sample kits in the background (messages go through
    # the session); otherwise a hint on the very first start that more kits are in the kit menu
    post = kit_post(session)
    if auto_fetch_kits!(post, _ -> (session.kits_changed[] = true)) === nothing &&
       firststart && !isempty(missing_kits())
        post(L("Weitere Kits: im Kit-Menü einen Eintrag „(laden, …)“ wählen, er wird dann heruntergeladen."))
    end
    # playhead display (runs on the main thread); an error in tick! is logged once and does not
    # end the loop, and the cleanup (GC back on, MIDI and audio closed) always runs
    done = Base.Event()
    @async begin
        n = 0; warned = false
        try
            while isopen(screen)
                try
                    cur_tick[]()
                catch err
                    warned || @error "GUI tick failed" exception = (err, catch_backtrace())
                    warned = true
                end
                (n += 1) % 1800 == 0 && save_session(eng, session)    # every ~30 s, only if changed
                if n % 60 == 0                                # every ~1 s: Windows output switched?
                    try
                        follow_default!(eng) && post(L("Audio-Ausgang neu geöffnet: {1}", output_label()))
                    catch err
                        @warn "audio output not switched" exception = err
                    end
                    drop = audio_report!(eng)                 # dropouts of the last second: status line and log
                    isempty(drop) || post(drop)
                end
                sleep(1 / 60)
            end
        finally
            try
                logev("main window closed")
                try save_session(eng, session) catch end
                gcpause_release!()
                close_midi!(session.midi[]); session.midi[] = nothing
                close_children!(session, eng)             # they share the engine stopped below
                try seq_out_close!(eng.seqout, eng.lock) catch e; @warn "MIDI output not closed" exception = e end
                session.midi_out[] = ""
                stop_audio!(eng)
            finally
                notify(done)
            end
        end
    end
    if block
        wait(screen)
        wait(done)                                        # child windows saved their settings
        return nothing
    end
    return fig, eng
end

"Message sink for the background kit download: never blocks, drops messages when the channel is full."
kit_post(session) = msg -> try_put!(session.kitmsg, msg)

"""
Closes the windows opened from the main window that play through its audio engine (player,
metronome) and gives their loops a moment to save their settings and stop. The setup editor and
the WAV editor stay open, as they may hold unsaved edits and save without the engine; the WAV
editor's playback is stopped.
"""
function close_children!(session, eng::Engine)
    preview_stop!(eng)
    wins = [w for w in (session.player_win[], session.metro_win[], session.notes_win[]) if w !== nothing && isopen(w)]
    isempty(wins) && return
    foreach(close, wins)
    sleep(0.3)                                            # their loops tick every 1/60 to 0.1 s
    t0 = time()                                           # the player may still close its MIDI output
    while PLAYER_CTX[] !== nothing && time() - t0 < 2
        sleep(0.05)
    end
    return
end

"""
Ends the program (button *STOPP*): closes the WAV editor and the setup editor without asking about
unsaved edits, drops a running recording and closes the recording, calibration and kit windows, then
the main window. `run` then closes player and metronome, saves the session (with the song from
before a recording or calibration), stops audio and MIDI and returns, and the program ends.
"""
function quit_app!(session)
    wave = session.wave_win[]
    rw = session.rec_win[]
    session.rec_win[] = nothing                  # its closed! callback would load the take and show the result
    session.rec_take[] = nothing
    for w in (wave === nothing ? nothing : wave[1], session.setup_win[], rw, session.cal_win[], session.kits_win[], session.audio_win[])
        w !== nothing && isopen(w) && close(w)
    end
    s = session.screen[]
    s === nothing || close(s)
    return nothing
end

"True if *STOPP* asks for a second click (`quit_confirm = true` in the settings file, default off)."
quit_confirm() = get(load_settings(), "quit_confirm", false) === true

"Tempo typed into the BPM field: a number in the slider's range 30–400 (decimals are rounded)."
parse_bpm(str) = round(Int, parse(Float64, replace(strip(str), ',' => '.')))
valid_bpm(str) = (v = tryparse(Float64, replace(strip(str), ',' => '.'));
                  v !== nothing && isfinite(v) && 30 <= round(Int, v) <= 400)

"Sets observable `o` to `v` only if the value differs (avoids needless Makie updates)."
set_if_changed!(o, v) = (o[] == v || (o[] = v); o)

"Axis options without ticks, labels, grid and spines (faster than `hidedecorations!` afterwards)."
const BARE_AXIS = (xticksvisible = false, yticksvisible = false, xticklabelsvisible = false,
                   yticklabelsvisible = false, xgridvisible = false, ygridvisible = false,
                   xminorgridvisible = false, yminorgridvisible = false, xminorticksvisible = false,
                   yminorticksvisible = false, xlabelvisible = false, ylabelvisible = false,
                   titlevisible = false, leftspinevisible = false, rightspinevisible = false,
                   topspinevisible = false, bottomspinevisible = false)

"""
    build_gui(song; audio=true) -> (fig, eng, tick!)

Builds the figure and engine (without a window). `tick!()` updates the playhead and display.
"""
build_gui(song::Song; audio::Bool = true, eng = nothing, session = new_session()) =
    with_theme(() -> _build_gui(song; audio, eng, session), DM_THEME)

"""
State that outlives a rebuild of the main window (language switch): last WAV export, the open
editor window and the rebuild callback set by `run`.
"""
new_session() = (last_export = Ref(""), wave_win = Ref{Any}(nothing), rebuild = Ref{Any}(nothing),
                 metro_win = Ref{Any}(nothing), player_win = Ref{Any}(nothing), setup_win = Ref{Any}(nothing), screen = Ref{Any}(nothing),
                 kits_win = Ref{Any}(nothing),            # kit window (download and build)
                 audio_win = Ref{Any}(nothing),           # audio window (sound card output)
                 notes_win = Ref{Any}(nothing),           # notation window
                 from_bar = Ref(1),                       # chain position Play starts at in song mode (bar chosen in the notation)
                 goto_pat = Ref(0),                       # pattern the notation window asks the grid to show
                 edit_bar = Ref{Any}(nothing),            # (bar, pattern, step) it asks the grid to edit: main window to the front
                 calls_at = Ref{Any}(nothing),            # (bar, pattern, calls, new word or "", its track) calls set there
                 toggle_play = Ref{Any}(nothing),         # Play/Stop of the main window, for the keys of other windows
                 song_mode = Ref{Any}(nothing),           # switches the main window to song mode (notation window)
                 cymbals = Ref(:keep),                    # accent scheme the notation window asks for (see `cymbal_accents!`)
                 style = Ref(""),                         # song style the notation window asks for ("drums", "taiko"), "" = none
                 kitmsg = Channel{String}(64),            # messages of the background kit download
                 kits_changed = Threads.Atomic{Bool}(false),
                 edit_path = Ref(""), edit_name = Ref(""),  # edit mode ("Bearbeiten"): file and its song name
                 edit_on = Ref(false),                    # the toggle itself (may be off with a file loaded)
                 restore = Ref{Any}(nothing),             # state of the last session, applied once at start
                 midi = Ref{Any}(nothing),                # open MIDI input (MidiInput), kept across rebuilds
                 midi_monitor = Threads.Atomic{Bool}(false),   # MIDI hits also play the kit sound
                 midi_out = Ref(""),                      # open MIDI output of the sequencer (eng.seqout)
                 midi_out_err = Ref(0),                   # write errors already reported
                 rec = Ref(false), rec_take = Ref{Any}(nothing),   # recording runs, its take (RecTake)
                 rec_win = Ref{Any}(nothing), rec_setup = Ref{Any}(nothing),   # recording window, its settings
                 rec_result = Ref{Any}(nothing),          # last result: (song, info, apply!, discard!)
                 rec_api = Ref{Any}(nothing),             # (open!, begin!, end!) of the recording, for scripts
                 cal = Ref(false), cal_take = Ref{Any}(nothing),   # calibration on, its take (CalTake)
                 cal_prev = Ref{Any}(nothing),            # (song, edit pattern, calibration song) while calibrating
                 cal_win = Ref{Any}(nothing),             # live window of the take
                 cal_result = Ref{Any}(nothing))          # last result: (res, apply!, discard!), until one is called

# ---------------------------------------------------------------------------
# Last session: song and GUI state are stored on exit (and every 30 s while they change) and
# loaded on the next start.
# ---------------------------------------------------------------------------

"File with the song of the last session (next to the settings file)."
last_song_path() = joinpath(dirname(settings_path()), "last_song.toml")

const SESSION_LOCK = ReentrantLock()
const SESSION_SAVED = Ref("")                             # state written last (skip unchanged saves)

"GUI state that is not part of the song (stored in the settings as `[session]`)."
session_state(eng, session) = Dict{String,Any}("edit_path" => session.edit_path[], "edit_name" => session.edit_name[],
                                               "edit_on" => session.edit_on[], "edit_pat" => eng.edit_pat,
                                               "songmode" => eng.songmode)

"""
    save_session(eng, session; force = false) -> Bool

Writes the current song to `last_song.toml` and the GUI state to the settings, if anything changed
since the last save (or `force`). The song file is replaced atomically.
"""
function save_session(eng, session; force::Bool = false)
    lock(SESSION_LOCK) do
        cp = session.cal_prev[]                           # calibrating: keep the user's song
        song = sprint(io -> TOML.print(io, song_to_dict(cp === nothing ? eng.song : cp[1]); sorted = true))
        st = session_state(eng, session)
        cp === nothing || (st["edit_pat"] = cp[2])
        key = song * repr(sort(collect(st); by = first))
        (force || key != SESSION_SAVED[]) || return false
        try
            p = last_song_path()
            mkpath(dirname(p))
            tmp = p * ".tmp"
            write(tmp, song)
            mv(tmp, p; force = true)
            save_setting!("session", st)
            SESSION_SAVED[] = key
            return true
        catch e
            @warn L("Sitzung konnte nicht gespeichert werden") exception = e
            return false
        end
    end
end

"""
    load_session() -> NamedTuple or nothing

Song and GUI state of the last session; `nothing` if there is none or it cannot be read. A file
being edited that no longer exists is dropped (edit mode off).
"""
function load_session()
    p = last_song_path()
    isfile(p) || return nothing
    song = try
        load_song(p)
    catch e
        @warn L("Letzte Sitzung konnte nicht geladen werden") exception = e
        return nothing
    end
    d = get(load_settings(), "session", Dict{String,Any}())
    d isa AbstractDict || (d = Dict{String,Any}())
    path = string(get(d, "edit_path", ""))
    isfile(path) || (path = "")
    pat = get(d, "edit_pat", 1)
    return (song = song, edit_path = path, edit_name = path == "" ? "" : string(get(d, "edit_name", "")),
            edit_on = path != "" && get(d, "edit_on", false) === true,
            edit_pat = pat isa Integer ? clamp(Int(pat), 1, length(song.patterns)) : 1,
            songmode = get(d, "songmode", false) === true)
end

# Position of the song's kit in `kitnames`. A taiko song whose kit is not installed plays with the
# taiko synth, not with a drum kit.
function kit_index(s::Song, kitnames)
    k = findfirst(==(s.kit), kitnames)
    return k === nothing && is_taiko(s) ? findfirst(==(TAIKO_KIT), kitnames) : k
end

function _build_gui(song::Song; audio::Bool = true, eng = nothing, session = new_session())
    kits = kit_entries()                                  # samples are loaded on selection
    kitnames = [k.name for k in kits]
    dlkits = on_demand_kits()                             # large kits, downloaded when chosen
    kitidx = something(kit_index(song, kitnames), 1)
    if eng === nothing
        eng = Engine(song, get_kit(kits[kitidx]))
        eng.song.kit = kitnames[kitidx]
        r = session.restore[]
        if r !== nothing
            eng.edit_pat = r.edit_pat
            eng.songmode = r.songmode
            session.edit_path[] = r.edit_path
            session.edit_name[] = r.edit_name
            session.edit_on[] = r.edit_on
        end
        audio && start_audio!(eng)
    end

    fig = hold_layout!(Figure(size = (1320, 975), backgroundcolor = C_BG, fontsize = 14, figure_padding = 18))
    HELP = L("Bereit.  Linksklick: Schlag an/aus · Rechtsklick: Ghost → normal → Akzent · Leertaste: Play/Stop · ? = Hilfe")
    status = Observable(HELP)

    # ---------------------------------------------------------------- Header
    hdr = fig[1, 1] = GridLayout(tellwidth = false, halign = :left)
    Label(hdr[1, 1], "DRUM MACHINE", font = :bold, fontsize = 22, color = C_TEXT)
    Label(hdr[1, 2], L("Groove  ·  Noten  ·  Export"), fontsize = 14, color = C_TEXT2, padding = (14, 0, 0, 0))
    hdr_r = fig[1, 1] = GridLayout(tellwidth = false, halign = :right)
    Label(hdr_r[1, 1], app_version(), fontsize = 13, color = C_TEXT2, padding = (0, 8, 0, 0))
    ghbtn = Button(hdr_r[1, 2], label = "GitHub ↗", height = 34, fontsize = 13)
    notebtn = Button(hdr_r[1, 3], label = L("Noten"), height = 34, fontsize = 13)
    metbtn = Button(hdr_r[1, 4], label = L("Metronom"), height = 34, fontsize = 13)
    wavbtn = Button(hdr_r[1, 5], label = L("WAV-Editor"), height = 34, fontsize = 13)
    plybtn = Button(hdr_r[1, 6], label = "Player", height = 34, fontsize = 13)
    setbtn = Button(hdr_r[1, 7], label = L("Setup-Editor"), height = 34, fontsize = 13)
    docsbtn = Button(hdr_r[1, 8], label = "Docs", height = 34, fontsize = 13)
    infobtn = Button(hdr_r[1, 9], label = "Info", height = 34, fontsize = 13)
    helpbtn = Button(hdr_r[1, 10], label = "?", width = 34, height = 34, cornerradius = 17,
                     fontsize = 17, font = :bold)
    langbtns = [Button(hdr_r[1, 10+k], label = uppercase(String(l)), width = 40, height = 34, fontsize = 13,
                       buttoncolor = LANG[] == l ? C_ACTIVE : C_BTN, labelcolor = LANG[] == l ? C_BG : C_TEXT)
                for (k, l) in enumerate(LANGS)]
    quitbtn = Button(hdr_r[1, 11+length(LANGS)], label = L("STOPP"), width = 120, height = 34, fontsize = 18,
                     font = :bold, buttoncolor = C_MUTE, labelcolor = C_TEXT, buttoncolor_hover = Makie.to_color("#e0645a"),
                     labelcolor_hover = C_TEXT, buttoncolor_active = C_TEXT, labelcolor_active = C_BG)
    colgap!(hdr_r, 8)                             # room for STOPP next to the subtitle on the left
    colgap!(hdr_r, 10 + length(LANGS), 16)
    for (b, l) in zip(langbtns, LANGS)
        on(b.clicks) do _
            LANG[] == l && return
            set_lang!(l; persist = true)
            rb = session.rebuild[]
            if rb === nothing
                status[] = L("Sprache wird beim nächsten Öffnen übernommen.")
            else
                status[] = L("Sprache wird umgestellt …")
                @async (sleep(0.05); rb())              # let the message show first
            end
        end
    end

    # ---------------------------------------------------------------- Transport
    panel!(fig[2, 1])
    tbox = fig[2, 1] = GridLayout(tellwidth = false, halign = :left, alignmode = Outside(14))
    top = tbox[1, 1] = GridLayout(halign = :left)
    playbtn = Button(top[1, 1], label = "▶  Play", width = 100, buttoncolor = C_ACTIVE, labelcolor = C_BG,
                     buttoncolor_hover = C_LEVEL_H[2], labelcolor_hover = C_BG, labelcolor_active = C_BG,
                     font = :bold)
    modebtn = Button(top[1, 2], label = eng.songmode ? L("Modus: Song") : L("Modus: Pattern"), width = 140)
    Label(top[1, 3], L("Einzähler"), halign = :right, color = C_TEXT2)
    ci_toggle = Toggle(top[1, 4], active = false)
    Label(top[1, 5], "BPM", halign = :right, color = C_TEXT2)
    bpm_sl = Slider(top[1, 6], range = 30:1:400, startvalue = round(Int, song.bpm), width = 138)
    bpm_tb = Textbox(top[1, 7], stored_string = string(round(Int, song.bpm)), width = 50,
                     validator = valid_bpm, reset_on_defocus = false)
    Label(top[1, 8], "Swing", halign = :right, color = C_TEXT2)
    sw_sl = Slider(top[1, 9], range = 50:1:80, startvalue = round(Int, 100song.swing), width = 80)
    sw_lab = Label(top[1, 10], "", width = 40, font = :bold)
    sw_opts = Ls(first.(SWING_OPTS))                # displayed options, mapped back by index
    sw_menu = Menu(top[1, 11], options = sw_opts, width = 95)
    Label(top[1, 12], L("   GC-Pause"), halign = :right, color = C_TEXT2)
    gc_opts = [m == 0 ? L("aus") : "$m min" for m in GC_PAUSE_OPTS]
    gc_menu = Menu(top[1, 13], options = gc_opts, width = 80,
                   default = gc_opts[something(findfirst(==(GCPAUSE.minutes), GC_PAUSE_OPTS), 1)])

    audiobtn = Button(top[1, 14], label = "Audio …", width = 70)
    top2 = tbox[2, 1] = GridLayout(halign = :left)
    Label(top2[1, 1], L("Raster"), halign = :right, color = C_TEXT2)
    raster_opts = Ls(first.(RASTER_OPTS))
    raster_menu = Menu(top2[1, 2], options = raster_opts, width = 225)
    Label(top2[1, 3], "Kit", halign = :right, color = C_TEXT2)
    kit_menu = kit_picker!(fig, top2[1, 4], kitnames, dlkits, kitnames[kitidx])
    select_kit!(k) = (kit_menu.pick[] = (kitnames[k], false))
    kitsbtn = Button(top2[1, 5], label = L("Kits …"), width = 58)
    Label(top2[1, 6], "Gain", halign = :right, color = C_TEXT2)
    kg_sl = Slider(top2[1, 7], range = 0:0.01:2, startvalue = eng.kitgain, width = 66)
    Label(top2[1, 8], "FX", halign = :right, color = C_TEXT2)
    fx_menu = Menu(top2[1, 9], options = FX_NAMES, default = song.fx, width = 90)
    Label(top2[1, 10], L("Anteil"), halign = :right, color = C_TEXT2)
    fx_sl = Slider(top2[1, 11], range = 0:0.01:1, startvalue = song.fxmix, width = 66)
    Label(top2[1, 12], "Master", halign = :right, color = C_TEXT2)
    mst_sl = Slider(top2[1, 13], range = 0:0.01:1.5, startvalue = song.master, width = 66)
    Label(top2[1, 14], "Human", halign = :right, color = C_TEXT2)
    hum_sl = Slider(top2[1, 15], range = 0:5:round(Int, 100HUMAN_MAX), startvalue = round(Int, 100song.human), width = 66)
    top3 = tbox[3, 1] = GridLayout(halign = :left)
    recbtn = Button(top3[1, 1], label = L("● Aufnahme"), width = 150, buttoncolor = session.rec[] ? C_MUTE : C_BTN)
    calbtn = Button(top3[1, 2], label = L("Einmessen"), width = 165, buttoncolor = session.cal[] ? C_MUTE : C_BTN)
    Label(top3[1, 3], "MIDI", halign = :right, color = C_TEXT2)
    midi_off = L("aus")
    midi_menu = Menu(top3[1, 4], options = [midi_off], default = midi_off, width = 170, direction = :down)
    midi_rf = Button(top3[1, 5], label = "↻", width = 34)
    Label(top3[1, 6], L("Mithören"), halign = :right, color = C_TEXT2)
    mon_toggle = Toggle(top3[1, 7], active = session.midi_monitor[])
    Label(top3[1, 8], L("Ausgang"), halign = :right, color = C_TEXT2)
    out_menu = Menu(top3[1, 9], options = [midi_off], default = midi_off, width = 190, direction = :down)
    Label(top3[1, 10], "Kit", halign = :right, color = C_TEXT2)
    cfg = load_settings()
    eng.seqout.notes = string(get(cfg, "midi_out_mode", "notes")) != "clock"
    eng.seqout.kit = clamp(round(Int, get(cfg, "midi_out_kit", 0)), 0, 128)
    kit_tb = Textbox(top3[1, 11], stored_string = eng.seqout.kit == 0 ? nothing : string(eng.seqout.kit),
                     placeholder = "–", width = 40, reset_on_defocus = false, validator = valid_module_kit)
    Label(top3[1, 12], L("Pegel"), halign = :right, color = C_TEXT2)
    lvl0 = clamp(round(Int, get(cfg, "midi_out_level", 100)), 10, 100)
    eng.seqout.gain = lvl0 / 100
    lvl_sl = Slider(top3[1, 13], range = 10:5:100, startvalue = lvl0, width = 70)
    lvl_lb = Label(top3[1, 14], "$lvl0 %", color = C_TEXT2, width = 40, halign = :left)
    colgap!(top3, 12)
    colgap!(top3, 7, 22)                     # gap between MIDI input and output
    rowgap!(tbox, 8)

    # ---------------------------------------------------------------- Patterns
    panel!(fig[3, 1])
    pbox = fig[3, 1] = GridLayout(tellwidth = false, halign = :left, alignmode = Outside(14))
    pbar = pbox[1, 1] = GridLayout(halign = :left)
    Label(pbar[1, 1], "PATTERN", font = :bold, color = C_TEXT2, width = 70, halign = :left)
    # one row of PATROW buttons; a song with more patterns gets further rows below (pattern_rows!)
    patbtns = [Button(pbar[1, 1+i], label = string(i), width = 27) for i in 1:PATROW]
    addcopy = Button(pbar[1, PATROW+2], label = L("+ Kopie"))
    addempty = Button(pbar[1, PATROW+3], label = L("+ Leer"))
    fillbtn = Button(pbar[1, PATROW+4], label = "+ Fill")
    delbtn = Button(pbar[1, PATROW+5], label = L("Löschen"))
    edit_opts = vcat(Ls(first.(EDIT_ACTIONS)), [L("Neu: {1}", L(v[1])) for v in VARIATIONS])
    edit_menu = Menu(pbar[1, PATROW+6], options = edit_opts, default = nothing, prompt = L("Bearbeiten …"), width = 150)
    colgap!(pbar, 4)
    colgap!(pbar, PATROW + 1, 16)       # gap between pattern numbers and actions
    pbar2 = pbox[2, 1] = GridLayout(halign = :left)
    Label(pbar2[1, 1], "Steps", halign = :left, color = C_TEXT2, width = 70)
    steps_menu = Menu(pbar2[1, 2], options = string.(STEP_OPTS), width = 60)
    Label(pbar2[1, 3], L("Tempo"), halign = :right, color = C_TEXT2)
    ptempo_tb = Textbox(pbar2[1, 4], stored_string = L("Song"), width = 64, reset_on_defocus = false,
                        validator = s -> parse_pattern_bpm(s) !== nothing)
    Label(pbar2[1, 5], "Swing", halign = :right, color = C_TEXT2)
    pswing_tb = Textbox(pbar2[1, 6], stored_string = L("Song"), width = 64, reset_on_defocus = false,
                        validator = s -> parse_pattern_swing(s) !== nothing)
    Label(pbar2[1, 7], L("Kette"), halign = :right, color = C_TEXT2)
    chain_tb = Textbox(pbar2[1, 8], stored_string = chain_string(song.chain), width = 200,
                       placeholder = L("z. B. 1x3 2"), reset_on_defocus = false)
    Label(pbar2[1, 9], L("   Verzierung"), halign = :right, color = C_TEXT2)
    orn_opts = [i == 1 ? L("keine (Klick = Schlag)") : "$(ORN_CHARS[i])  $(L(ORN_NAMES[i]))" for i in eachindex(ORN_NAMES)]
    orn_menu = Menu(pbar2[1, 10], options = orn_opts, width = 175)
    orn_mode = Ref(0x00)                       # ornament set by a left click (0 = plain notes)
    on(sel -> (orn_mode[] = UInt8(something(findfirst(==(sel), orn_opts), 1) - 1)), orn_menu.selection)
    Label(pbar2[1, 11], L("Bedingung"), halign = :right, color = C_TEXT2)
    cond_opts = [c == 0 ? L("immer") : c < COND_NM ? "$(Int(c)) %" : L("{1} (Durchlauf {2} von {3})", cond_string(c),
                 (c - COND_NM) % 10, (c - COND_NM) ÷ 10) for c in COND_OPTS]
    cond_menu = Menu(pbar2[1, 12], options = cond_opts, width = 165)
    cond_mode = Ref(0x00)                      # condition set by a left click (0 = plain notes)
    on(cond_menu.selection) do sel
        cond_mode[] = COND_OPTS[something(findfirst(==(sel), cond_opts), 1)]
        c = cond_mode[]
        c == 0 || (status[] = c < COND_NM ? L("Linksklick: Schlag spielt mit {1} % Wahrscheinlichkeit, nochmal = immer.", Int(c)) :
                   L("Linksklick: Schlag spielt nur im {1}. von je {2} Durchläufen des Patterns, nochmal = immer.",
                     (c - COND_NM) % 10, (c - COND_NM) ÷ 10))
    end
    rowgap!(pbox, 10)

    # ---------------------------------------------------------------- Grid
    panel!(fig[4, 1])
    grid = fig[4, 1] = GridLayout(halign = :left, tellwidth = false, alignmode = Outside(14))
    headax = Axis(grid[1, 5], height = 22, backgroundcolor = :transparent)
    hidedecorations!(headax); hidespines!(headax)
    headtxt = Observable(String[])
    headpos = Observable(Point2f[])
    text!(headax, headpos; text = headtxt, align = (:center, :center), fontsize = 13, color = C_TEXT2)

    cellrects = [Rect2f(s - 1 + 0.06, 0.1, 0.88, 0.8) for s in 1:MAXSTEPS]
    rowcolors = [Observable(fill(C_OFF_A, MAXSTEPS)) for _ in 1:NTRACKS]
    ornmarks = [Observable(fill("", MAXSTEPS)) for _ in 1:NTRACKS]   # ornament letter per cell
    ornpos = [Observable([Point2f(s - 0.5, 0.5) for s in 1:MAXSTEPS]) for _ in 1:NTRACKS]   # higher if there is a condition
    condmarks = [Observable(fill("", MAXSTEPS)) for _ in 1:NTRACKS]  # condition per cell (50, 4:4)
    condpos = [Point2f(s - 0.5, 0.27) for s in 1:MAXSTEPS]
    axes = Axis[]
    mutebtns = Button[]; solobtns = Button[]; volsls = Slider[]; pitchsls = Slider[]; namebtns = Button[]; swapbtns = Button[]
    vollbs = Label[]; pitchlbs = Label[]
    fx_track = Ref(1)                          # track whose effects are shown on the right
    for t in 1:NTRACKS
        r = t + 1
        nb = Button(grid[r, 1], label = track_label(eng.song, t), width = 100, height = 28)
        push!(namebtns, nb)
        on(nb.clicks) do _
            try_put!(eng.pads, (t, 2))         # never blocks (nothing drains it once audio is gone)
            fx_track[] = t
            refresh_fx!()
        end
        mb = Button(grid[r, 2], label = "M", width = 30, height = 28)
        sb = Button(grid[r, 3], label = "S", width = 30, height = 28)
        vbox = grid[r, 4] = GridLayout()
        push!(swapbtns, Button(vbox[1, 1], label = "L⇄R", width = 44, height = 28, fontsize = 12))
        vs = Slider(vbox[1, 2], range = VOL_DB, startvalue = vol_to_db(song.tracks[t].vol), width = 90)
        vl = Label(vbox[1, 3], lift(vol_label, vs.value), width = 54, halign = :right, fontsize = 12, color = C_TEXT2)
        ps = Slider(vbox[1, 4], range = PITCH_ST, startvalue = round(Int, song.tracks[t].pitch), width = 56, height = 28)
        pl = Label(vbox[1, 5], lift(pitch_label, ps.value), width = 26, halign = :right, fontsize = 12, color = C_TEXT2)
        colgap!(vbox, 4); colgap!(vbox, 3, 10)
        push!(mutebtns, mb); push!(solobtns, sb); push!(volsls, vs); push!(pitchsls, ps); push!(vollbs, vl); push!(pitchlbs, pl)
        ax = Axis(grid[r, 5]; height = 28, backgroundcolor = :transparent,
                  xrectzoom = false, yrectzoom = false, xzoomlock = true, yzoomlock = true,
                  xpanlock = true, ypanlock = true, BARE_AXIS...)
        for k in (:rectanglezoom, :scrollzoom, :dragpan, :limitreset)
            try deregister_interaction!(ax, k) catch end
        end
        poly!(ax, cellrects; color = rowcolors[t], strokewidth = 0)
        text!(ax, ornpos[t]; text = ornmarks[t], align = (:center, :center), fontsize = 15, font = :bold,
              color = C_BG)
        text!(ax, condpos; text = condmarks[t], align = (:center, :center), fontsize = 9, font = :bold,
              color = C_BG)
        push!(axes, ax)
        register_interaction!(ax, :cellclick) do ev::MouseEvent, _
            ev.type in (MouseEventTypes.leftclick, MouseEventTypes.rightclick) || return
            p = cur_pattern()
            s = floor(Int, ev.data[1]) + 1
            1 <= s <= p.steps && t <= track_count(eng.song) || return
            v = p.grid[t, s]
            m = orn_mode[]; c = cond_mode[]
            remember!()
            if ev.type == MouseEventTypes.leftclick && (m > 0 || c > 0)   # ornament/condition: set, again = remove
                nv = v == 0 ? 0x02 : v
                m > 0 && (p.orn[t, s] = ornament(p, t, s) == m ? 0x00 : m)
                c > 0 && (p.cond[t, s] = condition(p, t, s) == c ? 0x00 : c)
            elseif ev.type == MouseEventTypes.leftclick
                nv = v == 0 ? 0x02 : 0x00
                p.orn[t, s] = 0x00
                p.cond[t, s] = 0x00
            else
                nv = v == 0 ? 0x01 : v == 3 ? 0x01 : v + 0x01
            end
            p.grid[t, s] = nv
            nv > 0 && !eng.playing && try_put!(eng.pads, (t, Int(nv)))
            refresh_row!(t)
            return Consume(true)
        end
    end
    colgap!(grid, 8); rowgap!(grid, 3)
    leg = Label(grid[NTRACKS+2, 5], L("Ghost (o)  ·  normal (x)  ·  Akzent (X)     2 Doppelschlag  ·  z Buzz  ·  f Flam  ·  r Drag  ·  l links     Klick auf den Spurnamen = Vorhören + Effekte"),
                halign = :left, color = C_TEXT2, fontsize = 12, tellwidth = false)

    # track effects (right of the grid): EQ + chorus/flanger of the selected track
    fxbox = grid[1:NTRACKS+2, 6] = GridLayout(valign = :top, halign = :left)
    Label(fxbox[1, 1:3], L("SPUR-EFFEKTE"), font = :bold, color = C_TEXT2, halign = :left)
    fx_title = Label(fxbox[2, 1:3], "", font = :bold, color = C_ACTIVE, halign = :left, fontsize = 16)
    fx_sliders = Dict{Symbol,Slider}()
    fx_vals = Dict{Symbol,Observable{String}}()
    midf_range = [200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600, 2000, 2500, 3150, 4000, 5000, 6000]   # third-octave steps
    rate_range = vcat(0.05:0.05:1, 1.1:0.1:5)
    feel_fmt(v) = v == 0 ? "0 ms" : v > 0 ? "+$(round(Int, v)) ms" : "$(round(Int, v)) ms"
    fx_rows = [(:feel, "Feel", -FEEL_MAX:1:FEEL_MAX, feel_fmt),
               (:eq_low, L("Tiefen"), -12:0.5:12, v -> "$(v) dB"),
               (:eq_mid, L("Mitten"), -12:0.5:12, v -> "$(v) dB"),
               (:eq_midf, L("Mitten bei"), midf_range, v -> v >= 1000 ? "$(round(v / 1000, digits = 1)) kHz" : "$(round(Int, v)) Hz"),
               (:eq_high, L("Höhen"), -12:0.5:12, v -> "$(v) dB"),
               (:mod_mix, "Mix", 0:0.01:1, v -> "$(round(Int, 100v)) %"),
               (:mod_rate, "Rate", rate_range, v -> "$(round(v, digits = 2)) Hz"),
               (:mod_depth, L("Tiefe"), 0:0.01:1, v -> "$(round(Int, 100v)) %"),
               (:mod_fb, "Feedback", 0:0.01:0.9, v -> "$(round(Int, 100v)) %")]
    Label(fxbox[4, 1:3], "EQ", color = C_DIM, fontsize = 12, halign = :left)
    Label(fxbox[9, 1], L("Effekt"), color = C_TEXT2, halign = :left)
    mod_opts = Ls(MOD_NAMES)                        # display only, the song stores MOD_NAMES
    mod_menu = Menu(fxbox[9, 2:3], options = mod_opts, default = mod_opts[1], width = 150)
    for (k, (f, name, rng, fmt)) in enumerate(fx_rows)
        row = k == 1 ? 3 : k <= 5 ? 3 + k : 4 + k        # Feel, EQ (after its label), modulation
        Label(fxbox[row, 1], name, color = C_TEXT2, halign = :left)
        sl = Slider(fxbox[row, 2], range = rng, startvalue = getfield(TrackParams(), f), width = 130)
        val = Observable("")
        Label(fxbox[row, 3], val, color = C_TEXT, halign = :left, width = 62, fontsize = 12)
        on(v -> (val[] = fmt(v)), sl.value; update = true)
        fx_sliders[f] = sl; fx_vals[f] = val
    end
    fx_reset = Button(fxbox[14, 1:3], label = L("Effekte der Spur zurücksetzen"))
    # ornament timing of the song (flam, drag, buzz in ms, volume of the grace notes)
    Label(fxbox[15, 1:3], L("VERZIERUNGEN (Song)"), font = :bold, color = C_TEXT2, halign = :left,
          padding = (0, 0, 0, 10))
    orn_sliders = Dict{Symbol,Slider}()
    ms(v) = "$(round(Int, v)) ms"
    orn_rows = [(:flam_ms, "Flam", ms), (:drag_ms, "Drag", ms), (:buzz_ms, "Buzz", ms),
                (:grace, L("Vorschläge"), v -> "$(round(Int, 100v)) %")]
    for (k, (f, name, fmt)) in enumerate(orn_rows)
        Label(fxbox[15+k, 1], name, color = C_TEXT2, halign = :left)
        sl = Slider(fxbox[15+k, 2], range = getfield(ORN_TUNING_RANGES, f), startvalue = getfield(song.orn, f), width = 130)
        Label(fxbox[15+k, 3], lift(fmt, sl.value), color = C_TEXT, halign = :left, width = 62, fontsize = 12)
        on(v -> setfield!(eng.song.orn, f, Float64(v)), sl.value)
        orn_sliders[f] = sl
    end
    orn_reset = Button(fxbox[20, 1:3], label = L("Verzierungen zurücksetzen"))
    on(orn_reset.clicks) do _
        def = OrnTuning()
        for (f, sl) in orn_sliders; set_close_to!(sl, getfield(def, f)); end
    end
    rowgap!(fxbox, 3); colgap!(fxbox, 6)

    # ---------------------------------------------------------------- File / export
    panel!(fig[5, 1])
    fbox = fig[5, 1] = GridLayout(tellwidth = false, halign = :left, alignmode = Outside(14))
    bot = fbox[1, 1] = GridLayout(halign = :left)
    Label(bot[1, 1], L("DATEI"), font = :bold, color = C_TEXT2, width = 70, halign = :left)
    newbtn = Button(bot[1, 2], label = L("Neu"))
    dupbtn = Button(bot[1, 3], label = L("Duplizieren"))
    Label(bot[1, 4], "Name", halign = :right, color = C_TEXT2)
    name_tb = Textbox(bot[1, 5], stored_string = song.name, width = 300, reset_on_defocus = false)
    savebtn = Button(bot[1, 6], label = L("Speichern"), width = 130)
    Label(bot[1, 7], "  " * L("Bearbeiten"), halign = :right, color = C_TEXT2)
    edit_toggle = Toggle(bot[1, 8], active = false)
    edit_lab = Label(bot[1, 9], "", color = C_DIM, fontsize = 12, halign = :left)
    lbox = fbox[2, 1] = GridLayout(halign = :left)
    Label(lbox[1, 1], L("LADEN"), font = :bold, color = C_TEXT2, width = 70, halign = :left)
    preset_menu = picker!(fig, lbox[1, 2], preset_groups, L("Preset laden …"); width = 200, layout = flow_layout)
    load_menu = picker!(fig, lbox[1, 3], () -> song_groups(list_songs(), own_songs()), L("Eigenen Song laden …"); width = 200,
                        remove = (name, sure) -> remove_song!(name, sure))
    filebtn = Button(lbox[1, 4], label = L("Datei öffnen …"))
    impbtn = Button(lbox[1, 5], label = L("Import …"))
    sdirbtn = Button(lbox[1, 6], label = L("Song-Ordner …"))
    edirbtn = Button(lbox[1, 7], label = L("Export-Ordner …"))
    bot2 = fbox[3, 1] = GridLayout(halign = :left)
    Label(bot2[1, 1], "EXPORT", font = :bold, color = C_TEXT2, width = 70, halign = :left)
    Label(bot2[1, 2], L("Wiederholungen"), halign = :right, color = C_TEXT2)
    rep_tb = Textbox(bot2[1, 3], stored_string = string(song.repeats), validator = Int, width = 50,
                     reset_on_defocus = false)
    Label(bot2[1, 4], L("Einzähler (Takte)"), halign = :right, color = C_TEXT2)
    ci_menu = Menu(bot2[1, 5], options = string.(0:4), default = string(song.countin), width = 50)
    Label(bot2[1, 6], L("Klick"), halign = :right, color = C_TEXT2)
    click_toggle = Toggle(bot2[1, 7], active = song.click)
    Label(bot2[1, 8], "   Stereo", halign = :right, color = C_TEXT2)
    mono_toggle = Toggle(bot2[1, 9], active = song.mono)
    Label(bot2[1, 10], "Mono", halign = :left, color = C_TEXT2)
    Label(bot2[1, 11], "   L ⇄ R", halign = :right, color = C_TEXT2)
    swap_toggle = Toggle(bot2[1, 12], active = song.swap_lr)
    Label(bot2[1, 13], "   Loop", halign = :right, color = C_TEXT2)
    loop_toggle = Toggle(bot2[1, 14], active = song.loop)
    expbtn = Button(bot2[1, 15], label = L("WAV exportieren"), buttoncolor = C_ACTIVE, labelcolor = C_BG,
                    buttoncolor_hover = C_LEVEL_H[2], labelcolor_hover = C_BG, labelcolor_active = C_BG,
                    font = :bold)
    midibtn = Button(bot2[1, 16], label = "MIDI", font = :bold)
    explab = Label(bot2[1, 17], "", color = C_TEXT2)
    colgap!(bot2, 14)                             # the length label stays inside the panel
    rowgap!(fbox, 10)

    Label(fig[6, 1], status, halign = :left, tellwidth = false, color = C_TEXT2, fontsize = 13)
    rowgap!(fig.layout, 8)
    colsize!(fig.layout, 1, Relative(1))      # full width, everything left-aligned
    on(_ -> show_help(), helpbtn.clicks)
    on(_ -> show_docs(), docsbtn.clicks)
    on(_ -> show_info(), infobtn.clicks)
    # WAV editor: one window; opening it again loads the last export into the open window
    last_export = session.last_export
    wave_win = session.wave_win
    on(wavbtn.clicks) do _
        win = wave_win[]
        if win !== nothing && isopen(win[1])
            # never replace the open file (it may have unsaved edits); the editor has its own button
            raise_window!(win[1])
            status[] = L("WAV-Editor ist schon offen – dort „Letzten Export öffnen“ lädt den letzten Export.")
        else
            wave_win[] = show_wave_editor(eng; path = isfile(last_export[]) ? last_export[] : "", last_export)
            status[] = L("WAV-Editor geöffnet.")
        end
    end
    on(plybtn.clicks) do _
        win = session.player_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
            status[] = L("Der Setup-Player ist schon offen.")
        else
            session.player_win[] = show_player(eng)
            status[] = L("Setup-Player geöffnet.")
        end
    end
    on(setbtn.clicks) do _
        win = session.setup_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
            status[] = L("Der Setup-Editor ist schon offen.")
        else
            session.setup_win[] = show_setlist_editor_last()
            status[] = L("Setup-Editor geöffnet: Songs zusammenstellen, speichern, dann im Player spielen.")
        end
    end
    on(audiobtn.clicks) do _
        audio || (status[] = L("Ohne Audio gestartet."); return)
        win = session.audio_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
        else
            session.audio_win[] = show_audio(eng)
        end
    end
    on(kitsbtn.clicks) do _
        win = session.kits_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
        else
            session.kits_win[] = show_kits(name -> fetch_kit!(name, kit_post(session), _ -> (session.kits_changed[] = true)))
            status[] = L("Kit-Fenster geöffnet: Kits einzeln laden und bauen, mit Fortschritt.")
        end
    end
    on(notebtn.clicks) do _
        win = session.notes_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
        else
            session.notes_win[] = show_notation(eng, session)
            status[] = L("Noten geöffnet: der Song als Schlagzeugnoten, die Marke läuft beim Spielen mit.")
        end
    end
    on(metbtn.clicks) do _
        win = session.metro_win[]
        if win !== nothing && isopen(win)
            raise_window!(win)
            status[] = L("Metronom ist schon offen.")
        else
            session.metro_win[] = show_metronome(eng)
            status[] = L("Metronom geöffnet.")
        end
    end
    quit_asked = Ref(0.0)                        # time of the first click when a confirmation is set
    on(quitbtn.clicks) do _
        if quit_confirm() && time() - quit_asked[] > 3
            quit_asked[] = time()
            status[] = L("Zum Beenden STOPP innerhalb von 3 s noch einmal klicken.")
            return
        end
        status[] = L("Wird beendet …")
        quit_app!(session)
    end
    on(ghbtn.clicks) do _
        status[] = open_url(REPO_URL) ? L("Browser geöffnet: {1}", REPO_URL) : L("Projektseite: {1}", REPO_URL)
    end

    # ================================================================ Logic
    cur_pattern() = eng.song.patterns[clamp(eng.edit_pat, 1, length(eng.song.patterns))]
    playhead = Ref(-1)
    marked = Ref{Tuple{Any,Int}}((nothing, -1))   # (pattern, step) marked in the grid until Play: the place clicked in the notation

    function refresh_row!(t)
        p = cur_pattern(); spb = eng.song.steps_per_beat
        cols = rowcolors[t][]
        here = playhead[] >= 0 ? playhead[] : marked[][1] === p ? marked[][2] : -1
        changed = false
        for s in 1:MAXSTEPS
            v = p.grid[t, s]
            head = (s - 1) == here
            c = v > 0 ? (head ? C_LEVEL_H[v] : C_LEVEL[v]) :
                head ? C_HEAD : (iseven((s - 1) ÷ spb) ? C_OFF_A : C_OFF_B)
            cols[s] == c && continue
            cols[s] = c; changed = true
        end
        changed && notify(rowcolors[t])
        marks = ornmarks[t][]
        mchanged = false
        for s in 1:MAXSTEPS
            o = s <= p.steps ? ornament(p, t, s) : 0x00
            mk = o == 0 ? "" : ORN_MARKS[o]
            marks[s] == mk && continue
            marks[s] = mk; mchanged = true
        end
        mchanged && notify(ornmarks[t])
        cmarks = condmarks[t][]; pos = ornpos[t][]
        cchanged = false
        for s in 1:MAXSTEPS
            mk = s <= p.steps ? cond_mark(condition(p, t, s)) : ""
            cmarks[s] == mk && continue
            cmarks[s] = mk; cchanged = true
            pos[s] = Point2f(s - 0.5, isempty(mk) ? 0.5 : 0.62)
        end
        cchanged && (notify(condmarks[t]); notify(ornpos[t]))
    end

    # Grid geometry (step count, raster) of the last refresh: a pattern change in song mode
    # with the same geometry only recolors the cells – axes, labels and menu stay untouched
    # (relayouting them creates a lot of garbage, and the GC pauses then stall the audio thread).
    grid_geom = Ref((0, 0))
    function refresh_grid!()
        p = cur_pattern()
        geom = (p.steps, eng.song.steps_per_beat)
        if geom != grid_geom[]
            grid_geom[] = geom
            for ax in axes
                limits!(ax, 0, p.steps, 0, 1)
            end
            limits!(headax, 0, p.steps, 0, 1)
            headtxt[] = count_labels(p.steps, eng.song.steps_per_beat)
            headpos[] = [Point2f(s - 0.5, 0.5) for s in 1:p.steps]
            k = findfirst(==(p.steps), STEP_OPTS)
            if k === nothing                             # e.g. 11 steps from an import: show it, select
                steps_menu.prompt[] = string(p.steps)    # nothing, so every choice fires (also "16")
                steps_menu.i_selected[] == 0 || (steps_menu.i_selected[] = 0)
            else
                steps_menu.i_selected[] == k || (steps_menu.i_selected[] = k)
            end
        end
        for (tb, str) in ((ptempo_tb, pattern_bpm_string(p)), (pswing_tb, pattern_swing_string(p)))   # own tempo and swing
            tb.focused[] || tb.displayed_string[] == str || (tb.stored_string[] = str; tb.displayed_string[] = str)
        end
        for t in 1:NTRACKS
            refresh_row!(t)
        end
    end

    function show_row!(t, on)
        for b in (namebtns[t], mutebtns[t], solobtns[t], swapbtns[t], volsls[t], pitchsls[t], vollbs[t], pitchlbs[t], axes[t])
            set_if_changed!(b.blockscene.visible, on)
        end
        set_if_changed!(axes[t].scene.visible, on)
    end
    function refresh_tracks!()
        for t in 1:NTRACKS
            show_row!(t, t <= track_count(eng.song))         # a taiko song has no ride crash
            tp = eng.song.tracks[t]
            mutebtns[t].buttoncolor[] = tp.mute ? C_MUTE : C_BTN
            solobtns[t].buttoncolor[] = tp.solo ? C_SOLO : C_BTN
            swapbtns[t].buttoncolor[] = tp.swap ? C_ACTIVE : C_BTN
            set_if_changed!(namebtns[t].label, track_label(eng.song, t))   # a taiko song names the drums of the ensemble
        end
    end

    fx_updating = Ref(false)                   # sliders are currently being set from the track
    function refresh_fx!()
        t = fx_track[]
        tp = eng.song.tracks[t]
        fx_updating[] = true
        try
            fx_title.text[] = track_label(eng.song, t)
            for (f, sl) in fx_sliders
                set_close_to!(sl, getfield(tp, f))
            end
            mod_menu.i_selected[] = tp.mod
        finally
            fx_updating[] = false
        end
        for (k, b) in enumerate(namebtns)
            on_fx = has_trackfx(eng.song.tracks[k]) || eng.song.tracks[k].feel != 0
            b.labelcolor[] = on_fx ? C_ACTIVE : C_TEXT
            b.buttoncolor[] = k == t ? C_BTN_A : C_BTN
        end
    end

    function pick_pattern!(i)
        i <= length(eng.song.patterns) || return
        eng.edit_pat = i
        refresh_grid!(); refresh_patbtns!()
    end
    # As many rows of pattern buttons as the song needs (at least one): rows are added below the
    # first and removed again when a song with fewer patterns is loaded.
    function pattern_rows!(n)
        want = pattern_buttons(n)
        have = length(patbtns)
        want == have && return
        with_theme(DM_THEME) do
            while length(patbtns) < want
                i = length(patbtns) + 1
                b = Button(pbar[cld(i, PATROW), 1+mod1(i, PATROW)], label = string(i), width = 27)
                on(_ -> pick_pattern!(i), b.clicks)
                push!(patbtns, b)
            end
        end
        while length(patbtns) > want
            delete!(pop!(patbtns))
        end
        trim!(pbar)
        want > PATROW && rowgap!(pbar, 4)
        # the content of the window has a fixed height: the window grows and shrinks with the rows
        w, h = size(fig.scene)
        resize!(fig, w, h + PATROW_H * (want - have) ÷ PATROW)
        return
    end
    function refresh_patbtns!()
        n = length(eng.song.patterns)
        pattern_rows!(n)
        playing = eng.playing ? eng.shown_pat[] : 0
        for (i, b) in enumerate(patbtns)       # only write what changed: every write relayouts the button
            set_if_changed!(b.buttoncolor, i == eng.edit_pat ? C_ACTIVE : i <= n ? C_BTN : C_PANEL)
            set_if_changed!(b.labelcolor, i == eng.edit_pat ? C_BG : i <= n ? C_TEXT : C_DIM)
            set_if_changed!(b.label, i == playing ? "▸$i" : string(i))
        end
    end

    function refresh_export_info!()
        s = eng.song
        explab.text[] = (s.loop ? "Loop " : "") * "≈ $(fmt_time(song_seconds(s))) min"
    end

    # reset all widgets from `eng.song` (after loading a song or preset)
    function refresh_all!()
        s = eng.song
        set_close_to!(bpm_sl, round(Int, s.bpm))   # same rounding as the guard in on(bpm_sl.value)
        set_close_to!(sw_sl, round(Int, 100s.swing))
        sw_menu.i_selected[] = something(findfirst(o -> o[2] == s.swing_on, SWING_OPTS), 1)
        raster_menu.i_selected[] = something(findfirst(o -> o[2] == s.steps_per_beat, RASTER_OPTS), 1)
        fx_menu.i_selected[] = something(findfirst(==(s.fx), FX_NAMES), 1)
        set_close_to!(fx_sl, s.fxmix); set_close_to!(mst_sl, s.master)
        set_close_to!(hum_sl, round(Int, 100s.human))
        for t in 1:NTRACKS
            set_close_to!(volsls[t], vol_to_db(s.tracks[t].vol))
            set_close_to!(pitchsls[t], round(Int, s.tracks[t].pitch))
        end
        for (f, sl) in orn_sliders; set_close_to!(sl, getfield(s.orn, f)); end
        chain_tb.stored_string[] = chain_string(s.chain); chain_tb.displayed_string[] = chain_string(s.chain)
        name_tb.stored_string[] = s.name; name_tb.displayed_string[] = s.name
        rep_tb.stored_string[] = string(s.repeats); rep_tb.displayed_string[] = string(s.repeats)
        ci_menu.i_selected[] = clamp(s.countin, 0, 4) + 1
        # Set a toggle only on a real change: otherwise Makie's Toggle animates a switch
        # and then shows the wrong state.
        set_toggle!(click_toggle, s.click)
        set_toggle!(mono_toggle, s.mono)
        set_toggle!(swap_toggle, s.swap_lr)
        set_toggle!(loop_toggle, s.loop)
        k = findfirst(==(s.kit), kitnames)
        k !== nothing && select_kit!(k)
        refresh_tracks!(); refresh_grid!(); refresh_patbtns!(); refresh_export_info!(); refresh_fx!(); show_kitgain!()
    end

    song_path(name) = joinpath(song_dir(), safe_song_name(name) * ".toml")
    # first free name: `base`, `base 2`, `base 3`, …
    function unique_name(base)
        name = base; k = 2
        while isfile(song_path(name))
            name = "$base $k"; k += 1
        end
        return name
    end
    pending_overwrite = Ref("")
    function cancel_overwrite!()
        pending_overwrite[] == "" && return
        pending_overwrite[] = ""
        savebtn.label[] = L("Speichern")
        savebtn.buttoncolor[] = C_BTN
        savebtn.labelcolor[] = C_TEXT
    end

    function set_song!(s::Song)
        cancel_overwrite!()
        was = eng.playing
        was && stop!(eng)
        k = kit_index(s, kitnames)
        kit = k === nothing ? eng.kit : get_kit(kits[k])   # load outside the audio lock
        kg = kit_gain(kit.name)
        clear_history!()
        calls = call_samples(s)
        lock(eng.lock) do
            eng.song = s; merge!(eng.calls, calls)
            eng.edit_pat = 1
            s.kit = kit.name
            eng.kit = kit
            eng.kitgain = kg
            apply_fx!(eng)
        end
        refresh_all!()
        was && play!(eng)
    end

    audio_dead = Ref(false)                    # the audio thread has ended (error, device gone)
    # opens the sound card again after the audio thread ended; false if that fails
    function audio_ok!()
        (audio && !eng.running) || return true
        try
            start_audio!(eng)
            audio_dead[] = false
            return true
        catch e
            status[] = L("Audio lässt sich nicht starten: {1}", sprint(showerror, e))
            return false
        end
    end
    function toggle_play()
        if eng.playing
            stop!(eng)
            rec_end!(:stop)
            end_cal!(:stop)
            playbtn.label[] = "▶  Play"
        else
            audio_ok!() || return
            eng.live_countin = ci_toggle.active[]
            play!(eng; from = session.from_bar[])
            playbtn.label[] = "■  Stop"
        end
    end
    session.toggle_play[] = toggle_play
    session.song_mode[] = () -> begin
        eng.songmode && return
        eng.songmode = true
        modebtn.label[] = L("Modus: Song")
    end

    # Transport
    on(_ -> toggle_play(), playbtn.clicks)
    on(modebtn.clicks) do _
        eng.songmode = !eng.songmode
        modebtn.label[] = eng.songmode ? L("Modus: Song") : L("Modus: Pattern")
        eng.playing && play!(eng; from = session.from_bar[])
    end
    on(gc_menu.selection) do sel
        k = findfirst(==(sel), gc_opts)
        k === nothing && return
        m = GC_PAUSE_OPTS[k]
        m == GCPAUSE.minutes && return
        gcpause_set!(m); save_setting!("gc_pause", m)
        status[] = m == 0 ? L("GC-Pause aus.") :
                   L("GC-Pause: Speicherbereinigung beim Abspielen bis zu {1} min angehalten.", m)
    end
    on(bpm_sl.value) do v
        v == eng.song.bpm || cur_pattern().bpm == 0 ||
            (status[] = L("Song-Tempo {1} BPM. Pattern {2} hat ein eigenes Tempo ({3} BPM, Feld „Tempo“ in der Pattern-Zeile) und bleibt dabei.",
                          round(Int, v), eng.edit_pat, round(Int, cur_pattern().bpm)))
        round(Int, eng.song.bpm) == v || (eng.song.bpm = v)   # loading 120.5 BPM keeps it
        refresh_export_info!()
        str = string(v)
        bpm_tb.stored_string[] == str || (bpm_tb.stored_string[] = str)
        bpm_tb.focused[] || bpm_tb.displayed_string[] == str || (bpm_tb.displayed_string[] = str)
    end
    on(bpm_tb.stored_string) do str             # typed tempo -> slider (which sets the song)
        valid_bpm(str) || return
        v = parse_bpm(str)
        bpm_sl.value[] == v || set_close_to!(bpm_sl, v)
    end
    on(sw_sl.value) do v
        v == round(Int, 100eng.song.swing) || cur_pattern().swing == 0 ||
            (status[] = L("Swing des Songs {1} %. Pattern {2} hat einen eigenen Swing ({3}, Feld „Swing“ in der Pattern-Zeile) und bleibt dabei.",
                          v, eng.edit_pat, pattern_swing_string(cur_pattern())))
        # 67 % = exact triplet; a song value that rounds to the slider position stays (0.625, 2/3)
        round(Int, 100eng.song.swing) == v || (eng.song.swing = v == 67 ? 2 / 3 : v / 100)
        sw_lab.text[] = "$v%"
        refresh_export_info!()
    end
    on(sw_menu.selection) do sel
        sel === nothing && return
        eng.song.swing_on = SWING_OPTS[findfirst(==(sel), sw_opts)][2]
        refresh_export_info!()
    end
    on(raster_menu.selection) do sel
        sel === nothing && return
        old = eng.song.steps_per_beat
        new = RASTER_OPTS[findfirst(==(sel), raster_opts)][2]
        eng.song.steps_per_beat = new
        # when switching between straight and triplet grids, reset to neutral swing
        if (old in (3, 6)) != (new in (3, 6)) && eng.song.swing == default_swing(old)
            eng.song.swing = default_swing(new)
            set_close_to!(sw_sl, round(Int, 100eng.song.swing))
        end
        refresh_grid!(); refresh_export_info!()
    end
    on(kit_menu.pick) do (sel, load)
        if load                                           # "Name (download, size)": build in background, the kit stays
            kit_building(sel) ? (status[] = L("Kit {1} wird schon geladen.", sel)) :
                fetch_kit!(sel, kit_post(session), _ -> (session.kits_changed[] = true))
            return
        end
        k = findfirst(==(sel), kitnames)
        k === nothing && return
        kit = get_kit(kits[k])                            # load outside the audio lock
        kg = kit_gain(kit.name)
        lock(eng.lock) do
            eng.kit = kit
            eng.kitgain = kg
        end
        eng.song.kit = kit_menu.shown[] = sel
        show_kitgain!()
    end
    # kit gain: takes effect at once, stored per kit (in the settings) once the slider rests
    kg_sync = Ref(false)                                  # true while the slider follows a kit change
    kg_edit = Ref(0)
    function show_kitgain!()
        kg_sync[] = true
        set_close_to!(kg_sl, eng.kitgain)
        kg_sync[] = false
    end
    on(kg_sl.value) do v
        kg_sync[] && return
        eng.kitgain = Float32(v)
        n = kg_edit[] += 1
        name = eng.song.kit
        status[] = L("Gain für Kit {1}: {2} dB", name, v > 0 ? round(20log10(v), digits = 1) : "-∞")
        @async (sleep(0.6); kg_edit[] == n && set_kit_gain!(name, v))
    end
    on(fx_menu.selection) do sel
        sel === nothing && return
        eng.song.fx = sel; apply_fx!(eng)
    end
    on(v -> (eng.song.fxmix = v; apply_fx!(eng)), fx_sl.value)
    on(v -> (eng.song.master = v), mst_sl.value)
    on(hum_sl.value) do v
        round(Int, 100eng.song.human) == v && return          # loading a song sets the slider, no message
        eng.song.human = v / 100
        status[] = L("Human {1} %: jeder Schlag streut bis ±{2} dB und ±{3} ms", v,
                     round(v / 100 * HUMAN_CUT * HUMAN_DB, digits = 1), round(Int, v / 100 * HUMAN_CUT * HUMAN_MS))
    end

    # MIDI recording (src/midi.jl): the reader thread collects the hits, `tick!` writes them into
    # the playing pattern here on the main thread
    midi_cfg = Ref(midi_config())
    midi_names() = audio ? midi_inputs() : String[]       # no MIDI without audio (precompile, tests)
    midi_sync = Ref(false)                                # menu is being set from code
    rec = session.rec                                     # kept across rebuilds (language switch)
    cal = session.cal
    function midi_options!(names)
        cur = session.midi[]
        opts = vcat([midi_off], names)
        cur === nothing || cur.name in opts || push!(opts, cur.name)
        midi_sync[] = true
        try
            opts == midi_menu.options[] || (midi_menu.options[] = opts)
            k = cur === nothing ? 1 : something(findfirst(==(cur.name), opts), 1)
            midi_menu.i_selected[] == k || (midi_menu.i_selected[] = k)
        finally
            midi_sync[] = false
        end
    end
    function midi_open!(name)                             # "" = off; true if open
        close_midi!(session.midi[]); session.midi[] = nothing
        name == "" && return false
        midi_cfg[] = midi_config()
        session.midi[] = open_midi(name; cfg = midi_cfg[], pads = eng.pads, monitor = session.midi_monitor)
        return session.midi[] !== nothing
    end
    on(midi_menu.is_open) do open                         # devices may be plugged in meanwhile
        open && midi_options!(midi_names())
    end
    on(midi_menu.selection) do sel
        (sel === nothing || midi_sync[]) && return
        name = sel == midi_off ? "" : sel
        cur = session.midi[]
        cur === nothing && name == "" && return
        ok = midi_open!(name)                             # a new choice; ↻ reopens the current input
        (ok || name == "") && save_setting!("midi_device", name)
        status[] = name == "" ? L("MIDI-Eingang aus.") :
                   ok ? L("MIDI-Eingang: {1}. Jeder Schlag erscheint hier, „Aufnahme“ trägt ihn ins Pattern ein.", name) :
                        L("MIDI-Eingang „{1}“ lässt sich nicht öffnen.", name)
        ok || midi_options!(midi_names())
    end
    on(midi_rf.clicks) do _                               # search again, reread the settings
        cur = session.midi[]
        name = cur === nothing ? "" : cur.name
        close_midi!(cur); session.midi[] = nothing
        midi_cfg[] = midi_config()
        names = midi_names()
        name in names && midi_open!(name)
        midi_options!(names)
        status[] = isempty(names) ? L("Kein MIDI-Eingang gefunden (TD-27: USB-Treiber auf GENERIC stellen, siehe Docs → MIDI).") :
                                    L("MIDI-Eingänge: {1}", join(names, ", "))
    end
    # MIDI output (src/midi.jl, SeqOut): Play sends pattern or song to a drum module instead of the
    # kit; each device is listed twice, with notes and clock, or clock only (the kit plays)
    out_names() = audio ? midi_outputs() : String[]
    clock_label(name) = name * " · " * L("nur Clock")
    out_sync = Ref(false)
    function out_options!(names)
        cur = session.midi_out[]
        isempty(cur) || cur in names || (names = vcat(names, [cur]))
        opts = vcat([midi_off], [x for n in names for x in (n, clock_label(n))])
        out_sync[] = true
        try
            opts == out_menu.options[] || (out_menu.options[] = opts)
            sel = isempty(cur) ? midi_off : eng.seqout.notes ? cur : clock_label(cur)
            k = something(findfirst(==(sel), opts), 1)
            out_menu.i_selected[] == k || (out_menu.i_selected[] = k)
        finally
            out_sync[] = false
        end
    end
    function out_open!(name)                              # "" = off; true if open
        ok = seq_out_open!(eng.seqout, eng.lock, name)
        session.midi_out[] = ok ? String(name) : ""
        session.midi_out_err[] = 0
        return ok
    end
    gs_hint(name) = occursin(r"wavetable|microsoft"i, name) ?
        "  " * L("Hinweis: „{1}“ ist ein Klangerzeuger von Windows und klingt über das Standardgerät von Windows, nicht über den Audio-Ausgang von DrumMachine.", name) : ""
    out_msg(name) = (eng.seqout.notes ?
        L("MIDI-Ausgang: {1}. Play schickt Pattern und Song an dieses Gerät, der Kit-Klang schweigt. Klick des Moduls: Sync Mode EXTERNAL, Clock Source USB MIDI.", name) :
        L("MIDI-Ausgang: {1}, nur Clock. Das Pattern spielt der Kit-Klang, das Modul bekommt nur das Tempo für seinen Klick (Sync Mode EXTERNAL, Clock Source USB MIDI).", name)) * gs_hint(name)
    on(out_menu.is_open) do open
        open && out_options!(out_names())
    end
    on(out_menu.selection) do sel
        (sel === nothing || out_sync[]) && return
        names = out_names()
        isempty(session.midi_out[]) || session.midi_out[] in names || push!(names, session.midi_out[])
        k = findfirst(n -> sel == clock_label(n), names)
        name = sel == midi_off ? "" : k === nothing ? String(sel) : names[k]
        notes = k === nothing
        if name == session.midi_out[]                     # same device: only the mode changes
            (name == "" || notes == eng.seqout.notes) && return
            lock(() -> (eng.seqout.notes = notes), eng.lock)
            save_setting!("midi_out_mode", notes ? "notes" : "clock")
            status[] = out_msg(name)
            return
        end
        lock(() -> (eng.seqout.notes = notes), eng.lock)
        ok = out_open!(name)
        (ok || name == "") && save_setting!("midi_out_device", name)
        name == "" || save_setting!("midi_out_mode", notes ? "notes" : "clock")
        status[] = name == "" ? L("MIDI-Ausgang aus, Play spielt wieder den Kit-Klang.") :
                   ok ? out_msg(name) : L("MIDI-Ausgang „{1}“ lässt sich nicht öffnen.", name)
        out_options!(out_names())
    end
    on(kit_tb.stored_string) do str                       # kit of the module: program change
        str === nothing && return
        k = module_kit(str)
        (k === nothing || k == 0 == eng.seqout.kit) && return   # empty field left without a change
        save_setting!("midi_out_kit", k)
        if k == 0
            eng.seqout.kit = 0
            status[] = L("Kit des Moduls: keine Umschaltung, das Modul behält sein Kit.")
        elseif isempty(session.midi_out[])
            eng.seqout.kit = k
            status[] = L("Kit {1} des Moduls wird gewählt, sobald ein MIDI-Ausgang offen ist.", k)
        else
            ok = seq_program!(eng.seqout, k)
            status[] = ok ? L("Kit {1} am Modul gewählt (Program Change, Kanal 10). Es gilt auch für deine Pads.", k) :
                            L("MIDI-Ausgang „{1}“ antwortet nicht.", session.midi_out[])
        end
    end
    on(kit_tb.focused) do f                               # also without Enter
        f || commit_field!(kit_tb, valid_module_kit)
    end
    on(lvl_sl.value) do v
        lvl_lb.text[] = "$v %"
        eng.seqout.gain == v / 100 && return
        eng.seqout.gain = v / 100
        save_setting!("midi_out_level", v)
        status[] = L("MIDI-Pegel {1} %: Anschlagstärke der gesendeten Noten, dein eigenes Spiel bleibt gleich laut.", v)
    end
    on(mon_toggle.active) do v
        session.midi_monitor[] = v
        status[] = v ? L("Mithören an: jeder Schlag spielt auch den Kit-Klang, verzögert um den Audio-Puffer.") :
                       L("Mithören aus.")
    end
    # recording into a new song (src/midi.jl, src/record_gui.jl): *● Aufnahme* opens the window,
    # *Start* there puts the song aside and plays an empty pattern with click; from the first hit on
    # every bar is recorded; a pause or Stop ends it, the result window offers to load the new song
    rec_take() = session.rec_take[]
    function rec_label()
        r = rec_take()
        r === nothing && return L("● Aufnahme")
        return rec_phase(r) == :wait ? "■ " * L("Aufnahme: warte") : "■ " * L("Takt {1}", rec_bars(r))
    end
    function rec_open!()
        if session.midi[] === nothing
            status[] = L("Aufnahme: erst einen MIDI-Eingang wählen (Menü MIDI).")
            return
        end
        w = session.rec_win[]
        again = w !== nothing && isopen(w)
        # window open: to the front and the next take right away; where a window cannot be raised
        # (Wayland) it is opened anew, which brings it to the front (it holds no state of its own)
        again && raise_window!(w) && return rec_begin!()
        again && (session.rec_win[] = nothing; close(w))
        session.rec_setup[] === nothing &&
            (session.rec_setup[] = RecSetup(eng.song.bpm, eng.song.steps_per_beat,
                                            clamp(cur_pattern().steps ÷ eng.song.steps_per_beat, extrema(REC_BEATS)...)))
        if audio
            me = Ref{Any}(nothing)
            me[] = show_rec_live(session.rec_setup[], rec_take; start! = rec_begin!, stop! = () -> rec_end!(:stop),
                                 closed! = () -> session.rec_win[] === me[] && (session.rec_win[] = nothing; rec_end!(:stop)))
            session.rec_win[] = me[]
        end
        again && return rec_begin!()
        status[] = L("Aufnahmefenster: Tempo, Raster und Takt wählen, dann Start.")
    end
    function rec_begin!()
        rec_take() === nothing || return
        session.midi[] === nothing && return rec_open!()
        audio_ok!() || return
        end_cal!(:stop)
        eng.playing && stop!(eng)
        su = session.rec_setup[]
        su === nothing && (su = session.rec_setup[] = RecSetup(eng.song.bpm, eng.song.steps_per_beat, 4))
        steps = rec_steps(su)
        rs = Song(; name = L("Aufnahme"), bpm = su.bpm, steps_per_beat = su.spb, patterns = [Pattern(steps)],
                  click = true, kit = eng.song.kit)
        session.cal_prev[] = (eng.song, eng.edit_pat, rs)        # put aside, back after the take
        set_song!(rs)
        t0 = lock(eng.lock) do
            eng.speed = 1.0                                      # a take runs at its own tempo, not at a practice tempo
            start_seq!(eng, [-1], 1)
            eng.next_step_at
        end
        session.rec_take[] = RecTake(su.bpm, su.spb, steps, t0, time(); maxbars = su.bars)
        rec[] = true
        recbtn.buttoncolor[] = C_MUTE
        recbtn.label[] = rec_label()
        playbtn.label[] = "■  Stop"
        logev("recording started"; bpm = su.bpm, steps_per_beat = su.spb, steps, bars = su.bars)
        status[] = L("Aufnahme: der Klick läuft, aufgenommen wird ab deinem ersten Schlag; {1} s Pause beenden die Aufnahme.",
                     round(Int, REC_IDLE_S))
    end
    function rec_end!(reason::Symbol)
        r = rec_take()
        r === nothing && return
        session.rec_take[] = nothing
        rec[] = false
        eng.playing && stop!(eng)
        playbtn.label[] = "▶  Play"
        recbtn.buttoncolor[] = C_BTN
        recbtn.label[] = L("● Aufnahme")
        restore_cal_song!()
        logev("recording ended"; reason, hits = length(r.hits), bars = rec_bars(r))
        if isempty(r.hits)
            status[] = reason == :timeout ? L("Aufnahme beendet: {1} min kein Schlag.", round(Int, CAL_WAIT_S / 60)) :
                                            L("Aufnahme beendet, es wurde nichts gespielt.")
            return
        end
        song, info = rec_song(r; name = L("Aufnahme") * " " * Libc.strftime("%Y-%m-%d %H-%M", time()), kit = eng.song.kit)
        undo! = rec_load!(song, info, reason)
        session.rec_result[] = (song = song, info = info, undo! = undo!)
        audio && show_rec_result(song, info; undo!)
    end
    # loads the recording as the song; returns the function that brings the previous song back
    function rec_load!(song::Song, info, reason::Symbol)
        prev, prev_path, prev_pat = eng.song, edit_path[], eng.edit_pat
        bk = joinpath(log_dir(), "vor_aufnahme.toml")             # the song before, in case it was not saved
        ok = try
            save_song(bk, prev); true
        catch e
            @warn "Song could not be backed up before loading the recording" path = bk exception = e
            false
        end
        set_song!(song)
        set_edit!("")
        logev("recording loaded"; reason, bars = info.bars, patterns = info.patterns, backup = ok ? bk : "")
        status[] = (reason == :pause ? L("Spielpause: Aufnahme beendet.") : L("Aufnahme beendet.")) * " " *
                   L("Als Song geladen: {1} Takte, {2} Pattern. Mit „Speichern“ sichern.", info.bars, info.patterns) *
                   (ok ? "  " * L("Vorheriger Song gesichert: {1}", home_path(bk)) : "")
        return function ()
            eng.song === song || return                             # another song was loaded meanwhile
            set_song!(prev)
            eng.edit_pat = clamp(prev_pat, 1, length(prev.patterns))
            set_edit!(prev_path)
            refresh_all!()
            session.rec_result[] = nothing
            logev("recording undone")
            status[] = L("Rückgängig: dein vorheriger Song ist wieder geladen.")
        end
    end
    session.rec_api[] = (open! = rec_open!, begin! = rec_begin!, end! = rec_end!)
    # calibration ("Einmessen"): the pattern "Einmessen" replaces the song while the take runs; the
    # hits are compared with the levels in the grid (src/midi.jl). The take ends with Stop or after
    # a pause in playing; the result window then offers to apply the thresholds and the timing.
    cal_take() = session.cal_take[]
    function cal_label()
        c = cal_take()
        c === nothing && return L("Einmessen")
        ph = cal_phase(c, time())
        return "■ " * (ph == :wait ? L("Einmessen: warte") : ph == :warmup ? L("Einspielen …") :
                       L("Messung") * " · $(count(h -> h.measured, c.hits))")
    end
    function set_cal!(v::Bool)
        cal[] == v && return
        cal[] = v
        calbtn.buttoncolor[] = v ? C_MUTE : C_BTN
        if !v
            w = session.cal_win[]
            w === nothing || (isopen(w) && close(w))
            session.cal_win[] = nothing
            restore_cal_song!()
        end
        calbtn.label[] = v ? cal_label() : L("Einmessen")
    end
    # the user's song comes back after calibrating, unless another song was loaded meanwhile
    function restore_cal_song!()
        cp = session.cal_prev[]
        cp === nothing && return
        session.cal_prev[] = nothing
        eng.song === cp[3] || return
        set_song!(cp[1])
        eng.edit_pat = clamp(cp[2], 1, length(cp[1].patterns))
        refresh_all!()
    end
    function cal_apply!(res::CalResult)
        logev("calibration applied"; levels = Dict(TRACK_IDS[t] => v for (t, v) in res.levels), offset_ms = res.offset)
        res.offset === nothing || save_setting!("midi_offset_ms", res.offset)
        midi_cfg[] = isempty(res.levels) ? midi_config() : save_midi_levels!(res.levels)
        m = session.midi[]
        m === nothing || (m.cfg = midi_cfg[])
        session.cal_result[] = nothing
        lv = join(["$(track_label(eng.song, t)) $g/$a" for (t, (g, a)) in sort!(collect(res.levels))], ", ")
        status[] = L("Einmessen übernommen: {1}", isempty(lv) ? L("Grenzen unverändert") : lv) *
                   (res.offset === nothing ? "" : "  ·  midi_offset_ms = $(res.offset)")
    end
    function cal_discard!()
        logev("calibration discarded")
        session.cal_result[] = nothing
        status[] = L("Einmessen verworfen, nichts geändert.")
    end
    # ends the take: stop, song back, evaluate, show the result
    function end_cal!(reason::Symbol)
        cal[] || return
        c = cal_take()
        eng.playing && stop!(eng)
        playbtn.label[] = "▶  Play"
        set_cal!(false)
        session.cal_take[] = nothing
        c === nothing && return
        res = cal_result(c, midi_cfg[])
        logev("calibration ended"; reason, hits = length(c.hits), measured = length(res.hits),
              per_track = Dict(TRACK_IDS[t] => count(h -> h.track == t, res.hits) for t in unique(h.track for h in res.hits)),
              median_ms = round(res.median_ms; digits = 1), levels = Dict(TRACK_IDS[t] => v for (t, v) in res.levels),
              offset_ms = res.offset)
        if isempty(res.hits)
            status[] = reason == :timeout ? L("Einmessen beendet: {1} min kein Schlag.", round(Int, CAL_WAIT_S / 60)) :
                       L("Einmessen beendet: noch nichts gemessen (die ersten {1} Takte sind zum Einspielen).", CAL_WARMUP_BARS)
            return
        end
        session.cal_result[] = (res = res, apply! = () -> cal_apply!(res), discard! = cal_discard!)
        status[] = (reason == :pause ? L("Spielpause: Messung beendet.") : L("Messung beendet.")) * " " *
                   L("{1} Schläge, Ergebnis im Fenster.", length(res.hits))
        audio && show_cal_result(res; session.cal_result[].apply!, session.cal_result[].discard!,
                                          label = t -> track_label(eng.song, t))
    end
    on(calbtn.clicks) do _
        cal[] && return end_cal!(:stop)
        if session.midi[] === nothing
            status[] = L("Einmessen: erst einen MIDI-Eingang wählen (Menü MIDI).")
            return
        end
        audio_ok!() || return
        rec_end!(:stop)
        eng.playing && stop!(eng)
        cs = preset("Einmessen")
        cs.kit = eng.song.kit
        session.cal_prev[] = (eng.song, eng.edit_pat, cs)
        set_song!(cs)
        lock(() -> (eng.speed = 1.0), eng.lock)                  # measured at the written tempo
        p = cs.patterns[1]
        c = CalTake(time(), CAL_WARMUP_BARS * bar_seconds(cs, p))
        session.cal_take[] = c
        logev("calibration started"; warmup_s = round(c.warmup; digits = 1))
        set_cal!(true)
        record_play!(eng)
        playbtn.label[] = "■  Stop"
        if audio
            title = L("Pattern „Einmessen“, {1} BPM", round(Int, pattern_bpm(cs, p)))
            session.cal_win[] = show_cal_live(c, cal_tracks(p), midi_cfg[]; title, label = t -> track_label(eng.song, t))
        end
        status[] = L("Einmessen: das Pattern läuft. Nach dem ersten Schlag {1} Takte einspielen, dann wird gemessen; {2} s Pause beenden die Messung.",
                     CAL_WARMUP_BARS, round(Int, CAL_IDLE_S))
    end
    on(recbtn.clicks) do _
        rec_take() === nothing ? rec_open!() : rec_end!(:stop)
    end
    # shows a MIDI hit and, while recording, writes it into the pattern that was heard
    function midi_hit!(h)
        cfg = midi_cfg[]
        t = get(cfg.map, h.note, 0)
        t == 0 || (t = song_track(eng.song, t))
        if t == 0
            status[] = L("MIDI: Note {1} (Velocity {2}) ist keiner Spur zugeordnet, siehe [midi_map] in Docs → MIDI.", h.note, h.vel)
            return
        end
        lv = velocity_level(h.vel, cfg, t)
        msg = L("MIDI: {1} · Note {2} · Velocity {3}", track_label(eng.song, t), h.note, h.vel)
        if cal[] && eng.playing && cal_take() !== nothing
            tgt = lock(eng.lock) do
                ts, pos, bars, lat, steps = clock_snapshot(eng.clock)
                hs = heard_sample(ts, pos, h.t, hit_delay(lat, cfg.offset_ms))
                hs === nothing ? nothing : record_step(eng.song, eng.seq, eng.loop_from, eng.edit_pat, bars, hs, steps)
            end
            if tgt !== nothing
                k, s, off = tgt
                tw = cal_target(eng.song.patterns[k], t, s)
                if tw !== nothing
                    cal_add!(cal_take(), time(), tw[1], h.vel, tw[2], 1000off / SR)
                    msg *= "  →  " * cal_label() * " ($(_signed_ms(1000off / SR)) ms)"
                end
            end
        elseif rec[] && eng.playing && rec_take() !== nothing
            hs = lock(eng.lock) do
                ts, pos, _, lat, _ = clock_snapshot(eng.clock)
                heard_sample(ts, pos, h.t, hit_delay(lat, cfg.offset_ms))
            end
            x = hs === nothing ? nothing : rec_add!(rec_take(), time(), hs, t, h.vel, lv)
            x === nothing || (msg *= L("  →  Takt {1}, Step {2} ({3} ms)", rec_bars(rec_take()), x.step, _signed_ms(x.ms)))
        end
        status[] = msg
    end
    midi_msg = ""
    if audio && session.midi[] === nothing                 # reopen the input of the last session
        dev = string(get(load_settings(), "midi_device", ""))
        if dev != ""
            midi_msg = dev in midi_names() ? (midi_open!(dev) ? L("MIDI-Eingang: {1}", dev) : L("MIDI-Eingang „{1}“ lässt sich nicht öffnen.", dev)) :
                       L("MIDI-Gerät „{1}“ nicht gefunden, im MIDI-Menü wählen oder ↻ drücken.", dev)
        end
    end
    midi_options!(midi_names())
    if audio && isempty(session.midi_out[])                # reopen the output of the last session
        dev = string(get(load_settings(), "midi_out_device", ""))
        if dev != ""
            m = dev in out_names() ? (out_open!(dev) ? L("MIDI-Ausgang: {1}", eng.seqout.notes ? dev : clock_label(dev)) :
                                      L("MIDI-Ausgang „{1}“ lässt sich nicht öffnen.", dev)) :
                L("MIDI-Ausgang „{1}“ nicht gefunden, im Menü Ausgang wählen.", dev)
            midi_msg = isempty(midi_msg) ? m : midi_msg * "  ·  " * m
        end
    end
    out_options!(out_names())

    # Tracks
    for t in 1:NTRACKS
        on(mutebtns[t].clicks) do _
            eng.song.tracks[t].mute = !eng.song.tracks[t].mute; refresh_tracks!()
        end
        on(solobtns[t].clicks) do _
            eng.song.tracks[t].solo = !eng.song.tracks[t].solo; refresh_tracks!()
        end
        on(swapbtns[t].clicks) do _
            tp = eng.song.tracks[t]
            tp.swap = !tp.swap; refresh_tracks!()
            status[] = tp.swap ? L("{1}: links und rechts getauscht.", track_label(eng.song, t)) :
                                 L("{1}: Stereo-Position wie im Kit.", track_label(eng.song, t))
            !eng.playing && try_put!(eng.pads, (t, 2))
        end
        on(volsls[t].value) do d                 # dB -> linear; unchanged position keeps the exact value
            tp = eng.song.tracks[t]
            vol_to_db(tp.vol) == d || (tp.vol = db_to_vol(d))
        end
        on(pitchsls[t].value) do v               # semitones; a loaded song (same rounding) stays exact
            tp = eng.song.tracks[t]
            round(Int, tp.pitch) == v && return
            tp.pitch = v
            status[] = L("{1}: Tonhöhe {2} Halbtöne.", track_label(eng.song, t), pitch_label(v))
            !eng.playing && try_put!(eng.pads, (t, 2))
        end
    end
    # Track effects
    for (f, sl) in fx_sliders
        on(sl.value) do v
            fx_updating[] && return
            tp = eng.song.tracks[fx_track[]]
            lock(eng.lock) do
                setfield!(tp, f, Float32(v))
            end
            f in (:eq_low, :eq_mid, :eq_high, :feel) && refresh_fx!()     # "track has effects" indicator
            f == :feel && (status[] = v == 0 ? L("Feel {1}: genau im Raster.", track_label(eng.song, fx_track[])) :
                L("Feel {1}: {2}, jeder Schlag der Spur {3}.", track_label(eng.song, fx_track[]), feel_fmt(v),
                  v > 0 ? L("später (laid back)") : L("früher (treibend)")))
        end
    end
    on(mod_menu.selection) do sel
        (sel === nothing || fx_updating[]) && return
        k = findfirst(==(sel), mod_opts)
        k === nothing && return
        tp = eng.song.tracks[fx_track[]]
        tp.mod == k && return
        lock(eng.lock) do
            set_mod!(tp, MOD_NAMES[k])
        end
        refresh_fx!()
        k == 1 || (status[] = L("{1} auf {2} – Mix, Rate, Tiefe und Feedback einstellbar.", sel, track_label(eng.song, fx_track[])))
    end
    on(fx_reset.clicks) do _
        tp = eng.song.tracks[fx_track[]]
        d = TrackParams()
        lock(eng.lock) do
            for f in (:feel, :eq_low, :eq_mid, :eq_midf, :eq_high, :mod, :mod_mix, :mod_rate, :mod_depth, :mod_fb)
                setfield!(tp, f, getfield(d, f))
            end
        end
        refresh_fx!()
    end

    # Patterns
    for (i, b) in enumerate(patbtns)
        on(_ -> pick_pattern!(i), b.clicks)
    end
    # Undo/redo of the pattern editor: snapshots of patterns, chain and edit pattern, taken before
    # each change. Loading a song or preset starts a new history.
    undo_stack = Tuple{Vector{Pattern},Vector{Int},Int}[]
    redo_stack = Tuple{Vector{Pattern},Vector{Int},Int}[]
    snapshot() = (copy.(eng.song.patterns), copy(eng.song.chain), eng.edit_pat)
    clear_history!() = (empty!(undo_stack); empty!(redo_stack); nothing)
    function remember!()
        push!(undo_stack, snapshot())
        length(undo_stack) > UNDO_MAX && popfirst!(undo_stack)
        empty!(redo_stack)
        return
    end
    function restore!(st)
        pats, chain, k = st
        s = eng.song
        lock(eng.lock) do
            s.patterns = copy.(pats); s.chain = copy(chain)
            is_taiko(s) && move_ride_crash!(s)                   # the state may be older than the change to taiko
            n = length(s.patterns)
            eng.edit_pat = clamp(k, 1, n)
            eng.seq = [p > n ? -1 : p for p in eng.seq]          # a pattern that is gone: the edit pattern
            eng.pat > n && (eng.pat = eng.edit_pat)
        end
        chain_tb.stored_string[] = chain_string(s.chain); chain_tb.displayed_string[] = chain_string(s.chain)
        refresh_grid!(); refresh_patbtns!(); refresh_export_info!()
    end
    function undo!()
        isempty(undo_stack) && (status[] = L("Nichts rückgängig zu machen."); return)
        push!(redo_stack, snapshot())
        restore!(pop!(undo_stack))
        status[] = L("Rückgängig ({1} weitere Schritte).", length(undo_stack))
    end
    function redo!()
        isempty(redo_stack) && (status[] = L("Nichts zu wiederholen."); return)
        push!(undo_stack, snapshot())
        restore!(pop!(redo_stack))
        status[] = L("Wiederholt ({1} weitere Schritte).", length(redo_stack))
    end
    # replaces the content of the shown pattern by `q` (same object, so the engine keeps it)
    function set_pattern!(q::Pattern)
        cur = cur_pattern()
        lock(eng.lock) do
            cur.steps = q.steps; cur.bpm = q.bpm; cur.swing = q.swing
            copyto!(cur.grid, q.grid); copyto!(cur.orn, q.orn); copyto!(cur.cond, q.cond)
            cur.calls = copy(q.calls)
        end
        refresh_grid!(); refresh_export_info!()
    end
    function copy_pattern!()
        txt = pattern_text(cur_pattern())
        PATTERN_CLIP[] = txt
        set_clipboard_text(session.screen[], txt)       # without one, Ctrl+V still works in the program
        status[] = L("Pattern {1} kopiert – mit Strg+V in ein anderes Pattern oder einen anderen Song einfügen.", eng.edit_pat)
    end
    # Ctrl+V: a pattern goes into the shown pattern, a drum JSON, a score or taiko syllables become a new song
    function paste!()
        txt = clipboard_text(session.screen[])
        q = pattern_from_text(txt)
        q === nothing && (is_drum_json(txt) || is_musicca_link(txt) || is_musicxml(txt) || is_syllables(txt)) && return paste_import!()
        q === nothing && (q = pattern_from_text(PATTERN_CLIP[]))   # no pattern in the system clipboard
        q === nothing && return paste_import!()
        remember!(); set_pattern!(q)
        status[] = L("Pattern eingefügt in Pattern {1} – Strg+Z macht es rückgängig.", eng.edit_pat)
    end
    function edit_action!(a::Symbol)
        p = cur_pattern()
        if a == :undo
            undo!()
        elseif a == :redo
            redo!()
        elseif a == :copy
            copy_pattern!()
        elseif a == :paste
            paste!()
        elseif a == :double
            q = double_pattern(p)
            q === nothing && (status[] = L("Verdoppeln geht bis 16 Steps (höchstens {1} Steps pro Pattern).", MAXSTEPS); return)
            remember!(); set_pattern!(q)
            status[] = L("Pattern {1}: {2} Steps, die zweite Hälfte ist eine Kopie zum Abwandeln.", eng.edit_pat, q.steps)
        elseif a in (:left, :right)
            remember!(); set_pattern!(shift_pattern(p, a == :left ? -1 : 1))
        elseif a == :clear
            remember!()
            fill!(p.grid, 0x00); fill!(p.orn, 0x00); fill!(p.cond, 0x00); empty!(p.calls); refresh_grid!()
        end
    end
    on(edit_menu.selection) do sel
        sel === nothing && return
        k = findfirst(==(sel), edit_menu.options[])
        edit_menu.i_selected[] = 0                     # the same entry can be chosen again
        k === nothing && return
        if k <= length(EDIT_ACTIONS)
            edit_action!(EDIT_ACTIONS[k][2])
        else
            v = k - length(EDIT_ACTIONS)
            from = eng.edit_pat
            add_pattern!(make_variation(cur_pattern(), eng.song.steps_per_beat, v))
            length(eng.song.patterns) > from &&
                (status[] = L("Variation „{1}“ in Pattern {2}. Kette z. B. \"{3} {2}\".", L(VARIATIONS[v][1]), eng.edit_pat, from))
        end
    end

    function add_pattern!(p::Pattern)
        if length(eng.song.patterns) >= MAXPATTERNS
            status[] = L("Maximal {1} Patterns.", MAXPATTERNS)
            return
        end
        remember!()
        lock(eng.lock) do
            push!(eng.song.patterns, p)
        end
        eng.edit_pat = length(eng.song.patterns)
        refresh_grid!(); refresh_patbtns!()
        status[] = L("Pattern {1} angelegt. Für Song/Export in die Kette eintragen (z. B. \"1x3 {1}\").", eng.edit_pat)
    end
    on(_ -> add_pattern!(copy(cur_pattern())), addcopy.clicks)
    on(_ -> add_pattern!(Pattern(cur_pattern().steps)), addempty.clicks)
    # Fill: new pattern from the current one, last beats as a fill. Clicking again on the
    # (unchanged) fill pattern tries the next style.
    fill_src = Ref{Union{Nothing,Pattern}}(nothing)   # groove the fill was made from
    fill_pat = Ref{Union{Nothing,Pattern}}(nothing)   # last generated fill (to recognize it)
    fill_style = Ref(1)
    fill_from = Ref(1)                                # number of the source pattern (for the chain hint)
    on(fillbtn.clicks) do _
        s = eng.song
        cur = cur_pattern()
        if fill_pat[] === cur && fill_src[] !== nothing && cur.grid == make_fill(fill_src[], s.steps_per_beat, fill_style[]).grid
            fill_style[] += 1
            q = make_fill(fill_src[], s.steps_per_beat, fill_style[])
            remember!()
            lock(eng.lock) do
                cur.steps = q.steps
                copyto!(cur.grid, q.grid); copyto!(cur.orn, q.orn)
            end
            refresh_grid!()
        else
            length(s.patterns) >= MAXPATTERNS && (status[] = L("Maximal {1} Patterns.", MAXPATTERNS); return)
            fill_src[] = copy(cur)
            fill_style[] = 1
            add_pattern!(make_fill(cur, s.steps_per_beat, 1))
            fill_pat[] = cur_pattern()
            fill_from[] = something(findfirst(p -> p === cur, s.patterns), 1)
        end
        n = eng.edit_pat
        status[] = L("Fill „{1}“ in Pattern {2} – nochmal „+ Fill“ für den nächsten Stil. Kette z. B. \"{3}x3 {2}\".",
                     L(fill_name(fill_style[])), n, fill_from[])
    end
    on(delbtn.clicks) do _
        s = eng.song
        length(s.patterns) <= 1 && return
        k = eng.edit_pat
        remember!()
        lock(eng.lock) do
            deleteat!(s.patterns, k)
            s.chain = [i > k ? i - 1 : i for i in s.chain if i != k]
            isempty(s.chain) && push!(s.chain, 1)
            eng.edit_pat = clamp(k, 1, length(s.patterns))
            # running sequence and bar: same remap as the chain, the deleted pattern becomes the
            # edit pattern (-1); count-in (0) and edit pattern stay, the length too (seqpos, loop_from)
            eng.seq = [p > k ? p - 1 : p == k ? -1 : p for p in eng.seq]
            eng.pat > k ? (eng.pat -= 1) : eng.pat == k && (eng.pat = eng.edit_pat)
        end
        chain_tb.stored_string[] = chain_string(s.chain); chain_tb.displayed_string[] = chain_string(s.chain)
        refresh_grid!(); refresh_patbtns!(); refresh_export_info!()
    end
    on(steps_menu.selection) do sel
        sel === nothing && return
        n = parse(Int, sel)
        p = cur_pattern()
        p.steps == n && return
        remember!()
        p.steps = n
        refresh_grid!(); refresh_export_info!()
    end
    # Field with an own value of the pattern (tempo, swing): `read` gives the value of a text or
    # `nothing`, `show` the text of a pattern, `say` the line for the status.
    # The field belongs to the pattern shown when it was clicked: in song mode the grid may move on
    # to the next pattern while typing, the value must not land there.
    function pattern_field!(tb, key::Symbol, read, show, say)
        target = Ref{Any}(nothing)
        on(tb.focused) do f
            f && (target[] = (eng.edit_pat, cur_pattern()))
        end
        on(tb.stored_string) do str
            v = read(something(str, ""))
            v === nothing && return
            k, p = something(target[], (eng.edit_pat, cur_pattern()))
            target[] = nothing
            if getfield(p, key) != v
                remember!()
                setfield!(p, key, v)
                refresh_export_info!()
                status[] = say(k, p)
            end
            q = cur_pattern()                          # the grid may show another pattern by now
            t = show(q)
            tb.stored_string[] == t || (tb.stored_string[] = t)     # both the same, else the field looks inactive
            tb.displayed_string[] == t || (tb.displayed_string[] = t)
        end
        on(tb.focused) do f                            # taken over without Enter too
            f && return
            commit_field!(tb, s -> read(s) !== nothing)
            target[] = nothing
            t = show(cur_pattern())                    # show the pattern on screen again
            tb.displayed_string[] == t || (tb.stored_string[] = t; tb.displayed_string[] = t)
        end
    end
    pattern_field!(ptempo_tb, :bpm, parse_pattern_bpm, pattern_bpm_string, (k, p) ->
        p.bpm > 0 ? L("Pattern {1}: eigenes Tempo {2} BPM (Song: {3} BPM).", k, pattern_bpm_string(p), round(Int, eng.song.bpm)) :
                    L("Pattern {1}: Song-Tempo.", k))
    pattern_field!(pswing_tb, :swing, parse_pattern_swing, pattern_swing_string, (k, p) ->
        p.swing > 0 ? L("Pattern {1}: eigener Swing {2} (Song: {3} %).", k, pattern_swing_string(p), round(Int, 100eng.song.swing)) :
                      L("Pattern {1}: Swing des Songs.", k))
    on(chain_tb.stored_string) do str
        str === nothing && return
        c = parse_chain(str, length(eng.song.patterns))
        if isempty(c)
            status[] = L("Kette ungültig – Beispiel: \"1 1 1 2\" oder \"1x3 2\".")
            return
        end
        c == eng.song.chain || remember!()
        eng.song.chain = c
        status[] = L("Kette: {1}", chain_string(c))
        refresh_export_info!()
        eng.playing && eng.songmode && play!(eng)
    end

    # File
    on(preset_menu.pick) do (sel, _)
        s = preset(sel)
        logev("preset loaded"; name = sel)
        s.kit = eng.song.kit                  # presets keep the selected kit
        set_song!(s); set_edit!("")
        status[] = L("Preset \"{1}\" geladen ({2}).", sel, song_summary(eng.song))
    end
    on(name_tb.stored_string) do str
        str === nothing && return
        eng.song.name = str
        cancel_overwrite!()
    end
    # take over the text of the name field even without Enter (otherwise it would be lost when
    # clicking "Speichern")
    function commit_name!()
        str = strip(something(name_tb.displayed_string[], ""))
        isempty(str) && return
        if str != eng.song.name
            eng.song.name = str
            cancel_overwrite!()
        end
        name_tb.stored_string[] == str || (name_tb.stored_string[] = str)
    end
    on(f -> f || commit_name!(), name_tb.focused)
    # Take over the typed text of a field as if Enter had been pressed (otherwise it would be lost
    # when clicking "Speichern" or exporting). Invalid input resets the display to the valid value.
    function commit_field!(tb, valid = _ -> true)
        str = tb.displayed_string[]
        (str === nothing || str == tb.stored_string[]) && return
        if valid(str)
            tb.stored_string[] = str              # triggers the normal processing
        else
            tb.displayed_string[] = tb.stored_string[]
        end
    end
    commit_chain!() = commit_field!(chain_tb)
    commit_repeats!() = commit_field!(rep_tb, str -> tryparse(Int, str) !== nothing)
    commit_bpm!() = commit_field!(bpm_tb, valid_bpm)
    commit_ptempo!() = commit_field!(ptempo_tb, s -> parse_pattern_bpm(s) !== nothing)
    commit_pswing!() = commit_field!(pswing_tb, s -> parse_pattern_swing(s) !== nothing)
    commit_fields!() = (commit_name!(); commit_chain!(); commit_repeats!(); commit_bpm!(); commit_ptempo!(); commit_pswing!())
    on(f -> f || commit_bpm!(), bpm_tb.focused)
    on(f -> f || commit_chain!(), chain_tb.focused)
    on(f -> f || commit_repeats!(), rep_tb.focused)
    # Edit mode ("Bearbeiten"): "Speichern" overwrites the file being edited without asking.
    # It is switched on when a song file is loaded or saved and off for presets, new songs and copies.
    edit_path = session.edit_path                # file being edited ("" = none), kept across rebuilds
    edit_name = session.edit_name                # song name when that file was loaded/saved
    function set_edit!(path::AbstractString)
        edit_path[] = path
        edit_name[] = path == "" ? "" : eng.song.name
        set_toggle!(edit_toggle, path != "")
        edit_lab.text[] = path == "" ? "" : basename(path)
    end
    # after loading a song file: edit mode only if the file can be overwritten (the example songs
    # of an installed package are read-only; "Speichern" then writes an own file into song_dir())
    function loaded!(path)
        if iswritable(path)
            set_edit!(path)
            status[] = L("Geladen: {1}  ({2}) – Bearbeiten an, „Speichern“ überschreibt.", path, song_summary(eng.song))
        else
            set_edit!("")
            status[] = L("Geladen: {1}  ({2}) – schreibgeschützt, „Speichern“ legt eine eigene Datei an.", path, song_summary(eng.song))
        end
    end
    on(edit_toggle.active) do v
        session.edit_on[] = v                     # remembered: switched off stays off after a restart
        (v && edit_path[] == "") || return
        status[] = L("Bearbeiten: Es ist noch keine Datei geladen – „Speichern“ legt sie an.")
    end
    # target file: the edited file as long as the name is unchanged, otherwise songs/<name>.toml
    save_target() = edit_toggle.active[] && edit_path[] != "" && eng.song.name == edit_name[] ?
                    edit_path[] : song_path(eng.song.name)
    on(savebtn.clicks) do _
        if cal[] || rec[]
            status[] = L("Beim Einmessen und Aufnehmen wird nicht gespeichert – erst Stop drücken.")
            return
        end
        commit_fields!()
        path = save_target()
        own = edit_toggle.active[] && path == edit_path[]
        if isfile(path) && !own && pending_overwrite[] != path
            # first click on an existing file: only ask
            pending_overwrite[] = path
            savebtn.label[] = L("Überschreiben?")
            savebtn.buttoncolor[] = C_MUTE
            savebtn.labelcolor[] = C_TEXT
            status[] = L("\"{1}\" gibt es schon. Nochmal klicken zum Überschreiben, oder einen anderen Namen eingeben bzw. „Duplizieren“.",
                         basename(path))
            return
        end
        cancel_overwrite!()
        try
            save_song(path, eng.song)
        catch e
            status[] = L("Speichern fehlgeschlagen: {1}", sprint(showerror, e))
            return
        end
        set_edit!(path)
        status[] = own ? L("Überschrieben: {1}  ({2})", path, song_summary(eng.song)) :
                    L("Gespeichert: {1}  ({2})", path, song_summary(eng.song))
    end
    on(newbtn.clicks) do _
        old = eng.song
        spb = old.steps_per_beat
        s = Song(name = unique_name(L("Neuer Groove")), bpm = old.bpm, steps_per_beat = spb,
                 swing = old.swing, swing_on = old.swing_on, human = old.human,
                 patterns = [Pattern(spb in (2, 4) ? 16 : 4spb)], kit = old.kit,
                 repeats = old.repeats, countin = old.countin, click = old.click, mono = old.mono,
                 swap_lr = old.swap_lr)
        set_song!(s); set_edit!("")
        status[] = L("Neuer Groove \"{1}\" angelegt (BPM, Swing, Raster und Kit übernommen).", s.name)
    end
    on(dupbtn.clicks) do _
        s = copy(eng.song)
        s.name = unique_name(L("{1} Kopie", s.name))
        set_song!(s); set_edit!("")
        status[] = L("Kopie \"{1}\" angelegt – das Original bleibt unverändert.", s.name)
    end
    on(load_menu.pick) do (sel, _)
        path = song_file(sel)
        try
            set_song!(load_song(path)); loaded!(path)
        catch e
            status[] = L("Fehler beim Laden: {1}", sprint(showerror, e))
        end
    end
    # right click in the song menu: the first one only asks (see `picker!`)
    function remove_song!(name, sure)
        if !(name in own_songs())
            status[] = L("\"{1}\" ist ein Beispiel-Song und bleibt.", name)
            return false
        elseif !sure
            status[] = L("\"{1}\" löschen? Nochmal rechts klicken zum Löschen, woanders klicken zum Abbrechen.", name)
            return true
        end
        try
            path = joinpath(song_dir(), name * ".toml")
            to = remove_song(name)
            logev("song removed"; name, to)
            same = edit_path[] != "" && abspath(edit_path[]) == abspath(path)
            same && set_edit!("")                     # saving writes a new file from now on
            status[] = L("Gelöscht: {1} (liegt noch im Ordner {2}).", name, home_path(dirname(to))) *
                       (same ? "  ·  " * L("Der Song ist noch geöffnet, „Speichern“ legt ihn neu an.") : "")
        catch e
            status[] = L("Löschen fehlgeschlagen: {1}", sprint(showerror, e))
        end
        return true
    end
    last_dir = Ref(song_dir())
    dialog_open = Ref(false)
    on(filebtn.clicks) do _
        dialog_open[] && return
        dialog_open[] = true
        status[] = L("Datei-Dialog geöffnet …")
        @async try
            path = pick_song_file(last_dir[])
            if path === nothing
                status[] = L("Kein Datei-Dialog gefunden – bitte zenity oder kdialog installieren.")
            elseif path != ""
                last_dir[] = dirname(path)
                set_song!(load_song(path)); loaded!(path)
            else
                status[] = L("Laden abgebrochen.")
            end
        catch e
            status[] = L("Fehler beim Laden: {1}", sprint(showerror, e))
        finally
            dialog_open[] = false
        end
    end

    # import (MusicXML, Drum-JSON): several files at once, each saved as a song; the first one is loaded
    function show_import!(res, src)
        isempty(res) && return
        path, song, _ = res[1]
        set_song!(load_song(path)); set_edit!(path)
        notes = unique(vcat((r[3] for r in res)...))
        names = join((r[2].name for r in res), ", ")
        status[] = L("Import ({1}): {2} – gespeichert in {3}", src, names, dirname(path)) *
                   (isempty(notes) ? "" : "  ·  " * join(notes, " · "))
    end
    on(impbtn.clicks) do _
        dialog_open[] && return
        dialog_open[] = true
        status[] = L("Datei-Dialog geöffnet …")
        @async try
            paths = pick_files(last_dir[]; title = L("MusicXML, Taiko-Silben oder Drum-JSON importieren"),
                               exts = (MUSICXML_EXTS..., "txt", "json"), kind = L("MusicXML, Taiko-Silben, Drum-JSON"))
            if paths === nothing
                status[] = L("Kein Datei-Dialog gefunden – bitte zenity oder kdialog installieren.")
            elseif isempty(paths)
                status[] = L("Import abgebrochen.")
            else
                last_dir[] = dirname(paths[1])
                show_import!(import_song_files(paths), length(paths) == 1 ? basename(paths[1]) :
                             L("{1} Dateien", length(paths)))
            end
        catch e
            status[] = L("Import fehlgeschlagen: {1}", sprint(showerror, e))
        finally
            dialog_open[] = false
        end
    end
    function paste_import!()
        txt = clipboard_text(session.screen[])
        link = is_musicca_link(txt)
        xml = is_musicxml(txt)
        syl = !link && !xml && is_syllables(txt)
        if !link && !xml && !syl && !is_drum_json(txt)
            status[] = L("Zwischenablage enthält weder ein Pattern noch MusicXML, Taiko-Silben, eine Drum-JSON-Komposition oder einen musicca-Link.")
            return
        end
        try
            song, notes = link ? import_musicca(txt) : xml ? import_musicxml(txt) : syl ? import_syllables(txt) : import_drum_json(txt)
            path = save_song(free_song_path(song_dir(), song), song)
            show_import!([(path, song, notes)], link ? L("musicca-Link") : L("Zwischenablage"))
        catch e
            status[] = L("Import fehlgeschlagen: {1}", sprint(showerror, e))
        end
    end

    # Song and export folder: chosen in a dialog, stored in the settings file
    function choose_dir!(chosen!, key, env, current, what)
        dialog_open[] && return
        dialog_open[] = true
        status[] = L("Datei-Dialog geöffnet …")
        @async try
            d = pick_dir(current; title = what)
            if d === nothing
                status[] = L("Kein Datei-Dialog gefunden – Ordner in settings.toml eintragen: {1} = \"…\"", key)
            elseif d == ""
                status[] = L("Ordnerwahl abgebrochen.")
            else
                save_setting!(key, d)
                chosen!(d)
                status[] = "$what: $d" * (isempty(get(ENV, env, "")) ? "" :
                           "  ⚠ " * L("{1} ist gesetzt und hat Vorrang.", env))
            end
        catch e
            status[] = L("Fehler: {1}", sprint(showerror, e))
        finally
            dialog_open[] = false
        end
    end
    on(sdirbtn.clicks) do _
        choose_dir!("song_dir", "DRUMMACHINE_SONG_DIR", song_dir(), L("Song-Ordner")) do d
            last_dir[] = d
        end
    end
    on(edirbtn.clicks) do _
        choose_dir!(_ -> nothing, "export_dir", "DRUMMACHINE_EXPORT_DIR", export_dir(), L("Export-Ordner"))
    end

    # Export
    on(rep_tb.stored_string) do str
        str === nothing && return
        eng.song.repeats = clamp(parse(Int, str), 1, 999); refresh_export_info!()
    end
    on(ci_menu.selection) do sel
        sel === nothing && return
        eng.song.countin = parse(Int, sel); refresh_export_info!()
    end
    on(v -> (eng.song.click = v), click_toggle.active)
    on(loop_toggle.active) do v
        eng.song.loop = v
        refresh_export_info!()
        v && (status[] = L("Loop-Export: ohne Einzähler, exakt ganze Takte, Ausklang auf den Anfang gefaltet. Am TD-27: SONG → [F2] SETUP → Loop Type = LOOP. Für ein einzelnes Pattern Kette „1“, Wiederholungen 1."))
    end
    on(swap_toggle.active) do v
        eng.song.swap_lr = v
        status[] = v ? L("Links/Rechts getauscht (Wiedergabe und Export).") : L("Links/Rechts normal.")
    end
    on(mono_toggle.active) do v
        eng.song.mono = v
        status[] = v ? L("Mono: Wiedergabe und Export einkanalig.") : L("Stereo: Wiedergabe und Export zweikanalig.")
    end
    exporting = Ref(false)                       # a WAV export is running (clicks meanwhile are ignored)
    export_repeats(s) = s.loop ? loop_repeats(s, s.repeats) : s.repeats   # a varying loop gets at least 8 bars
    on(expbtn.clicks) do _
        exporting[] && return
        commit_fields!()
        s = eng.song
        path = joinpath(export_dir(), safe_song_name(s.name) * (s.loop ? " Loop" : "") * ".wav")
        status[] = L("Exportiere …")
        exporting[] = true
        # the render blocks the GUI: start it after a short pause, so the message shows first
        @async try
            sleep(0.05)
            t = @elapsed (path = export_wav(path, s, eng.kit))
            last_export[] = path
            warn = td27_name_warning(path)
            status[] = L("WAV geschrieben: {1}  ({2} min, {3}, {4} BPM, {5}× Kette, {6}, {7} s)", path,
                         fmt_time(song_seconds(s)), s.mono ? "mono" : "stereo", s.bpm, export_repeats(s),
                         s.loop ? L("nahtloser Loop") : L("Einzähler {1} Takt(e)", s.countin), round(t, digits = 1)) *
                       (warn == "" ? "" : "  ⚠ TD-27: $warn")
        catch e
            status[] = L("Export fehlgeschlagen: {1}", sprint(showerror, e))
        finally
            exporting[] = false
        end
    end

    on(midibtn.clicks) do _
        commit_fields!()
        s = eng.song
        path = joinpath(export_dir(), safe_song_name(s.name) * (s.loop ? " Loop" : "") * ".mid")
        try
            export_midi(path, s; kit = eng.seqout.kit)
            status[] = L("MIDI geschrieben: {1}  ({2} BPM, {3}× Kette, {4})", path, s.bpm, export_repeats(s),
                         s.loop ? L("ohne Einzähler") : L("Einzähler {1} Takt(e)", s.countin)) *
                       (eng.seqout.kit > 0 ? ", " * L("Kit {1}", eng.seqout.kit) : "") *
                       (midi_bars_ok(s) ? "" : "  ⚠ " * L("Ein Takt hat keine genaue Taktart, die Taktstriche sind ab dort verschoben"))
        catch e
            status[] = L("Export fehlgeschlagen: {1}", sprint(showerror, e))
        end
    end

    # keyboard: space = play/stop (not while typing)
    on(events(fig).keyboardbutton) do ev
        ev.action == Keyboard.press || return
        any(tb -> tb.focused[], (chain_tb, name_tb, rep_tb, bpm_tb, ptempo_tb, pswing_tb, kit_tb)) && return
        ks = events(fig).keyboardstate
        ctrl = Keyboard.left_control in ks || Keyboard.right_control in ks
        shift = Keyboard.left_shift in ks || Keyboard.right_shift in ks
        ch = ctrl ? layout_char(ev.key) : '\0'        # letter on the user's keyboard layout (QWERTZ!)
        if ev.key == Keyboard.space
            toggle_play()
        elseif ch == 'v'
            paste!()
        elseif ch == 'c'
            copy_pattern!()
        elseif ch == 'y' || (shift && ch == 'z')
            redo!()
        elseif ch == 'z'
            undo!()
        end
    end

    sw_lab.text[] = "$(round(Int, 100song.swing))%"
    refresh_all!()
    status[] = HELP
    if edit_path[] != ""                          # edit mode of the last session / before the rebuild
        set_toggle!(edit_toggle, session.edit_on[])
        edit_lab.text[] = basename(edit_path[])
    end
    r = session.restore[]
    if r !== nothing                              # first window after start: say what was restored
        session.restore[] = nothing
        status[] = L("Letzte Sitzung: \"{1}\"  ({2})", eng.song.name, song_summary(eng.song)) *
                   (session.edit_on[] ? L(" – Bearbeiten: {1}", basename(edit_path[])) : "")
    end
    isempty(midi_msg) || (status[] = status[] * "  ·  " * midi_msg)

    last = Ref((-2, -2, false, 0))
    function tick!()
        while isready(session.kitmsg)
            status[] = take!(session.kitmsg)
        end
        if session.kits_changed[]
            session.kits_changed[] = false
            kits = kit_entries(); kitnames = [k.name for k in kits]; dlkits = on_demand_kits()
            kit_menu.update!(kitnames, dlkits)
            k = findfirst(==(eng.song.kit), kitnames)
            k !== nothing && select_kit!(k)
        end
        if session.cymbals[] !== :keep                       # accents of hi-hat and ride, set in the notation window
            mode = session.cymbals[]; session.cymbals[] = :keep
            remember!()
            lock(() -> cymbal_accents!(eng.song, mode), eng.lock)
            refresh_grid!()
            who = is_taiko(eng.song) ? "Shime/Kane" : "Hi-Hat/Ride"
            status[] = mode === :down ? L("{1}: Schläge betont, dazwischen normal (alle Patterns). Strg+Z nimmt es zurück.", who) :
                       mode === :up ? L("{1}: Off-Beats betont, sonst normal (alle Patterns). Strg+Z nimmt es zurück.", who) :
                       L("{1}: alle Schläge normal (alle Patterns). Strg+Z nimmt es zurück.", who)
        end
        if session.style[] != ""                             # drum notation or taiko, set in the notation window
            want = session.style[]; session.style[] = ""
            want == "taiko" && !is_taiko(eng.song) && (remember!(); lock(() -> move_ride_crash!(eng.song), eng.lock))
            eng.song.style = want
            fx_track[] = min(fx_track[], track_count(eng.song))
            refresh_tracks!(); refresh_fx!(); refresh_grid!()
            if want == "taiko" && !startswith(eng.song.kit, "Taiko")       # the taiko kit with it: recordings if installed
                k = something(findfirst(==("Taiko"), kitnames), findfirst(==(TAIKO_KIT), kitnames))
                select_kit!(k)
            end
            status[] = want == "taiko" ? L("Taiko: die Spuren heißen nach den Trommeln, das Notenfenster zeigt die Partitur mit Silben. Kit {1}.", eng.song.kit) :
                                         L("Schlagzeug: Spuren und Noten wie gewohnt. Das Kit bleibt {1}.", eng.song.kit)
        end
        if session.goto_pat[] > 0                            # a bar was clicked in the notation window
            k = session.goto_pat[]; session.goto_pat[] = 0
            if k <= length(eng.song.patterns) && k != eng.edit_pat && !(eng.playing && eng.songmode)
                eng.edit_pat = k
                refresh_grid!(); refresh_patbtns!()
            end
        end
        if session.edit_bar[] !== nothing                    # double click or Enter in the notation window
            bar, k, step = session.edit_bar[]; session.edit_bar[] = nothing
            if k <= length(eng.song.patterns)
                eng.playing && eng.songmode && toggle_play()          # the grid would follow the song
                eng.edit_pat = k
                marked[] = (cur_pattern(), step)
                refresh_grid!(); refresh_patbtns!()
                others = filter(!=(bar), findall(==(k), eng.song.chain))
                status[] = L("Takt {1} bearbeiten: Pattern {2}.", bar, k) *
                           (isempty(others) ? "" : "  " * L("Es spielt auch in Takt {1}, Änderungen gelten dort mit.",
                                                            join(first(others, 8), ", ") * (length(others) > 8 ? " …" : "")))
                session.screen[] === nothing || raise_window!(session.screen[])
            end
        end
        if session.calls_at[] !== nothing                    # a call chosen in the notation window (taiko)
            bar, k, calls, word, t = session.calls_at[]; session.calls_at[] = nothing
            if k <= length(eng.song.patterns)
                remember!()
                snd = isempty(word) ? nothing : get(() -> call_sample(word), eng.calls, word)
                lock(eng.lock) do                                     # the audio thread reads both while playing
                    eng.song.patterns[k].calls = calls
                    if snd !== nothing
                        eng.calls[word] = snd
                        eng.playing || call!(eng, word, t)            # let it be heard
                    end
                end
                who = track_label(eng.song, t)
                status[] = snd === nothing ? L("Takt {1}, {2}: Ruf entfernt.", bar, who) : L("Takt {1}, {2}: „{3}“ gesetzt.", bar, who, word)
            end
        end
        eng.playing && marked[][2] >= 0 && (marked[] = (nothing, -1))
        gc = gcpause_update!(eng.playing || metro_active(eng.metro))      # runs in the GUI task
        gc === :paused && (status[] = L("Speicherbereinigung angehalten für {1} min.", GCPAUSE.minutes))
        gc === :time && (status[] = L("GC-Pause abgelaufen – Speicherbereinigung läuft wieder."))
        gc === :memory && (status[] = L("Arbeitsspeicher knapp – Speicherbereinigung läuft wieder."))
        if !isempty(session.midi_out[]) && eng.seqout.merr[] > session.midi_out_err[]
            session.midi_out_err[] = eng.seqout.merr[]
            status[] = L("MIDI-Ausgang „{1}“ antwortet nicht.", session.midi_out[])
        end
        m = session.midi[]
        if m !== nothing && isready(m.hits)
            foreach(midi_hit!, take_hits!(m))
        end
        if rec[]
            r = rec_take()
            hnow = eng.samplepos - hit_delay(eng.clock.latency, midi_cfg[].offset_ms) * SR   # heard now
            rr = r === nothing ? nothing : rec_end_reason(r, time(), hnow)
            if rr !== nothing || !eng.playing
                rec_end!(rr === nothing ? :stop : rr)
            else
                set_if_changed!(recbtn.label, rec_label())
            end
        end
        if cal[]
            c = cal_take()
            r = c === nothing ? nothing : cal_end_reason(c, time())
            if r !== nothing || !eng.playing
                end_cal!(r === nothing ? :stop : r)
            else
                set_if_changed!(calbtn.label, cal_label())
            end
        end
        if audio && !eng.running && !audio_dead[]
            audio_dead[] = true
            status[] = L("Audio-Ausgabe beendet (Fehler, siehe Terminal). „Play“ startet sie neu.")
        end
        st = eng.playing ? eng.shown_step[] : -1
        pt = eng.shown_pat[]
        sp = eng.shown_seqpos[]
        cur = (st, pt, eng.playing, sp)
        cur == last[] && return
        # song mode: the grid follows the currently playing pattern
        if eng.songmode && eng.playing && 1 <= pt <= length(eng.song.patterns)
            if pt != eng.edit_pat
                eng.edit_pat = pt
                refresh_grid!()
            end
            if sp != last[][4] && !rec[] && !cal[] && any(>(0), eng.seq)   # recording: keep the hit messages
                nbars = length(eng.song.chain)
                status[] = L("Song: Takt {1} von {2} · Pattern {3}   (Kette: {4})", seq_bar(eng.seq, sp, nbars), nbars, pt, chain_string(eng.song.chain))
            end
        end
        playhead[] = pt == eng.edit_pat ? st : -1
        for t in 1:NTRACKS; refresh_row!(t); end
        refresh_patbtns!()
        if !eng.playing && last[][3]
            playbtn.label[] = "▶  Play"
        elseif eng.playing && pt == 0 && !rec[] && !cal[]
            set_if_changed!(status, L("Einzähler …"))
        end
        last[] = cur
        return
    end
    release_layout!(fig)
    return fig, eng, tick!
end

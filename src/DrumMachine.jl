"""
    DrumMachine

Step sequencer for drum practice: enter a groove, preview it, export it as WAV.

    using DrumMachine
    DrumMachine.run()                 # start the GUI
    song = preset("Rock: 8tel")
    export_wav("rock.wav", song, first(available_kits()))
"""
module DrumMachine

include("startup.jl")
include("i18n.jl")
include("log.jl")
include("lang/en_core.jl")
include("lang/en_gui.jl")
include("lang/en_wavedit.jl")
include("lang/en_aac.jl")
include("lang/en_metro.jl")
include("lang/en_player.jl")
include("lang/en_midi.jl")
include("dsp.jl")
include("kit.jl")
include("kitbuild.jl")
include("analog.jl")
include("taiko.jl")
include("song.jl")
include("presets.jl")
include("fill.jl")
include("vary.jl")
include("wavedit.jl")
include("aac.jl")
include("metronome.jl")
include("player.jl")
include("alsa.jl")
include("midi.jl")
include("prio.jl")
include("engine.jl")
include("midifile.jl")
include("gcpause.jl")
include("drumjson.jl")
include("musicca.jl")
include("gui.jl")
include("notation.jl")
include("notation_taiko.jl")
include("setlist.jl")
include("docs_view.jl")
include("wavedit_gui.jl")
include("metronome_gui.jl")
include("notation_gui.jl")
include("notation_video.jl")
include("musicxml.jl")
include("syllables.jl")
include("notation_pdf.jl")
include("kits_gui.jl")
include("kit_picker.jl")
include("audio_gui.jl")
include("desktop.jl")
include("player_gui.jl")
include("calibrate_gui.jl")
include("record_gui.jl")
include("precompile.jl")

export Song, Pattern, TrackParams, Kit, Engine,
       preset, PRESET_NAMES, pattern_from_rows, row_string, parse_chain,
       save_song, load_song, load_kit, synth_kit, available_kits, kit_entries, get_kit,
       render_song, export_wav, export_midi, notation_video, export_notation_pdf, ascii_filename, song_seconds,
       make_fill, FILL_STYLES, import_drum_json, import_musicca, import_musicxml, export_musicxml, import_syllables,
       Wave, load_wave, save_wave

end

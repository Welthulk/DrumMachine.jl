# Song model: patterns (grid of tracks × steps), chain, track settings, presets, TOML I/O.

const MAXSTEPS = 32

# Grid values: 0 = off, 1 = ghost note (soft), 2 = normal, 3 = accent
const LEVEL_CHARS = ('.', 'o', 'x', 'X')

# Ornament of a hit: 0 = none, 1 = double stroke (two 32nds in the step), 2 = buzz roll,
# 3 = flam (one grace note just before), 4 = drag/ruff (two grace notes just before)
const ORN_CHARS = ('.', '2', 'z', 'f', 'r', 'l')
const ORN_NAMES = ("keine", "Doppelschlag", "Buzz-Roll", "Flam", "Drag", "linke Hand")   # i18n-ok: shown via Ls()
const ORN_DOUBLE, ORN_BUZZ, ORN_FLAM, ORN_DRAG = 0x01, 0x02, 0x03, 0x04
const ORN_LEFT = 0x05            # no sound of its own: the stroke is played with the left hand (taiko syllables)

"A call: step, track of the drum whose player calls (0 = none in particular), word."
const Call = Tuple{Int,Int,String}

"""
    Pattern(steps = 16)

One bar: a grid of 13 tracks × up to 32 steps. `grid[t, s]` is the level of the hit on track `t`
at step `s` (0 = off, 1 = ghost note, 2 = normal, 3 = accent), `orn[t, s]` its ornament
(0 = none, 1 = double stroke, 2 = buzz roll, 3 = flam, 4 = drag), `cond[t, s]` when it plays
(0 = always, 1 to 99 = with that probability in %, `n:m` = on the `n`th of every `m` passes of the
pattern, see the page *Song format*). `bpm > 0` gives the pattern its own tempo and `swing > 0` its
own swing (0.5 to 0.8, as in the song); 0 uses the value of the song. `calls` are the words called out in a taiko piece (see `add_call!`). Usually built with
[`pattern_from_rows`](@ref).
"""
mutable struct Pattern
    steps::Int
    grid::Matrix{UInt8}          # NTRACKS × MAXSTEPS
    orn::Matrix{UInt8}           # NTRACKS × MAXSTEPS, ornament (only counts where grid > 0)
    bpm::Float64                 # own tempo of this pattern, 0 = song tempo
    cond::Matrix{UInt8}          # NTRACKS × MAXSTEPS, condition (only counts where grid > 0)
    calls::Vector{Call}          # words called out by the players, sorted (only in taiko songs)
    swing::Float64               # own swing of this pattern (0.5 = straight), 0 = swing of the song
end
Pattern(steps::Int, grid::Matrix{UInt8}, orn::Matrix{UInt8}, bpm::Real, cond::Matrix{UInt8}, calls::Vector{Call}) =
    Pattern(steps, grid, orn, Float64(bpm), cond, calls, 0.0)
Pattern(steps::Int, grid::Matrix{UInt8}, orn::Matrix{UInt8}, bpm::Real, cond::Matrix{UInt8}) =
    Pattern(steps, grid, orn, Float64(bpm), cond, Call[])
Pattern(steps::Int, grid::Matrix{UInt8}, orn::Matrix{UInt8}, bpm::Real) =
    Pattern(steps, grid, orn, Float64(bpm), zeros(UInt8, NTRACKS, MAXSTEPS))
Pattern(steps::Int, grid::Matrix{UInt8}, orn::Matrix{UInt8}) = Pattern(steps, grid, orn, 0.0)
Pattern(steps::Int, grid::Matrix{UInt8}) = Pattern(steps, grid, zeros(UInt8, NTRACKS, MAXSTEPS))
Pattern(steps::Int = 16) = Pattern(steps, zeros(UInt8, NTRACKS, MAXSTEPS))
Base.copy(p::Pattern) = Pattern(p.steps, copy(p.grid), copy(p.orn), p.bpm, copy(p.cond), copy(p.calls), p.swing)

# Condition of a hit (`Pattern.cond`): 0 = always, 1…99 = probability in %,
# COND_NM + 10m + n = on the n-th of every m passes (2 ≤ m ≤ 9, 1 ≤ n ≤ m)
const COND_NM = 100

"Condition code for `n:m` (play on the `n`th of every `m` passes)."
cond_nm(n::Integer, m::Integer) = (2 <= m <= 9 && 1 <= n <= m) ? UInt8(COND_NM + 10m + n) :
    error(L("Ungültige Bedingung {1}:{2} (erlaubt: 1:2 bis 9:9)", n, m))

"""
    cond_string(c) -> String

Text of a condition code: `""` (always), `"50%"` (probability) or `"1:4"` (first of every 4
passes). The inverse of [`parse_cond`](@ref).
"""
function cond_string(c::Integer)
    c == 0 && return ""
    c < COND_NM && return "$(c)%"
    m, n = divrem(c - COND_NM, 10)
    return "$n:$m"
end

"Condition code from text like `50%` or `3:4`, `nothing` if invalid. `\"\"` = always."
function parse_cond(str::AbstractString)
    t = replace(strip(str), " " => "")
    isempty(t) && return 0x00
    m = match(r"^(\d{1,3})%$", t)
    m !== nothing && return (v = parse(Int, m[1]); 1 <= v <= 100 ? UInt8(v % 100) : nothing)
    m = match(r"^(\d):(\d)$", t)
    m === nothing && return nothing
    n, k = parse(Int, m[1]), parse(Int, m[2])
    return 2 <= k <= 9 && 1 <= n <= k ? cond_nm(n, k) : nothing
end

"""
    cond_plays(c, pass, u) -> Bool

Whether a hit with condition `c` plays in pass `pass` (1 = first time the pattern is played)
with the random number `u` in [0, 1).
"""
function cond_plays(c::UInt8, pass::Int, u::Float64)
    c == 0 && return true
    c < COND_NM && return u < c / 100
    m, n = divrem(Int(c) - COND_NM, 10)
    return mod1(pass, m) == n
end

const BPM_RANGE = (30.0, 400.0)

# Per-track modulation effects and their defaults (rate in Hz, depth 0…1, feedback 0…0.9)
const MOD_NAMES = ["Aus", "Chorus", "Flanger"]
const MOD_DEFAULTS = Dict("Chorus" => (mix = 0.8, rate = 0.8, depth = 0.8, fb = 0.0),
                          "Flanger" => (mix = 1.0, rate = 0.3, depth = 0.9, fb = 0.75))
const EQ_MIDF_DEFAULT = 800.0
const FEEL_MAX = 40                # ms, range of the track timing offset `feel`
const HUMAN_MAX = 2.0              # largest `song.human` (200 %)

"""
    TrackParams(; vol = 1, pan = 0, pitch = 0, mute = false, solo = false, eq_low = 0, eq_mid = 0,
                eq_midf = 800, eq_high = 0, mod = 1, mod_mix = 0.5, mod_rate = 0.8, mod_depth = 0.5,
                mod_fb = 0, swap = false, feel = 0)

Mixer settings of one track of a [`Song`](@ref): volume as linear factor (0 to 4, the slider
shows it in dB), pan offset (-1 to 1), pitch in
semitones, mute/solo, 3-band EQ in dB (-12 to +12, mid frequency `eq_midf` 200 to 6000 Hz),
modulation (`mod`: 1 = off, 2 = chorus, 3 = flanger, with mix, rate in Hz, depth, feedback) and
`swap` (mirror left and right) and `feel`: a fixed timing offset in ms (-40 to +40, positive =
later, "laid back"), applied to every hit of the track, also without *Human*.
"""
mutable struct TrackParams
    vol::Float32                 # 0 … 1.5
    pan::Float32                 # offset from the kit panning, -1 … 1
    pitch::Float32               # semitones
    mute::Bool
    solo::Bool
    # 3-band EQ in dB (-12 … +12): low shelf 120 Hz, mid bell at eq_midf, high shelf 5 kHz
    eq_low::Float32
    eq_mid::Float32
    eq_midf::Float32             # Hz, 200 … 6000
    eq_high::Float32
    # Modulation: index into MOD_NAMES
    mod::Int
    mod_mix::Float32             # 0 … 1
    mod_rate::Float32            # Hz
    mod_depth::Float32           # 0 … 1
    mod_fb::Float32              # 0 … 0.9
    swap::Bool                   # mirror the track left <-> right (stereo samples: swap channels)
    feel::Float32                # ms, -40 … +40: every hit of the track this much later (negative: earlier)
end
function TrackParams(; vol = 1, pan = 0, pitch = 0, mute = false, solo = false,
                     eq_low = 0, eq_mid = 0, eq_midf = EQ_MIDF_DEFAULT, eq_high = 0,
                     mod = 1, mod_mix = 0.5, mod_rate = 0.8, mod_depth = 0.5, mod_fb = 0, swap = false,
                     feel = 0)
    TrackParams(vol, pan, pitch, mute, solo, eq_low, eq_mid, eq_midf, eq_high,
                mod, mod_mix, mod_rate, mod_depth, mod_fb, swap, clamp(feel, -FEEL_MAX, FEEL_MAX))
end
Base.copy(t::TrackParams) = TrackParams((getfield(t, f) for f in fieldnames(TrackParams))...)

has_eq(t::TrackParams) = t.eq_low != 0 || t.eq_mid != 0 || t.eq_high != 0
"Track needs its own effect bus (EQ or modulation active)."
has_trackfx(t::TrackParams) = has_eq(t) || t.mod > 1

"Select effect `name` and set its default rate, depth and feedback."
function set_mod!(t::TrackParams, name::AbstractString)
    k = findfirst(==(name), MOD_NAMES)
    k === nothing && error(L("Unbekannter Effekt {1} (erlaubt: {2})", name, join(MOD_NAMES, ", ")))
    t.mod = k
    if haskey(MOD_DEFAULTS, name)
        d = MOD_DEFAULTS[name]
        t.mod_mix = d.mix; t.mod_rate = d.rate; t.mod_depth = d.depth; t.mod_fb = d.fb
    end
    return t
end

"""
Timing of the ornaments, per song: distances in ms (flam: grace note before the stroke; drag:
distance between its strokes, the grace notes come 2× and 1× before the stroke; buzz: distance of
the bounces) and the volume of the grace notes as a factor.
"""
mutable struct OrnTuning
    flam_ms::Float64
    drag_ms::Float64
    buzz_ms::Float64
    grace::Float64
end
OrnTuning(; flam_ms = 30.0, drag_ms = 45.0, buzz_ms = 16.0, grace = 1.0) = OrnTuning(flam_ms, drag_ms, buzz_ms, grace)
Base.copy(o::OrnTuning) = OrnTuning(o.flam_ms, o.drag_ms, o.buzz_ms, o.grace)
const ORN_TUNING_RANGES = (flam_ms = 10:1:80, drag_ms = 15:1:80, buzz_ms = 8:1:40, grace = 0.2:0.05:1.5)

"""
    Song(; name, bpm = 100, swing = nothing, swing_on = 0, steps_per_beat = 4,
         patterns = [Pattern(16)], chain = [1], kit = "CrocellKit", fx = "Clean", fxmix = 0.25,
         master = 0.8, repeats = 8, countin = 1, click = false, mono = false, swap_lr = false,
         loop = false, orn = OrnTuning())

A song: its `patterns`, the order in which they are played (`chain`, pattern numbers), tempo,
grid (`steps_per_beat`: 2 = 8ths, 3 = 8th triplets, 4 = 16ths, 6 = 16th triplets, 8 = 32nds),
swing (0.5 = straight, 2/3 = triplet, 0.75 = dotted; `swing_on` 0 = auto, 8 or 16), kit name,
room effect and the export settings (`repeats` of the chain, count-in bars, click, mono, loop).
`style` is `"drums"` or `"taiko"`: a taiko song names its tracks after the drums of the ensemble
(`TAIKO_TRACKS`) and is set as a score with one line per instrument.
`tracks` holds one [`TrackParams`](@ref) per track. Saved and loaded with [`save_song`](@ref) and
[`load_song`](@ref); the file format is described on the page *Song format*.
"""
mutable struct Song
    name::String
    bpm::Float64
    swing::Float64               # position of the off-beat note: 0.5 = straight, 2/3 = triplet, 0.75 = dotted
    swing_on::Int                # swing base: 0 = auto, 8 = on 8ths, 16 = on 16ths
    steps_per_beat::Int          # 4 = 16ths, 3 = 8th triplets (shuffle/jazz), 6 = 16th triplets, 2 = 8ths, 8 = 32nds
    patterns::Vector{Pattern}
    chain::Vector{Int}           # order of the patterns in song mode/export
    tracks::Vector{TrackParams}
    kit::String
    fx::String
    fxmix::Float64
    master::Float64
    # Export / practice
    repeats::Int                 # how often the chain repeats in the export
    countin::Int                 # count-in bars
    click::Bool                  # mix the metronome click into the export
    mono::Bool                   # mono output (playback and export)
    swap_lr::Bool                # swap left and right channel (playback and export)
    loop::Bool                   # export as seamless loop (no count-in, tail folded onto the start)
    orn::OrnTuning               # timing of flam, drag and buzz roll
    human::Float64               # 0 = exact, 1 = normal spread of level and timing per hit, 2 = twice that
    style::String                # "drums" or "taiko": track names and notation
end

const SONG_STYLES = ("drums", "taiko")
is_taiko(s::Song) = s.style == "taiko"
"Ids of the tracks of `song` as its file names them (`Snare`, in a taiko song `Chu`)."
track_ids(s::Song) = is_taiko(s) ? TAIKO_IDS : TRACK_IDS
"Display name of track `t` of `song` (in the language of the program)."
track_label(s::Song, t::Integer) = !is_taiko(s) ? L(TRACKS[t][2]) : t <= length(TAIKO_TRACKS) ? TAIKO_TRACKS[t][2] : ""
"Number of tracks `song` uses: a taiko song has no ride crash."
track_count(s::Song) = length(track_ids(s))
"Moves the ride crashes of a song that becomes a taiko song to the crash track (chappa)."
function move_ride_crash!(s::Song)
    a, b = track_index("RideCrash"), track_index("Crash")
    for p in s.patterns, k in 1:MAXSTEPS
        p.grid[a, k] > p.grid[b, k] && (p.grid[b, k] = p.grid[a, k]; p.orn[b, k] = p.orn[a, k]; p.cond[b, k] = p.cond[a, k])
        p.grid[a, k] = 0x00; p.orn[a, k] = 0x00; p.cond[a, k] = 0x00
    end
    return s
end
"Track of `song` for a hit on track `t`: the ride crash goes to the ride in a taiko song."
song_track(s::Song, t::Integer) = t <= track_count(s) ? t : track_index("Ride")

"Neutral swing value per grid: straight for 8ths/16ths, exact triplet for triplet grids."
default_swing(steps_per_beat) = steps_per_beat in (3, 6) ? 2 / 3 : 0.5

function Song(; name = "Neu", bpm = 100.0, swing = nothing, swing_on = 0, steps_per_beat = 4,   # i18n-ok: default song name
              patterns = [Pattern(16)], chain = [1], kit = "CrocellKit", fx = "Clean",
              fxmix = 0.25, master = 0.8, repeats = 8, countin = 1, click = false, mono = false,
              swap_lr = false, loop = false, orn = OrnTuning(), human = 0.0, style = "drums")
    swing_on in (0, 8, 16) || error(L("swing_on muss 0 (Auto), 8 oder 16 sein"))
    style in SONG_STYLES || throw(ArgumentError("style must be \"drums\" or \"taiko\""))
    swing = something(swing, default_swing(steps_per_beat))
    Song(name, bpm, swing, swing_on, steps_per_beat, patterns, chain,
         [TrackParams() for _ in 1:NTRACKS], kit, fx, fxmix, master, repeats, countin, click, mono, swap_lr, loop, orn,
         clamp(Float64(human), 0.0, HUMAN_MAX), style)
end

function Base.copy(s::Song)
    Song(s.name, s.bpm, s.swing, s.swing_on, s.steps_per_beat, copy.(s.patterns), copy(s.chain),
         copy.(s.tracks), s.kit, s.fx, s.fxmix, s.master, s.repeats, s.countin, s.click, s.mono, s.swap_lr, s.loop,
         copy(s.orn), s.human, s.style)
end

beats_per_bar(s::Song, p::Pattern) = max(1, cld(p.steps, s.steps_per_beat))

"Tempo of pattern `p` in song `s`: its own tempo if set, else the song tempo."
pattern_bpm(s::Song, p::Union{Pattern,Nothing}) = p !== nothing && p.bpm > 0 ? p.bpm : s.bpm
"Swing of pattern `p`: its own, else that of the song."
pattern_swing(s::Song, p::Union{Pattern,Nothing}) = p !== nothing && p.swing > 0 ? p.swing : s.swing
"A swing value as stored: 0.5 to 0.8, and 67 % is the exact triplet."
swing_value(x::Real) = (v = clamp(Float64(x), 0.5, 0.8); abs(v - 2 / 3) < 0.004 ? 2 / 3 : round(v; digits = 4))
has_pattern_tempo(s::Song) = any(p -> p.bpm > 0, s.patterns)

# ---------------------------------------------------------------------------
# Text representation:  "X...x...X.x.x..."
# ---------------------------------------------------------------------------

function level_from_char(c::Char)
    c in ('.', '-', ' ', '_') && return UInt8(0)
    c == 'o' && return UInt8(1)
    c in ('x', '*') && return UInt8(2)
    c in ('X', '#') && return UInt8(3)
    error(L("Unbekanntes Rasterzeichen '{1}' (erlaubt: . o x X)", c))
end

"""
    row_string(p::Pattern, t::Int) -> String

Track `t` of `p` as text, one character per step: `.` off, `o` ghost note, `x` normal, `X` accent.
The inverse of the rows given to [`pattern_from_rows`](@ref).
"""
row_string(p::Pattern, t::Int) = String([LEVEL_CHARS[p.grid[t, s]+1] for s in 1:p.steps])

"Ornament of the hit at track `t`, step `s` (0 if there is no hit)."
ornament(p::Pattern, t::Int, s::Int) = p.grid[t, s] > 0 ? p.orn[t, s] : 0x00

"Condition of the hit at track `t`, step `s` (0 = always, also if there is no hit)."
condition(p::Pattern, t::Int, s::Int) = p.grid[t, s] > 0 ? p.cond[t, s] : 0x00
has_cond(p::Pattern, t::Int) = any(s -> condition(p, t, s) > 0, 1:p.steps)

"Conditions of track `t` as text: `\"8=50% 16=4:4\"` (step=condition, only steps that have one)."
cond_row(p::Pattern, t::Int) = join(("$s=$(cond_string(condition(p, t, s)))" for s in 1:p.steps if condition(p, t, s) > 0), " ")

"Sets the conditions from `Dict(track_id => \"8=50% 16=4:4\")` (TOML key `cond` of a pattern)."
function set_conds!(p::Pattern, conds::AbstractDict)
    for (id, str) in conds
        t = track_index(String(id))
        t === nothing && continue
        for tok in split(String(str))
            m = match(r"^(\d+)=(.+)$", tok)
            c = m === nothing ? nothing : parse_cond(m[2])
            s = m === nothing ? 0 : parse(Int, m[1])
            if c === nothing || !(1 <= s <= MAXSTEPS)
                @warn L("Ungültige Bedingung {1} bei {2} ignoriert", tok, id)
                continue
            end
            p.cond[t, s] = c
        end
    end
    return p
end

const CALL_WORD = r"^\p{L}[\p{L} '-]{0,11}$"      # a word that can be called out

"""
    add_call!(p, step, word, track = 0)

Puts a word the players call out into pattern `p`. `track` is the drum whose player calls (the line
of the score it stands on), 0 = no drum in particular. At one place (step and track) there can be
one word and, besides, the sticks (`STICK_WORDS`, e.g. *Klack*); a second one takes its place.
"""
function add_call!(p::Pattern, step::Int, word::AbstractString, track::Int = 0)
    filter!(c -> !(c[1] == step && c[2] == track && is_sticks(c[3]) == is_sticks(word)), p.calls)
    push!(p.calls, (step, track, String(word)))
    sort!(p.calls)
    return p
end

"""
Sets the calls from a list of step and word like `["1 Su", "13 Hey"]`, with a drum before the word
`["9 Chu: Klack"]` (TOML key `calls` of a pattern).
"""
function set_calls!(p::Pattern, list)
    for str in (list isa AbstractVector ? list : [list])
        m = match(r"^\s*(\d{1,2})\s+(?:(\w+):\s*)?(.*)$", rstrip(string(str)))
        t = m === nothing || m[2] === nothing ? 0 : track_index(m[2])
        s = m === nothing || t === nothing || !occursin(CALL_WORD, m[3]) ? 0 : parse(Int, m[1])
        1 <= s <= p.steps ? add_call!(p, s, m[3], t) : @warn(L("Ungültiger Ruf {1} ignoriert", str))
    end
    return p
end
has_calls(s) = is_taiko(s) && any(p -> !isempty(p.calls), s.patterns)

orn_string(p::Pattern, t::Int) = String([ORN_CHARS[ornament(p, t, s)+1] for s in 1:p.steps])
has_orn(p::Pattern, t::Int) = any(s -> ornament(p, t, s) > 0, 1:p.steps)

function orn_from_char(c::Char)
    c in ('.', '-', ' ', '_') && return UInt8(0)
    k = findfirst(==(c), ORN_CHARS)
    k === nothing && error(L("Unbekanntes Verzierungszeichen '{1}' (erlaubt: . 2 z f r l)", c))
    return UInt8(k - 1)
end

"Sets the ornaments from `Dict(track_id => \"..f...2.\")` (TOML key `orn` of a pattern)."
function set_orns!(p::Pattern, orns::AbstractDict)
    for (id, str) in orns
        t = track_index(String(id))
        t === nothing && continue
        for (s, c) in enumerate(collect(str))
            s > MAXSTEPS && break
            p.orn[t, s] = orn_from_char(c)
        end
    end
    return p
end

"Pattern from `Dict(track_id => \"x.x.\")`. Length = longest row (or `steps`)."
function pattern_from_rows(rows::AbstractDict; steps::Union{Nothing,Int} = nothing)
    n = something(steps, maximum(length, values(rows); init = 0))
    n == 0 && (n = 16)
    n = clamp(n, 1, MAXSTEPS)
    p = Pattern(n)
    for (id, str) in rows
        t = track_index(String(id))
        t === nothing && (@warn L("Unbekannte Spur {1} ignoriert", id); continue)
        for (s, c) in enumerate(collect(str))
            s > n && break                     # a row longer than `steps` is cut off
            p.grid[t, s] = level_from_char(c)
        end
    end
    return p
end

"Readable representation of a pattern (e.g. for the REPL)."
function Base.show(io::IO, ::MIME"text/plain", p::Pattern)
    println(io, "Pattern ($(p.steps) Steps)")
    w = maximum(length ∘ last, TRACKS)
    for t in 1:NTRACKS
        any(!iszero, @view p.grid[t, 1:p.steps]) || continue
        println(io, "  ", rpad(TRACKS[t][2], w), "  ", row_string(p, t))
        has_orn(p, t) && println(io, "  ", rpad("", w), "  ", orn_string(p, t))
        has_cond(p, t) && println(io, "  ", rpad("", w), "  ", cond_row(p, t))
    end
end

# ---------------------------------------------------------------------------
# Save / load (TOML, hand-editable)
# ---------------------------------------------------------------------------

function song_to_dict(s::Song)
    d = Dict{String,Any}(
        "name" => s.name, "bpm" => s.bpm, "swing" => s.swing, "swing_on" => s.swing_on, "swing_version" => 2, "steps_per_beat" => s.steps_per_beat,
        "chain" => s.chain, "kit" => s.kit, "fx" => s.fx, "fxmix" => s.fxmix, "master" => s.master,
        "repeats" => s.repeats, "countin" => s.countin, "click" => s.click, "mono" => s.mono, "swap_lr" => s.swap_lr, "loop" => s.loop,
        "human" => s.human,
        "pattern" => [pattern_to_dict(p, track_ids(s)) for p in s.patterns],
        "track" => Dict(track_ids(s)[t] => track_to_dict(s.tracks[t]) for t in 1:track_count(s)),
    )
    is_taiko(s) && (d["style"] = s.style)
    o = orn_tuning_dict(s.orn)
    isempty(o) || (d["ornaments"] = o)
    return d
end

"Ornament timing as TOML table; only the values that differ from the defaults."
function orn_tuning_dict(o::OrnTuning)
    def = OrnTuning()
    Dict{String,Any}(String(f) => getfield(o, f) for f in fieldnames(OrnTuning) if getfield(o, f) != getfield(def, f))
end

function orn_tuning_from_dict(d::AbstractDict)
    o = OrnTuning()
    for f in fieldnames(OrnTuning)
        v = get(d, String(f), nothing)
        v isa Real && setfield!(o, f, clamp(Float64(v), extrema(getfield(ORN_TUNING_RANGES, f))...))
    end
    return o
end

"Pattern as TOML table; ornaments (`orn`) and conditions (`cond`) only if there are any. `ids` names the tracks."
function pattern_to_dict(p::Pattern, ids = TRACK_IDS)
    d = Dict{String,Any}("steps" => p.steps,
                         "rows" => Dict(ids[t] => row_string(p, t)
                                        for t in eachindex(ids) if any(!iszero, @view p.grid[t, 1:p.steps])))
    orns = Dict(ids[t] => orn_string(p, t) for t in eachindex(ids) if has_orn(p, t))
    isempty(orns) || (d["orn"] = orns)
    conds = Dict(ids[t] => cond_row(p, t) for t in eachindex(ids) if has_cond(p, t))
    isempty(conds) || (d["cond"] = conds)
    isempty(p.calls) || (d["calls"] = [string(s, " ", t > 0 ? ids[t] * ": " : "", w) for (s, t, w) in p.calls if s <= p.steps])
    p.bpm > 0 && (d["bpm"] = p.bpm)
    p.swing > 0 && (d["swing"] = p.swing)
    return d
end

"Track settings; effect parameters only if they differ from the defaults (keeps the file readable)."
function track_to_dict(tp::TrackParams)
    d = Dict{String,Any}("vol" => tp.vol, "pan" => tp.pan, "pitch" => tp.pitch, "mute" => tp.mute, "solo" => tp.solo)
    tp.swap && (d["swap_lr"] = true)
    tp.feel != 0 && (d["feel_ms"] = round(Float64(tp.feel); digits = 1))
    r(x) = round(Float64(x); digits = 3)
    if has_eq(tp)
        d["eq_low"] = r(tp.eq_low); d["eq_mid"] = r(tp.eq_mid); d["eq_high"] = r(tp.eq_high)
        d["eq_mid_freq"] = r(tp.eq_midf)
    end
    if tp.mod > 1
        d["mod"] = MOD_NAMES[tp.mod]
        d["mod_mix"] = r(tp.mod_mix); d["mod_rate"] = r(tp.mod_rate)
        d["mod_depth"] = r(tp.mod_depth); d["mod_feedback"] = r(tp.mod_fb)
    end
    return d
end

function track_from_dict(tp::AbstractDict)
    t = TrackParams(vol = get(tp, "vol", 1.0), pan = get(tp, "pan", 0.0), pitch = get(tp, "pitch", 0.0),
                    mute = get(tp, "mute", false), solo = get(tp, "solo", false), swap = get(tp, "swap_lr", false),
                    feel = _num(get(tp, "feel_ms", 0.0), 0.0),
                    eq_low = get(tp, "eq_low", 0.0), eq_mid = get(tp, "eq_mid", 0.0),
                    eq_midf = get(tp, "eq_mid_freq", EQ_MIDF_DEFAULT), eq_high = get(tp, "eq_high", 0.0))
    if haskey(tp, "mod")
        name = String(tp["mod"])
        if name in MOD_NAMES
            set_mod!(t, name)
        else
            @warn L("Unbekannter Effekt {1} ignoriert", name)
        end
    end
    t.mod_mix = get(tp, "mod_mix", t.mod_mix)
    t.mod_rate = get(tp, "mod_rate", t.mod_rate)
    t.mod_depth = get(tp, "mod_depth", t.mod_depth)
    t.mod_fb = clamp(get(tp, "mod_feedback", t.mod_fb), 0, 0.9)
    t.eq_midf = clamp(t.eq_midf, 200, 6000)
    return t
end

# Song settings from a hand-editable file: invalid values fall back to the default or are clamped
# to the GUI range, so playback and export never get bpm = 0 or a negative count-in.
_num(v, def) = v isa Real ? Float64(v) : def
_int(v, def) = v isa Real && isfinite(v) && isinteger(v) ? Int(clamp(v, typemin(Int32), typemax(Int32))) : def

function song_from_dict(d::AbstractDict)
    function pat(p)
        q = set_orns!(pattern_from_rows(get(p, "rows", Dict()); steps = get(p, "steps", 16)), get(p, "orn", Dict()))
        set_conds!(q, get(p, "cond", Dict()))
        set_calls!(q, get(p, "calls", String[]))
        b = get(p, "bpm", 0)
        b isa Real && b > 0 && (q.bpm = clamp(Float64(b), BPM_RANGE...))
        w = get(p, "swing", 0)
        w isa Real && w > 0 && (q.swing = swing_value(w))
        return q
    end
    pats = [pat(p) for p in get(d, "pattern", [])]
    isempty(pats) && push!(pats, Pattern(16))
    bpm = _num(get(d, "bpm", 100.0), 100.0)
    bpm = bpm > 0 ? clamp(bpm, BPM_RANGE...) : 100.0
    spb = _int(get(d, "steps_per_beat", 4), 4)
    spb in (2, 3, 4, 6, 8) || (spb = 4)
    s = Song(name = get(d, "name", "Neu"), bpm = bpm, swing = get(d, "swing", 0.5),   # i18n-ok: default song name
             swing_on = get(d, "swing_on", 0),
             steps_per_beat = spb, patterns = pats,
             chain = Int.(get(d, "chain", [1])), kit = get(d, "kit", "CrocellKit"), fx = get(d, "fx", "Clean"),
             fxmix = get(d, "fxmix", 0.25), master = get(d, "master", 0.8), repeats = clamp(_int(get(d, "repeats", 8), 8), 1, 999),
             countin = clamp(_int(get(d, "countin", 1), 1), 0, 4), click = get(d, "click", false),
             mono = get(d, "mono", false), swap_lr = get(d, "swap_lr", false),
             loop = get(d, "loop", false), orn = orn_tuning_from_dict(get(d, "ornaments", Dict())),
             human = clamp(_num(get(d, "human", 0.0), 0.0), 0.0, HUMAN_MAX),
             style = get(d, "style", "drums") == "taiko" ? "taiko" : "drums")
    # Up to v0.1: swing had no effect on triplet grids, so 0.5 (= exact triplets) was saved
    if s.steps_per_beat in (3, 6) && s.swing == 0.5 && get(d, "swing_version", 1) < 2
        s.swing = 2 / 3
    end
    filter!(i -> 1 <= i <= length(pats), s.chain)
    isempty(s.chain) && push!(s.chain, 1)
    for (id, tp) in get(d, "track", Dict())
        t = track_index(id)
        t === nothing && continue
        s.tracks[t] = track_from_dict(tp)
    end
    return s
end

"""
    save_song(path, song) -> path

Writes `song` as a TOML file (see the page *Song format*), creating missing folders.
"""
function save_song(path::AbstractString, s::Song)
    mkpath(dirname(abspath(path)))
    tmp = path * ".tmp"                                 # write first, then replace: no truncated song
    open(io -> TOML.print(io, song_to_dict(s); sorted = true), tmp, "w")
    mv(tmp, path; force = true)
    logev("song saved"; path, name = s.name)
    return path
end

"File name (without .toml) for a song name: letters, digits, - and spaces, the rest becomes _."
safe_song_name(name::AbstractString) = replace(strip(name), r"[^\w\-äöüÄÖÜß ]" => "_")   # i18n-ok: regex

"""
    load_song(path) -> Song

Reads a song from a TOML file written by [`save_song`](@ref) or by hand. Missing keys get their
default values.
"""
function load_song(path::AbstractString)
    s = song_from_dict(TOML.parsefile(path))
    logev("song loaded"; path, name = s.name)
    return s
end

"Chain from text like \"1 1 1 2\" or \"1x3 2\" (= 1 1 1 2)."
function parse_chain(str::AbstractString, npat::Int)
    out = Int[]
    for tok in split(replace(str, ',' => ' '))
        m = match(r"^(\d+)(?:[x\*](\d+))?$", tok)
        m === nothing && continue
        i = parse(Int, m[1]); n = m[2] === nothing ? 1 : parse(Int, m[2])
        1 <= i <= npat && append!(out, fill(i, n))
    end
    return out
end

chain_string(c::Vector{Int}) = join(c, " ")

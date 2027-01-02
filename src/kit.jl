# Instruments, kits (WAV samples with velocity layers) and a synthetic fallback kit.

using Random: MersenneTwister
import WAV
import TOML

"Tracks in fixed order: (id, display name)."
const TRACKS = [
    ("Kick",     "Kick"),
    ("Snare",    "Snare"),
    ("Rim",      "Side Stick"),
    ("HiHat",    "HiHat"),
    ("HHOpen",   "HH offen"),
    ("HHPedal",  "HH Pedal"),
    ("Tom",      "Tom 1"),
    ("Tom2",     "Tom 2"),
    ("FloorTom", "Floor Tom"),
    ("Ride",     "Ride"),
    ("RideBell", "Ride Bell"),
    ("Crash",    "Crash"),
    ("RideCrash", "Ride Crash"),          # the ride struck on its edge like a crash
]
const NTRACKS = length(TRACKS)
const TRACK_IDS = first.(TRACKS)

"""
The tracks of a taiko song (`song.style == "taiko"`), in the order of `TRACKS`: the ensemble takes
the place of the drum kit (the last track, the ride crash, has no counterpart and is not shown). Each drum has a track for the skin (don) and one for the rim (ka); the
kane (atarigane) has the open stroke (chan) and the damped one (chi). The order follows the drum
kit, so that pads and MIDI notes land on a sensible drum: kick = o-daiko, snare and its rim =
chu-daiko, hi-hat = shime, toms = ko-daiko, ride = kane, crash = chappa.
"""
const TAIKO_TRACKS = [
    ("ODaiko",   "O-Daiko"),
    ("Chu",      "Chu-Daiko"),
    ("ChuKa",    "Chu-Daiko Ka"),
    ("Shime",    "Shime"),
    ("ShimeKa",  "Shime Ka"),
    ("Suzu",     "Suzu"),
    ("Ko",       "Ko-Daiko"),
    ("KoKa",     "Ko-Daiko Ka"),
    ("ODaikoKa", "O-Daiko Ka"),
    ("KaneChi",  "Kane chi"),
    ("Kane",     "Kane chan"),
    ("Chappa",   "Chappa"),
]
const TAIKO_IDS = first.(TAIKO_TRACKS)

"Track number of a track id, of the drum kit (`Snare`) or of the taiko ensemble (`Chu`); `nothing` if unknown."
function track_index(id::AbstractString)
    k = findfirst(==(id), TRACK_IDS)
    return k === nothing ? findfirst(==(id), TAIKO_IDS) : k
end

"One recording: left and right channel (for mono, `r === l`)."
struct Sample
    l::Vector{Float32}
    r::Vector{Float32}
end
Sample(x::Vector{Float32}) = Sample(x, x)
isstereo(s::Sample) = s.l !== s.r
Base.length(s::Sample) = length(s.l)

"""
A kit: any number of velocity layers per track (soft -> loud), one or more recordings per
layer (round-robin). Plus pan, gain and choke group per track.
"""
struct Kit
    name::String
    layers::Vector{Vector{Vector{Sample}}}   # [track][layer][round-robin]
    pan::Vector{Float32}
    gain::Vector{Float32}
    choke::Vector{Int}
    level_gain::NTuple{3,Float32}            # extra gain for ghost note/normal/accent
    pools::Vector{NTuple{3,Vector{Tuple{Sample,Float32,Float32}}}}   # [track][level]: (recording, gain, dB), see `level_pools`
end
"Default extra gain: dynamics via level, for kits with few layers."
const DEFAULT_LEVEL_GAIN = (0.5f0, 0.8f0, 1.0f0)
Kit(name, layers, pan, gain, choke, level_gain = DEFAULT_LEVEL_GAIN) =
    Kit(name, layers, pan, gain, choke, level_gain, [level_pools(ls, level_gain) for ls in layers])

# Even levels: the recordings of a level are brought to one loudness, the levels keep a distance
const MIN_ACCENT_DB = 6.0     # accent at least this much louder than a normal hit
const MIN_GHOST_DB = 8.0      # ghost note at least this much softer than a normal hit
const POOL_DB = 3.0           # recordings within ± this of the level's median are used (at least 2)

"Attack peak of a sample in dB (first 30 ms, louder channel), as the kit builder sorts the layers."
function attack_db(s::Sample)
    n = min(length(s), round(Int, 0.03SR))
    n == 0 && return -120.0
    return 20log10(max(maximum(abs, view(s.l, 1:n)), maximum(abs, view(s.r, 1:n)), 1f-6))
end

_median(x) = (s = sort(x); n = length(s); isodd(n) ? s[(n+1)÷2] : (s[n÷2] + s[n÷2+1]) / 2)

"""
    level_pools(layers, level_gain) -> (ghost, normal, accent)

Recordings per velocity level as `(recording, gain, dB)`: the gain brings it to the level's
target loudness, dB is how much louder than the level's median it was played (for
[`pick_sample`](@ref)).
A normal hit keeps its median loudness (the kit balance is set on it), the accent is at least
`MIN_ACCENT_DB` louder, the ghost note at least `MIN_GHOST_DB` softer. Of the layers of a level
(see `level_layers`) only the recordings near the level's median are used, so a soft recording
raised to normal does not sound duller than its neighbours. Variation is left to `song.human`.
"""
function level_pools(layers::Vector{Vector{Sample}}, lg::NTuple{3,Float32})
    pool = map(1:3) do v
        ss = [s for l in level_layers(v, length(layers)) for s in layers[l]]
        ss, attack_db.(ss) .+ 20log10(lg[v])
    end
    any(p -> isempty(p[1]), pool) && return ntuple(v -> [(s, lg[v], 0f0) for s in pool[v][1]], 3)   # e.g. dry_kit()
    med = [_median(p[2]) for p in pool]
    target = (min(med[1], med[2] - MIN_GHOST_DB), med[2], max(med[3], med[2] + MIN_ACCENT_DB))
    return ntuple(3) do v
        ss, db = pool[v]
        keep = [i for i in eachindex(db) if abs(db[i] - med[v]) <= POOL_DB]
        k = min(2, length(db))
        length(keep) < k && (keep = sortperm(abs.(db .- med[v]))[1:k])
        [(ss[i], Float32(lg[v] * 10^((target[v] - db[i]) / 20)), Float32(db[i] - med[v])) for i in keep]
    end
end

# ---------------------------------------------------------------------------
# Synthesis
# ---------------------------------------------------------------------------

_t(n) = (0:n-1) ./ SR
_n(sec) = round(Int, sec * SR)

function _metal(n, base; rng)
    # six square-wave oscillators at inharmonic frequencies (classic cymbal synthesis)
    freqs = (205.3, 304.4, 369.6, 522.7, 540.0, 800.0) .* base
    t = _t(n)
    x = zeros(n)
    for f in freqs
        ph = rand(rng)
        x .+= sign.(sin.(2π .* (f .* t .+ ph)))
    end
    return x
end

function synth_sound(id::AbstractString)
    rng = MersenneTwister(hash(id))
    noise(n) = 2 .* rand(rng, n) .- 1
    if id == "Kick"
        n = _n(0.6); t = _t(n)
        f = 48 .+ 110 .* exp.(-t ./ 0.035)
        ph = cumsum(2π .* f ./ SR)
        click = highpass!(noise(n), 2000) .* exp.(-t ./ 0.003)
        return finish(sin.(ph) .* exp.(-t ./ 0.28) .+ 0.25 .* click)
    elseif id == "Snare"
        n = _n(0.45); t = _t(n)
        tone = (sin.(2π * 185 .* t) .+ 0.5 .* sin.(2π * 330 .* t)) .* exp.(-t ./ 0.06)
        nz = highpass!(noise(n), 1200) .* exp.(-t ./ 0.14)
        return finish(0.6 .* tone .+ nz)
    elseif id == "Rim"
        n = _n(0.12); t = _t(n)
        tone = sin.(2π * 520 .* t) .* exp.(-t ./ 0.02)
        nz = bandpass!(noise(n), 2500, 2.0) .* exp.(-t ./ 0.008)
        return finish(tone .+ 3 .* nz)
    elseif id in ("HiHat", "HHOpen", "HHPedal")
        dec = id == "HiHat" ? 0.045 : id == "HHOpen" ? 0.35 : 0.03
        n = _n(dec * 7); t = _t(n)
        x = _metal(n, 1.0; rng) .+ 0.5 .* noise(n)
        bandpass!(x, id == "HHPedal" ? 6000 : 9000, 0.9)
        highpass!(x, 5000)
        return finish(x .* exp.(-t ./ dec))
    elseif id in ("Tom", "Tom2", "FloorTom")
        f0 = id == "Tom" ? 190.0 : id == "Tom2" ? 145.0 : 105.0
        n = _n(0.9); t = _t(n)
        f = f0 .* (1 .+ 0.35 .* exp.(-t ./ 0.05))
        ph = cumsum(2π .* f ./ SR)
        nz = lowpass!(noise(n), 3000) .* exp.(-t ./ 0.01)
        return finish(sin.(ph) .* exp.(-t ./ 0.35) .+ 0.2 .* nz)
    elseif id == "Ride"
        n = _n(2.5); t = _t(n)
        x = _metal(n, 1.7; rng)
        bandpass!(x, 5000, 0.6)
        ping = highpass!(noise(n), 6000) .* exp.(-t ./ 0.01)
        return finish(x .* exp.(-t ./ 0.9) .+ 0.6 .* ping)
    elseif id == "RideBell"
        n = _n(2.0); t = _t(n)
        x = sum(a .* sin.(2π * f .* t) for (f, a) in ((610, 1.0), (1410, 0.6), (2330, 0.4), (3170, 0.25)))
        return finish(x .* exp.(-t ./ 0.7))
    elseif id == "Crash"
        n = _n(3.0); t = _t(n)
        x = 0.4 .* _metal(n, 2.1; rng) .+ noise(n)
        highpass!(x, 3500)
        att = min.(1.0, t ./ 0.002)
        return finish(x .* att .* exp.(-t ./ 0.9))
    elseif id == "RideCrash"                               # a larger, heavier cymbal: darker and longer
        n = _n(3.5); t = _t(n)
        x = 0.6 .* _metal(n, 1.5; rng) .+ 0.8 .* noise(n)
        bandpass!(x, 4200, 0.5)
        highpass!(x, 1500)
        att = min.(1.0, t ./ 0.002)
        return finish(x .* att .* exp.(-t ./ 1.2))
    end
    error(L("Unbekanntes Instrument {1}", id))
end

"Synthetic kit: one layer per track (dynamics via level only)."
function synth_kit()
    layers = [[[Sample(synth_sound(id))]] for id in TRACK_IDS]
    pan = Float32[0, -0.2, -0.2, -0.35, -0.35, -0.35, -0.1, 0.15, 0.4, 0.35, 0.35, -0.4, 0.35]
    gain = Float32[1.0, 0.8, 0.7, 0.45, 0.45, 0.4, 0.8, 0.8, 0.8, 0.35, 0.4, 0.4, 0.4]
    choke = [0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0]
    return Kit("Synth", layers, pan, gain, choke)
end

"Click for count-in/metronome (high = downbeat of the bar)."
function click_sound(hi::Bool)
    n = _n(0.05); t = _t(n)
    f = hi ? 1800.0 : 1200.0
    return Sample(finish(sin.(2π * f .* t) .* exp.(-t ./ 0.008); peak = 0.8))
end

# ---------------------------------------------------------------------------
# WAV kits
# ---------------------------------------------------------------------------

"Resample to `SR` (sinc, see `resample_sinc`)."
resample(x::AbstractVector, fs::Real) = resample_sinc(x, fs, SR)

"Load a WAV file as a `Sample` (mono or stereo; with more than 2 channels only channels 1 and 2 are used, `stereo = false` sums all)."
function load_sample(path; stereo::Bool = true)
    y, fs = WAV.wavread(path; format = "double")
    nch = size(y, 2)
    if nch == 1 || !stereo
        return trim_onset(Sample(resample(vec(sum(y; dims = 2)) ./ nch, fs)))
    end
    l = resample(view(y, :, 1), fs)
    r = resample(view(y, :, 2), fs)
    return trim_onset(Sample(l, r))
end

load_wav_mono(path) = load_sample(path; stereo = false)

"""
Align a sample's attack with the grid point: cut everything up to `pre` seconds before the
level first exceeds `thresh` x peak, and fade in the remainder smoothly.
Important e.g. for the hi-hat pedal, which has ~15 ms of quiet pre-noise before the "chick".
"""
function trim_onset(s::Sample; thresh = 0.1, pre = 0.001)
    env = isstereo(s) ? max.(abs.(s.l), abs.(s.r)) : abs.(s.l)
    pk = maximum(env; init = 0f0)
    pk == 0 && return s
    i = findfirst(>(thresh * pk), env)
    np = round(Int, pre * SR)
    k = i - np
    k <= 1 && return s
    cut(x) = (y = x[k:end]; for j in 1:np; y[j] *= Float32((j - 1) / np); end; y)
    return isstereo(s) ? Sample(cut(s.l), cut(s.r)) : Sample(cut(s.l))
end

"""
    load_kit(dir) -> Kit

Load a kit from `dir/kit.toml`. Each track supports two formats:

- `file = "36-Pearl-22-Kick"`: files `<file>-1.wav` ... `<file>-N.wav` (soft -> loud),
  or a single `<file>.wav` (see `kits/BlackPearl/kit.toml`).
- `folder = "Kick"`: folder with `<layer>-<rr>.wav`, e.g. `01-1.wav`, `01-2.wav`, `02-1.wav` ...
  (layers soft -> loud, several round-robins per layer).

Missing tracks are filled with synthetic sounds.
"""
function load_kit(dir::AbstractString; fallback::Kit = synth_kit())
    cfg = TOML.parsefile(joinpath(dir, "kit.toml"))
    name = get(cfg, "name", basename(dir))
    tr = get(cfg, "tracks", Dict{String,Any}())
    layers = deepcopy(fallback.layers)
    pan = copy(fallback.pan); gain = copy(fallback.gain); choke = copy(fallback.choke)
    for (k, id) in enumerate(TRACK_IDS)
        haskey(tr, id) || continue
        t = tr[id]
        ls = haskey(t, "folder") ? load_folder_layers(joinpath(dir, t["folder"])) :
                                    load_prefix_layers(dir, t["file"])
        if isempty(ls)
            @warn L("Kit {1}: keine Samples für {2} gefunden, nutze Synth-Klang", name, id) t
        else
            layers[k] = ls
        end
        pan[k] = get(t, "pan", pan[k])
        gain[k] = get(t, "gain", 1.0)
        choke[k] = get(t, "choke", 0)
    end
    t1, t2, tf = track_index("Tom"), track_index("Tom2"), track_index("FloorTom")
    if !haskey(tr, "Tom2") && haskey(tr, "Tom") && layers[t1] !== fallback.layers[t1]
        layers[t2] = lower_tom(layers[t1])
        pan[t2] = (pan[t1] + pan[tf]) / 2
        gain[t2] = gain[t1]
        choke[t2] = 0
    end
    tr_, tc, tx = track_index("Ride"), track_index("Crash"), track_index("RideCrash")
    if !haskey(tr, "RideCrash") && all(t -> layers[t] !== fallback.layers[t], (tr_, tc))
        layers[tx] = ride_crash(layers[tr_], layers[tc], Float32(gain[tr_]), Float32(gain[tc]))
        pan[tx] = pan[tr_]; gain[tx] = 1f0; choke[tx] = 0
    end
    lg = get(cfg, "level_gain", collect(DEFAULT_LEVEL_GAIN))
    return Kit(name, layers, pan, gain, choke, Tuple(Float32.(lg)))
end

"Semitones between tom 1 and a tom 2 made from it (kits recorded with two toms only)."
const TOM2_SEMITONES = 3

"""
    lower_tom(layers; semitones = TOM2_SEMITONES) -> layers

Tom 2 for a kit without one: the samples of tom 1 played slower, so `semitones` lower and a
little longer, as a larger drum would sound.
"""
function lower_tom(layers::Vector{Vector{Sample}}; semitones::Real = TOM2_SEMITONES)
    fs = SR * 2.0^(-semitones / 12)
    low(x) = resample_sinc(x, fs, SR; taps = 8)          # toms: little high end, 8 taps are plenty
    return [[isstereo(s) ? Sample(low(s.l), low(s.r)) : Sample(low(s.l)) for s in l] for l in layers]
end

"Semitones the crash is tuned down for a ride crash made from it: a ride is the larger, heavier cymbal."
const RIDE_CRASH_SEMITONES = 4

"""
    ride_crash(ride, crash, gride, gcrash) -> layers

The ride struck on its edge like a crash, for a kit without such a recording: the crash tuned
down, on the side where the ride stands, with the stroke on the ride on top. `gride` and `gcrash`
are the gains of the two tracks in the kit, the result needs none. At most two recordings per layer.
"""
function ride_crash(ride::Vector{Vector{Sample}}, crash::Vector{Vector{Sample}}, gride::Float32, gcrash::Float32)
    low(x) = slower(x, 2.0^(-RIDE_CRASH_SEMITONES / 12))
    side(ls) = (s = ls[end][1]; sum(abs2, s.r) - sum(abs2, s.l))
    swap = side(ride) * side(crash) < 0
    function mix(r, c)
        n = max(length(r), length(c))
        x = zeros(Float32, n)
        x[1:length(c)] .+= gcrash .* c
        x[1:length(r)] .+= 0.8f0 * gride .* r
        return x
    end
    return map(enumerate(crash)) do (l, recs)
        rl = ride[clamp(round(Int, l / length(crash) * length(ride)), 1, length(ride))]
        map(enumerate(first(recs, 2))) do (k, c)
            r = rl[mod1(k, length(rl))]
            cl = low(c.l); cr = isstereo(c) ? low(c.r) : cl
            swap && ((cl, cr) = (cr, cl))
            isstereo(c) || isstereo(r) ? Sample(mix(r.l, cl), mix(r.r, cr)) : Sample(mix(r.l, cl))
        end
    end
end

"`x` played at `speed` (< 1 = slower and lower), cubic interpolation: fast, and nothing can alias."
function slower(x::Vector{Float32}, speed::Real)
    n = length(x)
    n < 4 && return copy(x)
    y = Vector{Float32}(undef, floor(Int, (n - 1) / speed))
    @inbounds for k in eachindex(y)
        t = (k - 1) * speed
        i = floor(Int, t); f = Float32(t - i)
        a, b, c, d = x[max(i, 1)], x[i+1], x[min(i + 2, n)], x[min(i + 3, n)]
        y[k] = b + 0.5f0 * f * (c - a + f * (2a - 5b + 4c - d + f * (3 * (b - c) + d - a)))
    end
    return y
end

function load_prefix_layers(dir, prefix)
    ls = Vector{Sample}[]
    l = 1
    while isfile(joinpath(dir, "$prefix-$l.wav"))
        push!(ls, [load_sample(joinpath(dir, "$prefix-$l.wav"))])
        l += 1
    end
    if isempty(ls) && isfile(joinpath(dir, "$prefix.wav"))
        push!(ls, [load_sample(joinpath(dir, "$prefix.wav"))])
    end
    return ls
end

function load_folder_layers(folder)
    isdir(folder) || return Vector{Sample}[]
    byl = Dict{Int,Vector{Sample}}()
    for f in sort(readdir(folder))
        m = match(r"^(\d+)-(\d+)\.wav$"i, f)
        m === nothing && continue
        push!(get!(byl, parse(Int, m[1]), Sample[]), load_sample(joinpath(folder, f)))
    end
    return [byl[l] for l in sort(collect(keys(byl)))]
end

const KIT_DIR = normpath(joinpath(@__DIR__, "..", "kits"))

"Kit folders: the kits shipped with the package, then the user's built/downloaded kits."
kit_dirs() = unique([KIT_DIR, user_kit_dir()])

"""
    KitEntry

A kit in the kit menu: name plus how to get it (kit folder or synth constructor). The samples
are only read by `get_kit` (and then kept in `KIT_CACHE`), so listing the kits costs nothing.
"""
struct KitEntry
    name::String
    src::Union{String,Function}           # kit folder, or function returning a synth kit
end

"Loaded kits: key = kit folder (or synth name), value = (mtime of kit.toml, kit)."
const KIT_CACHE = Dict{String,Tuple{Float64,Kit}}()
const KIT_CACHE_LOCK = ReentrantLock()

const SYNTH_KIT = Ref{Union{Kit,Nothing}}(nothing)
cached_synth_kit() = (SYNTH_KIT[] === nothing && (SYNTH_KIT[] = synth_kit()); SYNTH_KIT[]::Kit)

"""
    kit_entries(dirs = kit_dirs()) -> Vector{KitEntry}

All kits without loading samples: WAV kits from the kit folders (alphabetical by folder, a folder
name appears once; the package's own `kits/` wins, a hidden folder of the same name is reported
once as a warning), followed by the 808- and 909-style synth kits. Temporary build folders
(`*.building`, `*.old`) are skipped.
"""
function kit_entries(dirs = kit_dirs())
    found = Dict{String,String}()                       # kit folder name => path
    for dir in (dirs isa AbstractString ? [dirs] : dirs)
        isdir(dir) || continue
        for d in sort(readdir(dir; join = true))
            isfile(joinpath(d, "kit.toml")) || continue
            occursin(r"\.(building|old)$", d) && continue  # unfinished or replaced build
            if haskey(found, basename(d))
                @warn L("Kit-Ordner {1} wird ignoriert, {2} hat Vorrang", d, found[basename(d)]) _id = d maxlog = 1
                continue
            end
            found[basename(d)] = d
        end
    end
    es = KitEntry[]
    for name in sort(collect(keys(found)))
        try
            cfg = TOML.parsefile(joinpath(found[name], "kit.toml"))
            push!(es, KitEntry(get(cfg, "name", name), found[name]))
        catch e
            @warn L("Kit {1} konnte nicht geladen werden", name) exception = e
        end
    end
    push!(es, KitEntry("808 (Synth)", kit_808), KitEntry("909 (Synth)", kit_909), KitEntry(TAIKO_KIT, kit_taiko))
    return es
end

"""
    get_kit(e::KitEntry) -> Kit

Loads the kit (once; again only if its kit.toml changed). If the samples cannot be read, the
synth kit is returned under the kit's name.
"""
function get_kit(e::KitEntry)
    key = e.src isa String ? e.src : e.name
    mt = e.src isa String ? mtime(joinpath(e.src, "kit.toml")) : 0.0
    lock(KIT_CACHE_LOCK) do
        c = get(KIT_CACHE, key, nothing)
        c !== nothing && c[1] == mt && return c[2]
        t0 = time()
        kit = try
            e.src isa String ? load_kit(e.src; fallback = cached_synth_kit()) : e.src()
        catch err
            @warn L("Kit {1} konnte nicht geladen werden", e.name) exception = err
            s = cached_synth_kit()
            Kit(e.name, s.layers, s.pan, s.gain, s.choke, s.level_gain)
        end
        logev("kit loaded"; name = e.name, seconds = round(time() - t0; digits = 2),
              samples = sum(length(l) for ls in kit.layers for l in ls; init = 0))
        KIT_CACHE[key] = (mt, kit)
        return kit
    end
end

"""
    available_kits(dirs = kit_dirs()) -> Vector{Kit}

All kits, loaded (see `kit_entries`). The basic synth kit only serves as a fallback for missing
samples.
"""
available_kits(dirs = kit_dirs()) = [get_kit(e) for e in kit_entries(dirs)]

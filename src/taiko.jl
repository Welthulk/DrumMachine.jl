# Taiko ensemble: a synthesised kit (no samples, built at startup like the 808 and 909 kits) for
# songs in the style "taiko" (see `TAIKO_TRACKS`), and the kit built from recordings on request.

const TAIKO_KIT = "Taiko (Synth)"

# Modes of a round skin relative to its fundamental.
const MEMBRANE = (1.0, 1.59, 2.14, 2.30, 2.65, 2.92, 3.16, 3.50)

"""
Stroke on the skin of a drum with fundamental `f0`: the modes of a membrane, the higher the
shorter, the pitch a little higher while the blow still stretches the skin, and the thud of the
bachi. `dec` is the decay time of the fundamental in seconds, `bright` the share of the upper
modes, `stick` the share of the blow itself.
"""
function taiko_don(rng, f0, dec; bright = 0.5, stick = 0.3, bend = 0.06, len = 5dec)
    n = _n(len); t = _t(n)
    x = zeros(n)
    for (k, m) in enumerate(MEMBRANE)
        a = k == 1 ? 1.0 : bright / (k - 0.3)^0.9
        f = f0 * m * (1 + 0.01 * randn(rng)) .* (1 .+ bend .* _env(t, 0.03 + 0.25dec / k))
        x .+= a .* _sweep(f) .* _env(t, dec / (1 + 0.75 * (k - 1)))
    end
    thud = lowpass!(_noise(rng, n), min(8000, 14 * f0 + 900)) .* _env(t, 0.006)
    slap = bandpass!(_noise(rng, n), 6 * f0 + 300, 0.8) .* _env(t, 0.02)
    x .+= stick .* (thud .+ 0.6 .* slap)
    return finish(_sat(x ./ maximum(abs, x), 1.4); fade = 0.02)
end

"""
Stroke on the wooden rim: a hard knock of wood on wood. `f` is the lowest tone of the wood; as in
recordings most of the sound lies between 0.5 and 2 kHz, with a short crack above it. `dec` is the
decay time of the lowest tone, `shell` how much the drum (`f0`) answers.
"""
function taiko_ka(rng, f, dec; shell = 0.0, f0 = 100.0)
    n = _n(max(0.15, 8dec)); t = _t(n)
    x = zeros(n)
    for (k, (m, a)) in enumerate(((1.0, 0.8), (1.83, 1.0), (2.71, 0.9), (3.94, 0.4), (5.6, 0.2)))
        x .+= a .* sin.(2π * m * f .* t .+ 0.9k) .* _env(t, dec / k^0.7)
    end
    x .+= 1.0 .* highpass!(highpass!(_noise(rng, n), 2500), 2500) .* _env(t, 0.0018)      # the blow itself
    x .+= 1.2 .* bandpass!(_noise(rng, n), 2.2f, 1.0) .* _env(t, 0.45dec)
    x = _sat(x ./ maximum(abs, x), 2.0)
    shell > 0 && (x .+= shell .* sin.(2π * f0 .* t) .* _env(t, 0.05))
    return finish(x)
end

# Partials of the small bronze gong (frequency ratio, level).
const KANE_PARTIALS = ((1.0, 1.0), (1.48, 0.7), (2.07, 0.55), (2.71, 0.5), (3.42, 0.35), (4.9, 0.25))

"Kane (atarigane): `open` rings (chan), otherwise the hand damps it (chi)."
function taiko_kane(rng, open::Bool)
    dec = open ? 0.5 : 0.04
    n = _n(open ? 2.0 : 0.25); t = _t(n)
    f0 = open ? 1180.0 : 1320.0
    x = zeros(n)
    for (k, (m, a)) in enumerate(KANE_PARTIALS)
        e = _env(t, dec / (1 + 0.35 * (k - 1)))
        x .+= a .* (sin.(2π * f0 * m .* t .+ 0.7k) .+ 0.5 .* sin.(2π * f0 * m * 1.004 .* t)) .* e
    end
    x .+= 0.5 .* maximum(abs, x) .* highpass!(_noise(rng, n), 5000) .* _env(t, 0.004)   # the horn mallet on the bronze
    return finish(x)
end

"Chappa: two small hand cymbals struck together."
function taiko_chappa(rng)
    n = _n(1.6); t = _t(n)
    m = _metal6(t; scale = 3.1)
    x = bandpass!(copy(m), 5200, 1.0) .+ 0.8 .* bandpass!(copy(m), 8800, 1.2) .+ 0.5 .* highpass!(_noise(rng, n), 6000)
    highpass!(x, 2500)
    x ./= maximum(abs, x)
    for (f, a) in ((2950.0, 0.16), (4380.0, 0.12), (6120.0, 0.09))      # the bells of the two cymbals
        x .+= a .* sin.(2π * f .* t) .* _env(t, 0.35)
    end
    return finish(x .* min.(1.0, t ./ 0.001) .* (0.75 .* _env(t, 0.32) .+ 0.25 .* _env(t, 0.05)))
end

"Suzu: a handful of small bells, three at once and the others rattling after."
function taiko_suzu(rng)
    n = _n(0.9)
    x = zeros(n)
    for k in 1:14
        f = 2600 + 3800 * rand(rng)
        i0 = _n(k > 3 ? 0.075 * rand(rng) : 0.0) + 1
        t = _t(n - i0 + 1)
        x[i0:end] .+= (0.5 + 0.5 * rand(rng)) .* (sin.(2π * f .* t) .+ 0.4 .* sin.(2π * 2.76f .* t)) .* _env(t, 0.06 + 0.12 * rand(rng))
    end
    return finish(highpass!(x, 1800))
end

"Sound of taiko track `id` (see `TAIKO_TRACKS`)."
function taiko_sound(id::AbstractString)
    rng = MersenneTwister(hash(("taiko", id)))
    id == "ODaiko" && return taiko_don(rng, 58.0, 0.85; bright = 0.45, stick = 0.25, len = 3.2)
    id == "ODaikoKa" && return taiko_ka(rng, 480.0, 0.024; shell = 0.1, f0 = 58.0)
    id == "Chu" && return taiko_don(rng, 98.0, 0.42; bright = 0.55, stick = 0.35)
    id == "ChuKa" && return taiko_ka(rng, 600.0, 0.02; shell = 0.06, f0 = 98.0)
    id == "Ko" && return taiko_don(rng, 152.0, 0.28; bright = 0.6, stick = 0.4)
    id == "KoKa" && return taiko_ka(rng, 760.0, 0.017; shell = 0.04, f0 = 152.0)
    id == "Shime" && return taiko_don(rng, 345.0, 0.085; bright = 0.8, stick = 0.5, bend = 0.02, len = 0.6)
    id == "ShimeKa" && return taiko_ka(rng, 980.0, 0.013)
    id == "Kane" && return taiko_kane(rng, true)
    id == "KaneChi" && return taiko_kane(rng, false)
    id == "Chappa" && return taiko_chappa(rng)
    id == "Suzu" && return taiko_suzu(rng)
    error("Unbekanntes Instrument $id")
end

"""
    kit_taiko() -> Kit

The synthesised taiko ensemble: o-daiko, chu-daiko, ko-daiko and shime, each with the stroke on
the skin and on the rim, kane (ringing and damped), chappa and suzu, on the tracks of
`TAIKO_TRACKS`. The damped kane stops the ringing one.
"""
function kit_taiko()
    layers = [[[Sample(taiko_sound(id))]] for id in TAIKO_IDS]
    push!(layers, layers[end])                             # the ride crash, not used here: chappa
    #              O     Chu    ChuKa  Shime ShimeKa Suzu  Ko    KoKa  OKa   chi    chan   Chappa
    pan = Float32[0.0, -0.15, -0.15, 0.3,  0.3,   0.45, 0.15, 0.15, 0.0, -0.4,  -0.4,  -0.3, -0.3]
    gain =       [1.0,  0.85,  0.9,  0.7,  0.75,  0.3,  0.8,  0.8,  0.85, 0.3,   0.35,  0.35, 0.35]      # the rim cuts through
    choke = [0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 0, 0]
    return Kit(TAIKO_KIT, layers, pan, Float32.(0.5 .* gain), choke, (0.4f0, 0.72f0, 1.0f0))
end

# ---------------------------------------------------------------------------
# Calls (kakegoe): short words the players call out, set per pattern (`Pattern.calls`)
# ---------------------------------------------------------------------------

const CALL_GAIN = 0.45f0
# Formants of the vowels in Hz: they make a buzz sound like a, e, i, o or u.
const FORMANTS = Dict('a' => (780.0, 1250.0, 2600.0), 'e' => (480.0, 1900.0, 2600.0), 'i' => (310.0, 2250.0, 3000.0),
                      'o' => (480.0, 850.0, 2600.0), 'u' => (340.0, 780.0, 2300.0))

"Words that are no call but the players' sticks struck together (score and file treat them as calls)."
const STICK_WORDS = ("klack", "klick", "clack", "click", "kachi")
is_sticks(word::AbstractString) = lowercase(word) in STICK_WORDS

"Two thick wooden sticks struck together: a dry knock with a bright edge."
function sticks_sound()
    n = _n(0.12); t = _t(n)
    x = zeros(n)
    for (f, a, dec) in ((1180.0, 1.0, 0.016), (1730.0, 0.7, 0.012), (2950.0, 0.5, 0.008), (4400.0, 0.25, 0.005))
        x .+= a .* sin.(2π * f .* t) .* _env(t, dec)
    end
    x .+= 0.8 .* bandpass!(_noise(MersenneTwister(5), n), 3500.0, 0.8) .* _env(t, 0.0025)
    return Sample(finish(_sat(x ./ maximum(abs, x), 1.3); fade = 0.02))
end

"""
A called word as three voices of different pitch, synthesised syllable by syllable: the consonant
as noise or a burst, the vowel as a falling buzz through its formants, a closing p, t or k as a
sudden stop. S is spoken sharp and short, so *Su* sounds like "tsu!"; *Tscha* starts the same way, with
a harder t. A word with a closing i or y (*Hey*) is a short, high shout that glides there from the
vowel before it.
"""
function call_sound(word::AbstractString)
    is_sticks(word) && return sticks_sound()
    rng = MersenneTwister(hash(("call", word)))
    w = filter(in('a':'z'), replace(lowercase(word), 'ä' => 'e', 'ö' => 'o', 'ü' => 'u'))
    sylls = [(m[1], m[2][1], m[3] !== nothing, m[4]) for m in
             eachmatch(r"([^aeiou]*)([aeiou])(?:([aeou]*[iy])(?![aeiou])|[aeiou]*)((?:[^aeiou]+$)?)", w)]
    isempty(sylls) && (sylls = [("h", 'a', false, "")])
    x = Float64[]
    for (on, vowel, glide, off) in sylls
        stop = !isempty(off) && last(off) in "ptkbdg"
        hiss = !isempty(on) && (first(on) in "scz" || startswith(on, "ts"))
        n = _n(hiss ? 0.075 : stop ? 0.15 : glide ? 0.085 : length(sylls) > 1 ? 0.19 : 0.27); t = _t(n)
        breath = hiss ? 0.8 : 0.25                         # share of breath in the voice
        v = zeros(n)
        for f0 in (148.0, 171.0, 206.0)
            ph = cumsum((glide ? 1.7 : 1.0) * f0 * (1 + 0.03 * randn(rng)) .* (0.92 .+ 0.2 .* _env(t, 0.09)) ./ SR) .+ rand(rng)
            v .+= 2 .* (ph .- floor.(ph)) .- 1
        end
        v = v ./ 3 .+ breath .* _noise(rng, n)
        s = zeros(n)
        to_i = glide ? clamp.((t .- 0.025) ./ 0.035, 0.0, 1.0) : zeros(n)            # e.g. Hey: e, then i
        for (form, share) in ((FORMANTS[vowel], 1 .- to_i), (FORMANTS['i'], to_i)), (f, a, q) in zip(form, glide ? (0.6, 1.0, 0.7) : (1.0, 0.7, 0.35), (5.0, 8.0, 12.0))
            any(>(0), share) && (s .+= a .* share .* bandpass!(copy(v), f, q))
        end
        s .*= min.(1.0, t ./ 0.012) .* min.(1.0, (t[end] .- t) ./ (stop ? 0.008 : hiss ? 0.05 : glide ? 0.035 : 0.09)) ./ maximum(abs, s)
        lead = hiss ? 0.03 : !isempty(on) && first(on) in "hj" ? (glide ? 0.025 : 0.04) : 0.0
        y = [zeros(_n(lead)); s]
        ty = _t(length(y))
        if hiss
            ts = bandpass!(highpass!(_noise(rng, length(y)), 5000), 9000.0, 1.2)      # a hiss between 7 and 11 kHz
            y .= 0.6 .* y .+ 1.3 ./ maximum(abs, ts) .* ts .* min.(1.0, ty ./ 0.0005) .* _env(ty, 0.026)
            startswith(on, "tsch") && (y .+= 0.7 .* bandpass!(_noise(rng, length(y)), 4500.0, 1.0) .* _env(ty, 0.004))     # the t
        elseif lead > 0
            y .+= (glide ? 2.0 : 0.5) .* bandpass!(_noise(rng, length(y)), FORMANTS[vowel][2], 1.5) .* min.(1.0, ty ./ (glide ? 0.004 : 0.015)) .* _env(ty, glide ? 0.02 : 0.04)
        elseif !isempty(on) && first(on) in "dtkgpb"
            y .+= 0.6 .* bandpass!(_noise(rng, length(y)), first(on) in "dt" ? 2800.0 : first(on) in "kg" ? 1500.0 : 700.0, 1.0) .* _env(ty, 0.006)
        end
        if stop                                            # lips or tongue close, then a small burst
            m = _n(0.05); tm = _t(m)
            append!(y, zeros(_n(0.04)), 0.3 .* bandpass!(_noise(rng, m), last(off) in "pb" ? 800.0 : 2600.0, 1.0) .* _env(tm, 0.008))
        end
        append!(x, y)
    end
    return Sample(finish(_sat(x ./ maximum(abs, x), 1.6); fade = 0.01))
end

"Folder for own recordings of the calls: `su.wav` replaces the synthesised *Su*."
call_dir() = joinpath(data_dir(), "calls")

"Sound of a called word: an own recording from `call_dir`, else synthesised."
function call_sample(w::AbstractString)
    f = joinpath(call_dir(), lowercase(w) * ".wav")
    try
        return isfile(f) ? load_sample(f) : call_sound(w)
    catch e
        @warn L("Aufnahme {1} nicht lesbar", f) exception = e
        return call_sound(w)
    end
end

"Sounds of all words called out in `song`, added to `out`."
function call_samples(song, out = Dict{String,Sample}())
    for p in song.patterns, (_, _, w) in p.calls
        haskey(out, w) || (out[w] = call_sample(w))
    end
    return out
end

"Words offered for the calls of `song`: the usual ones, then what else the song uses."
call_words(song) = unique!(["Su", "Hey", "Tscha", "Klack", sort!([c[3] for p in song.patterns for c in p.calls])...])

# ---------------------------------------------------------------------------
# Kit "Taiko" from recordings, downloaded and built on request (see `DOWNLOADABLE_KITS`).
# The large drums and the strokes on the rim are real taiko: SCC Taiko Drums by S. Christian
# Collins (samples by Subaqueous and from freesound.org), CC BY-SA 4.0. That library has no small
# drums and no metal, so the rest comes from the Versilian Community Sample Library (CC0), from
# the closest relatives: a rope-tensioned drum without snares for the shime, a struck brake drum
# for the kane, clash cymbals an octave up for the chappa, sleigh bells for the suzu.
# ---------------------------------------------------------------------------

const TAIKO_URL = "https://github.com/floe-audio/Taiko-Drums/releases/download/v1/Floe.Ports.-.Taiko.Drums.Package.zip"
const VCSL_COMMIT = "7f9e4b50cf48d03092cbcb8091c77bc67cd81409"
const VCSL_URL = "https://raw.githubusercontent.com/sgossner/VCSL/$VCSL_COMMIT/"
const VCSL_ROPE = "Membranophones/Struck Membranophones/Snare Drum, Rope Tension/Low/"
const VCSL_TOM = "Membranophones/Struck Membranophones/Tom 1/"
const VCSL_BRAKE = "Idiophones/Struck Idiophones/Brake Drum/"
const VCSL_CLASH = "Idiophones/Struck Idiophones/Clash Cymbals 2/"
const VCSL_BELLS = "Idiophones/Struck Idiophones/Sleigh Bells/"

# The SCC files are all stored at full level, the dynamics are in the velocity ranges of the SFZ.
# These levels in dB put them back in order from the softest to the loudest stroke.
const TAIKO_LADDER = (-28.0, -20.0, -14.0, -8.0, 0.0)
# One sound for the strokes on the rim of all three daiko: the driest sticks of the library.
const TAIKO_RIM = (recs = ["Taiko Lt Sticks-3.flac" => -8.0, "Taiko Lt Sticks-4.flac" => 0.0], up = 0, damp = 0.06, dry = 0.0, len = 0.6, db = -3.0)
const TAIKO_KANE = [VCSL_BRAKE * "BrakeDrum2_Hammer3_v$(v)_rr1_Mid.wav" => NaN for v in 1:3]

"""
The kit "Taiko": per track (drum kit id, see `TAIKO_TRACKS` for the instrument on it) the
recordings as `file => level in dB` (`NaN` = as recorded; a path with a folder is a file of VCSL),
semitones the recording is played higher, decay time in seconds of the damping laid over it
(0 = none), the same for the part above 350 Hz only, which takes away the room and leaves the
tone of the drum, longest sample in seconds, level of a normal hit in dB relative to the chu-daiko.
"""
const TAIKO_RECIPE = [
    "Kick"     => (recs = ["Taiko Drum 4-$k.flac" => TAIKO_LADDER[5-k] for k in 0:4], up = 0, damp = 0.0, dry = 0.2, len = 3.0, db = 1.0),
    "FloorTom" => TAIKO_RIM,
    "Snare"    => (recs = ["Taiko Drum 6-$k.flac" => l for (k, l) in zip((3, 4, 0, 1, 2), TAIKO_LADDER)], up = 0, damp = 0.0, dry = 0.0, len = 2.5, db = 0.0),
    "Rim"      => TAIKO_RIM,
    "Tom"      => (recs = ["taiko1-p.flac" => -20.0, "taiko1-m.flac" => -12.0, "taiko1-f1.flac" => 0.0, "taiko1-f2.flac" => 0.0],
                   up = 5, damp = 0.0, dry = 0.0, len = 1.8, db = -2.0),
    "Tom2"     => TAIKO_RIM,
    "HiHat"    => (recs = [VCSL_ROPE * "RopeSnare_low_ns_Main_vl$(v)_rr$r.wav" => NaN for (v, r) in ((1, 2), (1, 3), (2, 1), (2, 2), (3, 1), (3, 2))],
                   up = 5, damp = 0.15, dry = 0.0, len = 0.8, db = -3.0),
    "HHOpen"   => (recs = [VCSL_TOM * "TomH_rimS_v$(v)_rr$(r)_Mid.wav" => NaN for v in (2, 4) for r in 1:2], up = 5, damp = 0.0, dry = 0.0, len = 0.4, db = -4.0),
    "HHPedal"  => (recs = [VCSL_BELLS * f => NaN for f in ("Sleighbells_Hit_rr1_Mid.wav", "Sleighbells_Hit_rr2_Mid.wav", "sleighbell2_hit_2.wav", "sleighbell2_hit_loud.wav")],
                   up = 0, damp = 0.0, dry = 0.0, len = 1.2, db = -12.0),
    "Ride"     => (recs = TAIKO_KANE, up = 5, damp = 0.03, dry = 0.0, len = 0.3, db = -10.0),
    "RideBell" => (recs = TAIKO_KANE, up = 3, damp = 0.35, dry = 0.0, len = 1.2, db = -9.0),
    "Crash"    => (recs = [VCSL_CLASH * "cymbal_crash2_mp1.wav" => NaN, VCSL_CLASH * "cymbal_crash2_f1.wav" => NaN], up = 12, damp = 0.5, dry = 0.0, len = 1.6, db = -9.0),
]

"Percent-encodes one part of a URL path (the VCSL folders have spaces and commas)."
url_escape(s::AbstractString) = join(isletter(Char(c)) && c < 0x80 || isdigit(Char(c)) || Char(c) in "-._~" ? string(Char(c)) :
                                     string('%', uppercase(string(c; base = 16, pad = 2))) for c in codeunits(s))

"""
One recording for the kit "Taiko": leading silence cut, brought to `db` (unless `NaN`), damped
with decay time `damp`, the part above 350 Hz with decay time `dry` from 30 ms on (less room), and
with a sample rate that plays it `up` semitones higher.
"""
function taiko_recording(path, db, up, damp, dry = 0.0)
    y, fs = endswith(path, ".flac") ? read_flac(path) : WAV.wavread(path; format = "double")
    pk = maximum(abs, y)
    pk > 0 || error(L("Keine Aufnahme für {1}", basename(path)))
    i0 = something(findfirst(>(0.02pk), vec(maximum(abs, y; dims = 2))), 1)
    y = y[max(1, i0 - round(Int, 0.002fs)):end, :]
    isnan(db) || (y = y .* (10^(db / 20) / pk))
    damp > 0 && (y = y .* exp.(-(0:size(y, 1)-1) ./ (damp * fs)))
    if dry > 0
        a = exp(-2π * 350 / fs)
        for c in axes(y, 2)
            l1 = l2 = 0.0
            for i in axes(y, 1)
                l1 = (1 - a) * y[i, c] + a * l1; l2 = (1 - a) * l1 + a * l2
                y[i, c] = l2 + (y[i, c] - l2) * exp(-max(0.0, i / fs - 0.03) / dry)
            end
        end
    end
    return y, fs * 2^(up / 12)
end

"""
    build_taiko(; src = nothing, dest = joinpath(user_kit_dir(), "Taiko"), log = println)

Downloads (14 MB) and builds the kit "Taiko" from recordings (see `TAIKO_RECIPE`). `src`: a folder
that already holds the files, the FLAC files of SCC Taiko Drums anywhere below it and the VCSL
files under their path in that library.
"""
function build_taiko(; src = nothing, dest = joinpath(user_kit_dir(), "Taiko"), log = println, progress = no_progress)
    files = unique(f for (_, r) in TAIKO_RECIPE for (f, _) in r.recs)
    vcsl = filter(f -> occursin('/', f), files)
    if src === nothing
        src = joinpath(cache_dir(), "Taiko")
        if !isfile(joinpath(src, "scc", "ok"))
            zip = fetch_file(TAIKO_URL, joinpath(src, "scc.zip"), "Taiko"; log, progress = (ph, f) -> progress(ph, 0.6f))
            log(L("{1} wird entpackt …", "Taiko"))
            rm(joinpath(src, "scc"); recursive = true, force = true)
            extract(zip, joinpath(src, "scc"), ["*.flac"])
            touch(joinpath(src, "scc", "ok"))
        end
        for (k, f) in enumerate(vcsl)
            fetch_file(VCSL_URL * join(url_escape.(split(f, '/')), '/'), joinpath(src, split(f, '/')...), "Taiko"; log = _ -> nothing)
            progress(:download, 0.6 + 0.4k / length(vcsl))
        end
    end
    flacs = Dict(basename(joinpath(d, f)) => joinpath(d, f) for (d, _, fs) in walkdir(src) for f in fs if endswith(f, ".flac"))
    where(f) = occursin('/', f) ? joinpath(src, split(f, '/')...) : get(flacs, f, "")
    gone = filter(f -> !isfile(where(f)), files)
    isempty(gone) || error(L("Dateien fehlen in {1}", src) * ": " * join(first(gone, 3), ", "))
    sources = [id => Function[() -> taiko_recording(where(f), db, r.up, r.damp, r.dry) for (f, db) in r.recs] for (id, r) in TAIKO_RECIPE]
    names = join(("$id = $(TAIKO_TRACKS[track_index(id)][2])" for (id, _) in TAIKO_RECIPE), ", ")
    build_kit(dest, "Taiko", sources; log, progress, choke = ("Ride", "RideBell"),
        maxlen = Dict(id => r.len for (id, r) in TAIKO_RECIPE), balance = Dict(id => r.db for (id, r) in TAIKO_RECIPE),
        header = "# Built by DrumMachine.jl (build_taiko) – taiko ensemble for songs with style = \"taiko\"\n# Tracks: $names",
        license = """
        Taiko – kit for DrumMachine.jl, built from two sample libraries.
        License of this kit: Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)
                 https://creativecommons.org/licenses/by-sa/4.0/

        O-Daiko, Chu-Daiko, Ko-Daiko and all strokes on their rims:
        SCC Taiko Drums v1.0 by S. Christian Collins (www.schristiancollins.com), CC BY-SA 4.0,
        in the FLAC version of the Floe team. Most samples by Subaqueous (Free Taiko Drum Rack,
        subaqueousmusic.com, CC BY-SA 4.0), some from freesound.org by whatsanickname4u (CC BY 3.0).
        Source: $TAIKO_URL

        Shime, Kane, Chappa and Suzu are not recordings of these instruments but of close relatives:
        rope-tensioned drum without snares and the rim of a tom (Shime), struck brake drum (Kane),
        clash cymbals (Chappa), sleigh bells (Suzu), from the Versilian Community Sample Library
        by Versilian Studios LLC, CC0 1.0.
        Source: https://github.com/sgossner/VCSL (commit $VCSL_COMMIT)

        Changes by DrumMachine.jl: selection of single recordings, levels of the SCC recordings set
        by their velocity ranges, Ko-Daiko 5 semitones up, Shime 5, Kane 3 and 5, Chappa 12 semitones
        up, Shime, Kane, Chappa and the rims damped, the upper part of the O-Daiko damped, leading silence cut, resampling to 44.1 kHz,
        trimming/fading, conversion to 16 bit, level matching.
        """)
end

# Kit "Taiko 2": own recordings, finished kit in an asset of a release of this repository. A changed
# kit gets a new release tag, so the address of an older program version keeps working.
const TAIKO2_URL = "https://github.com/Welthulk/DrumMachine.jl/releases/download/kit-taiko-2/Taiko2.zip"

"""
    build_taiko2(; src = nothing, dest = joinpath(user_kit_dir(), "Taiko2"), log = println)

Downloads (8 MB) and unpacks the kit "Taiko 2": o-daiko, chu-daiko, shime and the strokes on the
rim from own recordings, the other drums as in the kit "Taiko". `src`: a zip file that is already there.
"""
function build_taiko2(; src = nothing, dest = joinpath(user_kit_dir(), "Taiko2"), log = println, progress = no_progress)
    zip = something(src, joinpath(cache_dir(), "Taiko2.zip"))
    src === nothing && fetch_file(TAIKO2_URL, zip, "Taiko 2"; log, progress)
    log(L("{1} wird entpackt …", "Taiko 2"))
    progress(:extract, 0.0)
    tmp = build_tmp(dest)
    try
        extract(zip, tmp)
        isfile(joinpath(tmp, "kit.toml")) || error(L("Dateien fehlen in {1}", zip) * ": kit.toml")
    catch
        rm(tmp; recursive = true, force = true)
        rethrow()
    end
    return finish_build(tmp, dest, "Taiko 2"; log)
end

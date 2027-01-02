# Audio engine: sample-accurate sequencer + voice mixer. The same `render!` function is
# used for live playback (PortAudio) and WAV export.

import PortAudio
using Random: MersenneTwister, AbstractRNG

const BLOCK = 512
const NVOICES = 64
const FADE_SAMPLES = round(Int, 0.008 * SR)     # fade time when choking (hi-hat choke)

# Velocity level (ghost note, normal, accent) -> share of kit layers (soft → loud)
const LEVEL_RANGE = ((0.0, 0.4), (0.4, 0.8), (0.8, 1.0))

"Layer indices (1…nl) for velocity level `level`; with 5 layers: 1–2, 3–4, 5."
function level_layers(level::Int, nl::Int)
    f0, f1 = LEVEL_RANGE[level]
    lo = min(nl, floor(Int, f0 * nl) + 1)
    hi = clamp(round(Int, f1 * nl), lo, nl)
    return lo:hi
end

mutable struct Voice
    buf::Vector{Float32}
    bufr::Vector{Float32}  # right channel (=== buf for mono samples)
    pos::Float64
    rate::Float64
    gl::Float32
    gr::Float32
    track::Int
    choke::Int
    fade::Int            # > 0: fading out (remaining samples)
    active::Bool
end
Voice() = (b = Float32[]; Voice(b, b, 0.0, 1.0, 0f0, 0f0, 0, 0, 0, false))

"""
Playback of a WAV from the editor. Mixed in after master effect and limiter, so the file is heard
unchanged. `pos` is a fractional frame position in the source (its own sample rate).
"""
mutable struct Preview
    data::Matrix{Float32}
    fs::Int
    pos::Float64
    stop::Int                        # last frame to play
    loop_from::Int                   # loop start frame
    loop::Bool
    on::Bool
    shown::Threads.Atomic{Int}       # current frame for the GUI (0 = not playing)
end
Preview() = Preview(zeros(Float32, 0, 1), SR, 1.0, 0, 1, false, false, Threads.Atomic{Int}(0))

"Slowly wandering part of *Human*: common timing `c`, timing per track `tr`, level `d` (each σ = 1)."
mutable struct HumanState
    c::Float64
    d::Float64
    tr::Vector{Float64}
    t0::Float64                          # engine sample of the last update, < 0 = none yet
end
HumanState() = HumanState(0.0, 0.0, zeros(NTRACKS), -1.0)
reset_human!(h::HumanState) = (h.c = 0.0; h.d = 0.0; fill!(h.tr, 0.0); h.t0 = -1.0; h)

"""
    Engine(song, kit)

Playback state of the GUI: the current [`Song`](@ref) and [`Kit`](@ref), the voices, effects and
transport. The audio callback calls it block by block; offline rendering ([`render_song`](@ref),
[`export_wav`](@ref)) uses its own engine, so scripts normally don't need to create one.
"""
mutable struct Engine
    song::Song
    kit::Kit
    kitgain::Float32                 # gain of the current kit (settings, see `kit_gain`)
    voices::Vector{Voice}
    last::Vector{Sample}             # last sample played per track (no immediate repeat)
    rng::MersenneTwister             # seeded → exports are reproducible
    fx::FXState
    trackfx::Vector{TrackFX}         # EQ/chorus/flanger per track
    bus::Vector{Matrix{Float32}}     # track buses (only used for tracks with effects)
    fxon::Vector{Bool}               # track runs through its bus in the current block
    click_hi::Sample
    click_lo::Sample
    # Transport
    playing::Bool
    samplepos::Int
    next_step_at::Float64
    step::Int                        # next step (0-based)
    seq::Vector{Int}                 # bars: 0 = count-in, -1 = current edit pattern, else pattern index
    seqpos::Int
    loop_from::Int                   # 0 = stop at the end
    pat::Int                         # playing pattern (0 = count-in)
    edit_pat::Int
    songmode::Bool
    live_countin::Bool
    finished::Bool
    # Display (read by the GUI)
    shown_step::Threads.Atomic{Int}
    shown_pat::Threads.Atomic{Int}
    shown_seqpos::Threads.Atomic{Int}
    # Track preview (filled by the GUI)
    pads::Channel{Tuple{Int,Int}}
    lock::ReentrantLock
    running::Bool
    task::Union{Task,Nothing}
    preview::Preview
    metro::Metronome
    pending::Vector{Tuple{Float64,Int,Int,Float32}}   # ornament strokes: (sample time, track, level, gain)
    humsched::Bool                   # hits of the next step are already in `humpend` (human timing)
    humpend::Vector{Tuple{Float64,Int,Int,Float32,UInt8}}   # hits shifted by `song.human`, like `pending`; last: left hand
    hum::HumanState                  # slowly wandering part of the human timing and level
    player::Player                   # setup player (prepared songs), mixed in last
    seqout::SeqOut                   # MIDI output of the main window: hits go to a drum module
    clock::HitClock                  # timing log for MIDI recording (see src/midi.jl)
    hits::Union{Nothing,Vector{Tuple{Int,Int,Int,Float32}}}   # dry run: (sample, track, level, gain), no audio
    rt::Threads.Atomic{Int}          # realtime priority the audio thread runs with, 0 = normal
    passes::Vector{Int}              # how often each pattern has started since `start_seq!`
    pass::Int                        # pass of the playing pattern (for conditions `n:m`)
    condseed::UInt                   # seed of the probability conditions, new at each start
    speed::Float64                   # live tempo factor for practising (1 = as written); exports use new engines
    calls::Dict{String,Sample}       # sounds of the words called out in the song (see `call_samples`)
    kon::Bool                        # taiko: the left hand sounds a little different (setting `taiko_kon`)
    left::Matrix{UInt8}              # taiko: strokes of the playing bar with the left hand (track × step, see `left_hands!`)
end

function Engine(song::Song, kit::Kit)
    fx = FXState()
    nos = Sample(Float32[])
    eng = Engine(song, kit, kit_gain(kit.name), [Voice() for _ in 1:NVOICES], fill(nos, NTRACKS), MersenneTwister(4711), fx,
                 [TrackFX() for _ in 1:NTRACKS], [zeros(Float32, BLOCK, 2) for _ in 1:NTRACKS], fill(false, NTRACKS),
                 click_sound(true), click_sound(false),
                 false, 0, 0.0, 0, Int[], 1, 0, 1, 1, false, false, false,
                 Threads.Atomic{Int}(-1), Threads.Atomic{Int}(1), Threads.Atomic{Int}(0),
                 Channel{Tuple{Int,Int}}(64), ReentrantLock(), false, nothing, Preview(), Metronome(),
                 sizehint!(Tuple{Float64,Int,Int,Float32}[], 64), false,
                 sizehint!(Tuple{Float64,Int,Int,Float32,UInt8}[], NTRACKS), HumanState(), Player(), SeqOut(), HitClock(), nothing,
                 Threads.Atomic{Int}(0), zeros(Int, 32), 0, UInt(0), 1.0, call_samples(song),
                 kon_setting(), zeros(UInt8, NTRACKS, MAXSTEPS))
    apply_fx!(eng)
    return eng
end

"Applies the FX choice and mix from the song to the effect state (`render!` sets the echo delay from the tempo)."
function apply_fx!(eng::Engine)
    k = findfirst(==(eng.song.fx), FX_NAMES)
    eng.fx.kind = something(k, 1)
    eng.fx.mix = Float32(eng.song.fxmix)
    return eng
end

# ---------------------------------------------------------------------------
# Voices
# ---------------------------------------------------------------------------

# Closed hi-hat and pedal on the same step (up to 20 ms apart, *Human*) are one movement: both ring
const HH_TOGETHER = 0.02 * SR
const HH_STICK = track_index("HiHat"); const HH_FOOT = track_index("HHPedal")
hihat_together(v, track::Int) = minmax(v.track, track) == minmax(HH_STICK, HH_FOOT) && v.pos < HH_TOGETHER * v.rate

function start_voice!(eng::Engine, smp::Sample, gain::Float32, pan::Float32, rate::Float64,
                      track::Int, choke::Int; swap::Bool = false)
    if choke > 0                      # fade out the same choke group
        for v in eng.voices
            if v.active && v.choke == choke && v.fade == 0 && !hihat_together(v, track)
                v.fade = FADE_SAMPLES
            end
        end
    end
    v = nothing
    for w in eng.voices
        if !w.active
            v = w; break
        end
    end
    if v === nothing                  # steal the oldest voice
        v = eng.voices[argmax(w.pos for w in eng.voices)]
    end
    p = clamp(swap ? -pan : pan, -1f0, 1f0)
    v.buf = swap ? smp.r : smp.l; v.bufr = swap ? smp.l : smp.r; v.pos = 0.0; v.rate = rate
    if isstereo(smp)          # stereo sample: balance, center = unchanged
        v.gl = gain * min(1f0, 1f0 - p)
        v.gr = gain * min(1f0, 1f0 + p)
    else                      # mono sample: equal-power panning
        θ = (p + 1f0) * Float32(π) / 4
        v.gl = gain * cos(θ)
        v.gr = gain * sin(θ)
    end
    v.track = track; v.choke = choke; v.fade = 0; v.active = true
    return v
end

"Gain of kit `name`: factor 0–2 from the settings table `kit_gain`, 1 if unset."
function kit_gain(name::AbstractString)
    v = get(get(load_settings(), "kit_gain", Dict{String,Any}()), name, 1.0)
    return v isa Real ? clamp(Float32(v), 0f0, 2f0) : 1f0
end

"Stores the gain of kit `name` in the settings file (applies to playback and export)."
function set_kit_gain!(name::AbstractString, g::Real)
    d = get(load_settings(), "kit_gain", Dict{String,Any}())
    d[String(name)] = round(Float64(g), digits = 2)
    save_setting!("kit_gain", d)
end

"""
Plays track `t` at velocity level `level` (1–3), scaled by `gain`. `seq=true` honors mute/solo.
`left`: taiko stroke with the left hand, a little softer and lower (0 = right hand, see `kon_sound`); only the
sound of the kit, not the notes of the MIDI file or output.
"""
function trigger!(eng::Engine, t::Int, level::Int; seq::Bool = true, gain::Float32 = 1f0, left::UInt8 = 0x00)
    tp = eng.song.tracks[t]
    if seq
        tp.mute && return
        anysolo = any(x -> x.solo, eng.song.tracks)
        anysolo && !tp.solo && return
    end
    eng.hits === nothing || (push!(eng.hits, (eng.samplepos, t, level, gain)); return)
    if seq && seq_notes(eng.seqout)           # MIDI output: the drum module plays it, not the kit
        seq_note!(eng.seqout, eng.samplepos, t, round(Int, MIDI_OUT_VEL[level] * gain * tp.vol * eng.seqout.gain))
        return
    end
    kit = eng.kit
    smp, g = pick_sample(eng.rng, kit.pools[t][level], eng.last[t], gain == 1f0 ? 0f0 : 20log10(max(gain, 1f-3)))
    eng.last[t] = smp
    gain *= g * kit.gain[t] * tp.vol * eng.kitgain
    db, pitch = left > 0 ? kon_sound(t, left) : (0.0, 0.0)
    left > 0 && (gain *= Float32(10^(db / 20)))
    rate = 2.0^((tp.pitch + pitch) / 12)
    start_voice!(eng, smp, gain, kit.pan[t] + tp.pan, rate, t, kit.choke[t]; swap = tp.swap)
    return
end

"""
    pick_sample(rng, pool, prev, db = 0) -> (recording, gain, rel)

Randomly picks a recording from the pool of a velocity level (see `level_pools`), but not the
same recording as last time, so fast repeats sound natural. `db` is how much louder (or softer)
than the level the hit is played (*Human*, ornament strokes): recordings that were played about
that much louder or softer are preferred (Gaussian weight, `PICK_DB`), so the sound changes with
the loudness like a real head. With `db = 0` all recordings are equally likely. No allocation.
"""
function pick_sample(rng::AbstractRNG, pool::AbstractVector{<:Tuple}, prev::Sample, db::Real = 0)
    n = length(pool)
    if db == 0 || n == 1 || length(pool[1]) < 3
        k = rand(rng, 1:n)
        pool[k][1] === prev && n > 1 && (k = mod1(k + 1, n))   # no immediate repeat: next recording
        return pool[k]
    end
    best = Inf                                     # weights relative to the closest recording
    for e in pool
        (e[1] === prev) || (best = min(best, abs(e[3] - db)))
    end
    tot = 0.0
    for e in pool
        e[1] === prev && continue
        tot += exp(-((e[3] - db)^2 - best^2) / PICK_DB^2)
    end
    x = rand(rng) * tot
    for e in pool
        e[1] === prev && continue
        x -= exp(-((e[3] - db)^2 - best^2) / PICK_DB^2)
        x <= 0 && return e
    end
    for k in n:-1:1                                # rounding: the last allowed one
        pool[k][1] === prev || return pool[k]
    end
    return pool[n]
end
const PICK_DB = 1.5                    # dB: width of the preference for recordings near the hit's loudness

function click!(eng::Engine, accent::Bool)
    eng.hits === nothing || (push!(eng.hits, (eng.samplepos, 0, accent ? 3 : 2, 1f0)); return)
    start_voice!(eng, accent ? eng.click_hi : eng.click_lo, accent ? 0.7f0 : 0.5f0, 0f0, 1.0, 0, 0)
end

"""
A word called out by the players. No stroke, so it is not in the MIDI file and not sent to a drum
module. With the track of a drum it comes from where the drum stands and is silent with it (mute,
solo). `n` players who call the same at the same time are louder than one, but not `n` times.
"""
function call!(eng::Engine, word::String, track::Int = 0, n::Int = 1)
    eng.hits === nothing || return
    smp = get(eng.calls, word, nothing)
    smp === nothing && return
    pan = 0f0
    if track > 0
        tp = eng.song.tracks[track]
        (tp.mute || !tp.solo && any(x -> x.solo, eng.song.tracks)) && return
        pan = Float32(eng.kit.pan[track] + tp.pan)
    end
    start_voice!(eng, smp, CALL_GAIN / sqrt(Float32(n)), pan, 1.0, 0, 0)
    return
end

@inline function mix_voices!(eng::Engine, main::Matrix{Float32}, i0::Int, n::Int)
    @inbounds for v in eng.voices
        v.active || continue
        out = 1 <= v.track <= NTRACKS && eng.fxon[v.track] ? eng.bus[v.track] : main
        buf = v.buf; bufr = v.bufr; L = length(buf)
        pos = v.pos; rate = v.rate; gl = v.gl; gr = v.gr; fade = v.fade
        for i in i0:i0+n-1
            ip = unsafe_trunc(Int, pos)
            if ip + 2 > L
                v.active = false; break
            end
            fr = Float32(pos - ip)
            sl = buf[ip+1] * (1f0 - fr) + buf[ip+2] * fr
            sr = bufr[ip+1] * (1f0 - fr) + bufr[ip+2] * fr
            if fade > 0
                f = fade / Float32(FADE_SAMPLES)
                sl *= f; sr *= f
                fade -= 1
                if fade == 0
                    v.active = false; break
                end
            end
            out[i, 1] += sl * gl
            out[i, 2] += sr * gr
            pos += rate
        end
        v.pos = pos; v.fade = fade
    end
end

# ---------------------------------------------------------------------------
# Sequencer
# ---------------------------------------------------------------------------

current_pattern(eng::Engine) = eng.pat == 0 ? countin_pattern(eng) : eng.song.patterns[eng.pat]

"First real pattern of the sequence; determines the length of the count-in."
function countin_pattern(eng::Engine)
    for p in eng.seq
        p > 0 && return eng.song.patterns[p]
        p == -1 && return eng.song.patterns[eng.edit_pat]
    end
    return eng.song.patterns[1]
end

"""
Swing basis for pattern `p`: 8 or 16. With auto (0) it swings on 16ths as soon as the
pattern has hits on 'e' or 'a', otherwise on 8ths.
"""
function swing_unit(song::Song, p::Union{Pattern,Nothing})
    song.swing_on != 0 && return song.swing_on
    p === nothing && return 16
    k = max(1, song.steps_per_beat ÷ 4)                    # steps per 16th
    return any(!iszero, @view p.grid[:, k+1:2k:p.steps]) ? 16 : 8
end

"""
Duration of step `s` (0-based) in samples, incl. swing. The bar length always stays the same:
with pattern `p`, an incomplete pair or group of three at the end of the bar is played straight.

Uniform meaning of the swing (the pattern's own or `song.swing`): position of the off-beat note within its group
(50 % = middle/straight, 67 % = triplet, 75 % = dotted).

- 8th/16th/32nd grid: pairs (8th or 16th pair); the first half is stretched by `swing`.
- Triplet grid (3 or 6 per beat): groups of three; the third triplet sits at `swing`
  of the group, the middle one exactly in between. At 2/3 this gives exact triplets.
"""
function step_samples(song::Song, s::Int, p::Union{Pattern,Nothing} = nothing)
    spb = song.steps_per_beat
    base = 60.0 / pattern_bpm(song, p) / spb * SR             # own tempo of the pattern, else the song's
    sw = clamp(pattern_swing(song, p), 0.5, 0.8)              # own swing of the pattern, else the song's
    if spb in (3, 6)
        p !== nothing && s >= p.steps - p.steps % 3 && return base   # incomplete last group
        g = 3base                                          # duration of a group of three
        return s % 3 == 2 ? (1 - sw) * g : sw * g / 2
    end
    (sw == 0.5 || !(spb in (2, 4, 8))) && return base
    # steps per swung note: an 8th is spb/2 steps, a 16th spb/4 (at least one step)
    n = max(1, swing_unit(song, p) == 16 ? spb ÷ 4 : spb ÷ 2)
    p !== nothing && s >= p.steps - p.steps % 2n && return base     # incomplete last pair
    return 2base * (s % 2n < n ? sw : 1 - sw)              # first note of the pair longer
end

resolve_pat(eng::Engine, p::Int) = seq_pattern(p, eng.edit_pat, length(eng.song.patterns))

"Bar of pattern `eng.pat` begins: counts its pass (the count-in does not count)."
function begin_bar!(eng::Engine)
    k = eng.pat
    k > 0 || return
    length(eng.passes) < k && append!(eng.passes, zeros(Int, k - length(eng.passes)))
    eng.pass = (eng.passes[k] += 1)
    is_taiko(eng.song) && left_hands!(eng.left, eng.song.patterns[k], eng.song.steps_per_beat)
    return
end

"Left hand (see `left_hands!`) of the hit on track `t`, step `s` (1-based) of the playing bar, 0 = sounds as usual."
left_stroke(eng::Engine, t::Int, s::Int) = eng.kon && is_taiko(eng.song) ? eng.left[t, s] : 0x00

"""
Whether the hit on track `t`, step `s` (1-based) of the playing pattern `p` plays in this pass:
its condition (see [`cond_plays`](@ref)). The random number of a probability depends only on
pattern, pass, track and step, so step, grace notes and *Human* agree on it; a new seed at each
start gives new choices live, a new engine (export) always the same.
"""
@inline function hit_plays(eng::Engine, p::Pattern, t::Int, s::Int)
    c = p.cond[t, s]
    c == 0 && return true
    u = (hash((eng.pat, eng.pass, t, s), eng.condseed) >>> 11) * 2.0^-53
    return cond_plays(c, eng.pass, u)
end

function do_step!(eng::Engine)
    song = eng.song
    s = eng.step
    s == 0 && log_bar!(eng.clock, eng.next_step_at, eng.seqpos, eng.pat)
    log_step!(eng.clock, eng.next_step_at, s)
    if eng.pat == 0
        if s % song.steps_per_beat == 0
            click!(eng, s == 0)
        end
        p = countin_pattern(eng)
        steps = p.steps
    else
        p = song.patterns[eng.pat]
        steps = p.steps
    end
    if seq_on(eng.seqout) && s % song.steps_per_beat == 0 && s < steps   # MIDI clock of this beat
        e = min(s + song.steps_per_beat, steps)
        d = 0.0
        for j in s:e-1
            d += step_samples(song, j, p) / eng.speed
        end
        seq_beat!(eng.seqout, eng.next_step_at, d, 24 * (e - s) ÷ song.steps_per_beat)
    end
    if eng.pat != 0
        if s < steps
            for t in 1:NTRACKS
                lv = p.grid[t, s+1]
                lv > 0 && hit_plays(eng, p, t, s + 1) || continue
                eng.humsched || trigger!(eng, t, Int(lv); left = left_stroke(eng, t, s + 1))     # else scheduled by `schedule_human!`
                o = p.orn[t, s+1]
                o in (ORN_DOUBLE, ORN_BUZZ) && add_roll!(eng, t, Int(lv), o, step_samples(song, s, p) / eng.speed)
            end
            if !isempty(p.calls) && is_taiko(song)
                for (at, t, w) in p.calls
                    at == s + 1 && call!(eng, w, t, count(c -> c[1] == at && c[3] == w, p.calls))
                end
            end
        end
        if song.click && s % song.steps_per_beat == 0
            click!(eng, s == 0)
        end
    end
    eng.shown_step[] = s
    eng.shown_pat[] = eng.pat
    eng.shown_seqpos[] = eng.seqpos
    eng.next_step_at += step_samples(song, s, p) / eng.speed
    eng.step += 1
    if eng.step >= steps
        eng.step = 0
        eng.seqpos += 1
        if eng.seqpos > length(eng.seq)
            if eng.loop_from == 0
                eng.playing = false
                eng.finished = true
                eng.shown_step[] = -1
                return
            end
            eng.seqpos = eng.loop_from
        end
        eng.pat = resolve_pat(eng, eng.seq[eng.seqpos])
        begin_bar!(eng)
    end
    schedule_graces!(eng)
    schedule_human!(eng)
    return
end

# Ornaments: timing of the extra strokes
# (distances and grace-note volume: `song.orn`, see OrnTuning)
const FLAM_GAIN = 0.9f0                # grace notes relative to `song.orn.grace`
const DRAG_GAIN = 1f0
const BUZZ_COUNT = 4:16                # strokes per step incl. the main stroke
const BUZZ_DECAY = 0.93                # gain factor from bounce to bounce

"Seconds before the main stroke at which the grace notes of a flam or drag come (earliest first)."
grace_gaps(o::OrnTuning, orn::UInt8) = orn == ORN_FLAM ? (o.flam_ms / 1000,) : (o.drag_ms / 500, o.drag_ms / 1000)

"Extra strokes of a double stroke or buzz roll within the current step (duration `d` samples)."
function add_roll!(eng::Engine, t::Int, lv::Int, o::UInt8, d::Float64)
    t0 = eng.next_step_at + feel_samples(eng, t)     # start of the step that is being played, with feel
    if o == ORN_DOUBLE                 # second stroke of the double on the half step
        push!(eng.pending, (t0 + d / 2, t, lv, 0.92f0))
    else                               # buzz: bounces getting softer
        n = clamp(round(Int, d / (eng.song.orn.buzz_ms / 1000 * SR)), first(BUZZ_COUNT), last(BUZZ_COUNT))
        for k in 1:n-1
            push!(eng.pending, (t0 + k * d / n, t, max(1, lv - 1), Float32(BUZZ_DECAY^k)))
        end
    end
end

"""
Grace notes (flam, drag) of the next step, placed just before it. They have to fit into the
time until that step: in fast grids the gaps shrink evenly (as when played fast).
"""
function schedule_graces!(eng::Engine)
    eng.pat > 0 || return              # count-in
    p = eng.song.patterns[eng.pat]
    s = eng.step + 1
    s <= p.steps || return
    for t in 1:NTRACKS
        o = ornament(p, t, s)
        o in (ORN_FLAM, ORN_DRAG) && hit_plays(eng, p, t, s) || continue
        T = eng.next_step_at + feel_samples(eng, t)     # the main stroke, moved by the track's feel
        room = max(T - eng.samplepos, 0.0)              # samples until it
        gaps = grace_gaps(eng.song.orn, o)
        f = min(1.0, 0.95room / (first(gaps) * SR))     # squeeze so that all grace notes fit
        g0 = Float32(eng.song.orn.grace) * (o == ORN_FLAM ? FLAM_GAIN : DRAG_GAIN)
        for g in gaps
            push!(eng.pending, (T - f * g * SR, t, 1, g0))
        end
    end
end

# Human (`song.human` 0…2). At 1 each hit varies by a standard deviation of HUMAN_MS and HUMAN_DB,
# at most HUMAN_CUT of them (±10 ms, ±3 dB), at 2 twice that. The timing is not new noise for every hit: most of
# it wanders slowly (a common part for the whole kit and a faster part per track, both AR(1)
# processes in real time), like a drummer who is a little ahead for a few beats, then a little
# behind. Hits on the same step keep together, since they share the common part.
const HUMAN_DB = 1.5                    # dB
const HUMAN_MS = 5.0                    # ms
const HUMAN_CUT = 2.0                   # at most this many standard deviations (±3 dB, ±10 ms)
const HUMAN_TAU_KIT = 2.0               # s: the whole kit drifts ahead or behind (common timing)
const HUMAN_TAU_TRACK = 0.6             # s: each limb on its own, faster
const HUMAN_TAU_LEVEL = 3.0             # s: playing a little louder or softer for a while
# shares of the timing variance: common drift, track drift, new for every hit (sum 1)
const HUMAN_W = (sqrt(0.55), sqrt(0.2), sqrt(0.25))
# spread of the level per velocity level: ghost notes vary more, accents less
const HUMAN_LEVEL_SPREAD = (1.3, 1.0, 0.6)
# beat accents of hi-hat and ride (normal hits): dB at full Human per position in the beat,
# by steps per beat (8ths, triplets, 16ths, 16th triplets, 32nds); the beat is the loudest
const HUMAN_METRIC_2 = (0.0, -1.5)
const HUMAN_METRIC_3 = (0.0, -2.0, -1.5)
const HUMAN_METRIC_4 = (0.0, -2.5, -1.2, -2.5)
const HUMAN_METRIC_6 = (0.0, -2.5, -1.5, -2.5, -1.8, -2.5)
const HUMAN_METRIC_8 = (0.0, -3.0, -2.2, -3.0, -1.2, -3.0, -2.2, -3.0)
const HUMAN_METRIC_TRACK = Tuple(id in ("HiHat", "HHOpen", "Ride", "RideBell") for id in TRACK_IDS)

"One AR(1) step over `dt` seconds with time constant `tau`, standard deviation 1."
@inline function ar1(rng::AbstractRNG, x::Float64, dt::Float64, tau::Float64)
    a = exp(-dt / tau)
    return a * x + sqrt(1 - a^2) * randn(rng)
end

"Beat accent in dB (at full Human) of position `s` (1-based step) with `spb` steps per beat."
function metric_db(s::Int, spb::Int)
    i = mod(s - 1, spb) + 1
    spb == 4 && return HUMAN_METRIC_4[i]
    spb == 2 && return HUMAN_METRIC_2[i]
    spb == 3 && return HUMAN_METRIC_3[i]
    spb == 6 && return HUMAN_METRIC_6[i]
    spb == 8 && return HUMAN_METRIC_8[i]
    return 0.0
end

"Timing offset `feel` of track `t` in samples."
feel_samples(eng::Engine, t::Int) = Float64(eng.song.tracks[t].feel) / 1000 * SR

"""
With *Human* (`song.human > 0`) or a track with *Feel*: the hits of the next step go into
`eng.humpend`, each with its own time and gain, so they can also come a little early
(`early = false`: only late, for the first step after the start, which an export would cut).
`do_step!` then leaves them out. Time: `feel` of the track plus the human offset (common and
track drift, see `HumanState`, plus a little new noise). Gain: slowly wandering level plus new
noise (more for ghost notes, less for accents), and on hi-hat and ride the beat accents
(`HUMAN_METRIC_4` etc.). `trigger!` also picks the recording by that gain (see [`pick_sample`](@ref)).
"""
function schedule_human!(eng::Engine; early::Bool = true)
    eng.humsched = false
    eng.pat > 0 || return
    h = eng.song.human
    tracks = eng.song.tracks
    (h > 0 || any(tp -> tp.feel != 0, tracks)) || return
    p = eng.song.patterns[eng.pat]
    s = eng.step + 1
    s <= p.steps || return
    T = eng.next_step_at
    st = eng.hum; rng = eng.rng
    if h > 0                                         # drift up to this step
        dt = st.t0 < 0 ? 10.0 : max(T - st.t0, 0.0) / SR
        st.t0 = T
        st.c = ar1(rng, st.c, dt, HUMAN_TAU_KIT)
        st.d = ar1(rng, st.d, dt, HUMAN_TAU_LEVEL)
        for t in 1:NTRACKS
            st.tr[t] = ar1(rng, st.tr[t], dt, HUMAN_TAU_TRACK)
        end
    end
    spb = eng.song.steps_per_beat
    for t in 1:NTRACKS
        lv = p.grid[t, s]
        lv > 0 && hit_plays(eng, p, t, s) || continue
        dt = 0.0; db = 0.0
        if h > 0
            x = HUMAN_W[1] * st.c + HUMAN_W[2] * st.tr[t] + HUMAN_W[3] * randn(rng)
            dt = clamp(x, -HUMAN_CUT, HUMAN_CUT) * h * HUMAN_MS / 1000 * SR
            y = 0.5 * st.d + sqrt(0.75) * randn(rng)
            db = clamp(y, -HUMAN_CUT, HUMAN_CUT) * h * HUMAN_DB * HUMAN_LEVEL_SPREAD[lv]
            HUMAN_METRIC_TRACK[t] && lv == 2 && (db += min(h, 1.0) * metric_db(s, spb))   # accents: full at 100 %
            early || (dt = abs(dt))
        end
        at = T + dt + feel_samples(eng, t)
        early || (at = max(at, T))
        push!(eng.humpend, (max(at, Float64(eng.samplepos)), t, Int(lv), Float32(10^(db / 20)), left_stroke(eng, t, s)))
    end
    eng.humsched = true
    return
end

const LEAD_IN = 0.1 * SR                # samples before step 1: room for its grace notes

"Starts playback of sequence `seq` (see field docs) right away."
function start_seq!(eng::Engine, seq::Vector{Int}, loop_from::Int)
    o = eng.seqout
    if o.started                                     # restart: the module's click starts again too
        seq_write!(o, Int32(0xfc), o.t0 + (eng.samplepos - o.pos0) * (1000 / SR))
        o.started = false; o.clk_left = 0
    end
    call_samples(eng.song, eng.calls)                # only what is new since the song was loaded
    eng.seq = seq
    eng.loop_from = loop_from
    eng.seqpos = 1
    eng.pat = resolve_pat(eng, seq[1])
    fill!(eng.passes, 0)
    eng.condseed = hash(eng.samplepos, eng.condseed)   # live: new each start; export (new engine): fixed
    begin_bar!(eng)
    eng.step = 0
    eng.next_step_at = eng.samplepos + LEAD_IN       # lead-in: room for grace notes of the first step
    eng.finished = false
    eng.playing = true
    eng.clock.nb = 0
    eng.clock.ns = 0
    empty!(eng.pending); empty!(eng.humpend)
    reset_human!(eng.hum)
    schedule_graces!(eng)
    schedule_human!(eng; early = false)
    return eng
end

"""
    play!(eng; from = 1)

Live: pattern mode (current edit pattern looped) or song mode (chain looped). In song mode `from`
is the chain position to start at; the repeats start at the beginning of the chain.
"""
function play!(eng::Engine; from::Int = 1)
    lock(eng.lock) do
        ci = eng.live_countin ? eng.song.countin : 0
        seq, loop_from = eng.songmode ? song_seq(copy(eng.song.chain), ci, from) : (vcat(fill(0, ci), -1), ci + 1)
        start_seq!(eng, seq, loop_from)
    end
end

function stop!(eng::Engine)
    lock(eng.lock) do
        eng.playing = false
        eng.shown_step[] = -1
        empty!(eng.pending); empty!(eng.humpend)   # no leftover strokes after a stop
        for v in eng.voices
            v.active && v.fade == 0 && (v.fade = FADE_SAMPLES)
        end
    end
end

"""
Next sequencer event as `(time, k)`: `k > 0` is the ornament stroke `eng.pending[k]`, `k < 0`
the human-shifted hit `eng.humpend[-k]`, `k = 0` the next step. After the end of a sequence only
the remaining strokes count (time `Inf` once none are left), so the second stroke of a double or
a buzz roll on the last step still plays.
"""
function next_event(eng::Engine)
    tnext = eng.playing ? eng.next_step_at : Inf; k = 0
    for (j, ev) in enumerate(eng.pending)
        ev[1] < tnext && (tnext = ev[1]; k = j)
    end
    for (j, ev) in enumerate(eng.humpend)
        ev[1] < tnext && (tnext = ev[1]; k = -j)
    end
    return tnext, k
end

"Plays event `k` from [`next_event`](@ref): an ornament stroke, a human-shifted hit or the next step."
function fire_event!(eng::Engine, k::Int)
    if k > 0
        ev = popat!(eng.pending, k)
        trigger!(eng, ev[2], ev[3]; gain = ev[4])
    elseif k < 0
        hit = popat!(eng.humpend, -k)
        trigger!(eng, hit[2], hit[3]; gain = hit[4], left = hit[5])
    else
        do_step!(eng)
    end
    return
end

"Renders one block (frames × 2) – sample-accurate, steps may fall mid-block."
function render!(eng::Engine, out::Matrix{Float32})
    fill!(out, 0f0)
    N = size(out, 1)
    seq_block!(eng.seqout, eng.samplepos, N, eng.playing)
    while isready(eng.pads)
        t, lv = take!(eng.pads)
        t == 0 ? click!(eng, true) : trigger!(eng, t, lv; seq = false)
    end
    for t in 1:NTRACKS                       # track effects: prepare buses
        tp = eng.song.tracks[t]
        eng.fxon[t] = has_trackfx(tp)
        eng.fxon[t] || continue
        size(eng.bus[t], 1) == N || (eng.bus[t] = zeros(Float32, N, 2))
        fill!(eng.bus[t], 0f0)
        update_eq!(eng.trackfx[t], tp.eq_low, tp.eq_mid, tp.eq_midf, tp.eq_high)
    end
    i = 1
    o = eng.seqout
    while i <= N
        tnext, k = next_event(eng)                   # next step or ornament stroke
        o.clk_left > 0 && o.clk_next < tnext && (tnext = o.clk_next; k = typemin(Int))   # MIDI clock tick
        due = tnext - eng.samplepos
        if due <= 0
            k == typemin(Int) ? seq_tick!(o, eng.samplepos) : fire_event!(eng, k)
            continue
        end
        n = isfinite(due) ? min(N - i + 1, ceil(Int, due)) : N - i + 1
        mix_voices!(eng, out, i, n)
        eng.samplepos += n
        i += n
    end
    for t in 1:NTRACKS
        eng.fxon[t] && process_track!(eng.trackfx[t], eng.song.tracks[t], eng.bus[t], out, N)
    end
    m = Float32(eng.song.master)
    fx = eng.fx
    fx.echo.delay = echo_delay(eng.song.bpm, SR)     # echo on 8ths of the song tempo
    @inbounds for k in 1:N
        l, r = process(fx, out[k, 1], out[k, 2])
        if eng.song.mono                    # sum L+R on both channels (level ~ like stereo center)
            l = r = (l + r) * 0.7071f0
        elseif eng.song.swap_lr             # swap channels (e.g. drummer's instead of audience perspective)
            l, r = r, l
        end
        out[k, 1] = tanh(l * m)
        out[k, 2] = tanh(r * m)
    end
    eng.preview.on && mix_preview!(eng.preview, out)
    metro_active(eng.metro) && mix_metro!(eng.metro, out)
    if player_active(eng.player)
        mix_player!(eng.player, out)
    elseif eng.player.mout[] != 0           # MIDI clock keeps running: a manual start is timed at once
        midi_clock!(eng.player, size(out, 1))
    end
    return out
end

"Adds the editor playback to `out` (linear interpolation, own sample rate, optional loop)."
function mix_preview!(p::Preview, out::Matrix{Float32})
    d = p.data; n = size(d, 1); st = p.fs / SR; c2 = size(d, 2) > 1 ? 2 : 1
    n == 0 && (p.on = false; p.shown[] = 0; return out)
    @inbounds for k in 1:size(out, 1)
        if p.pos >= p.stop + 1
            if p.loop && p.stop >= p.loop_from
                # wrap into the loop, however far the step went past the end (short loops, other fs)
                len = p.stop - p.loop_from + 1
                p.pos = p.loop_from + mod(p.pos - p.loop_from, len)
            else
                p.on = false; p.shown[] = 0
                return out
            end
        end
        i = clamp(unsafe_trunc(Int, p.pos), 1, n); f = Float32(p.pos - i); j = min(i + 1, n)
        out[k, 1] += d[i, 1] * (1f0 - f) + d[j, 1] * f
        out[k, 2] += d[i, c2] * (1f0 - f) + d[j, c2] * f
        p.pos += st
    end
    p.shown[] = unsafe_trunc(Int, p.pos)
    return out
end

"""
    preview_play!(eng, data, fs; from = 1, to = size(data, 1), loop = false)

Starts playing `data` (frames × channels) from frame `from` to `to`; with `loop`, the range
`from:to` repeats. Replaces any running preview.
"""
function preview_play!(eng::Engine, data::Matrix{Float32}, fs::Integer; from::Integer = 1,
                       to::Integer = size(data, 1), loop::Bool = false)
    n = size(data, 1)
    n == 0 && return eng
    a = clamp(from, 1, n); b = clamp(to, a, n)
    lock(eng.lock) do
        p = eng.preview
        p.data = data; p.fs = fs; p.pos = a; p.stop = b; p.loop_from = a; p.loop = loop
        p.on = true; p.shown[] = a
    end
    return eng
end

"Stops the editor playback."
function preview_stop!(eng::Engine)
    lock(eng.lock) do
        eng.preview.on = false; eng.preview.shown[] = 0
    end
    return eng
end

"Send the track bus through EQ and modulation and add it to the sum `out`."
function process_track!(fx::TrackFX, tp::TrackParams, bus::Matrix{Float32}, out::Matrix{Float32}, N::Int)
    eq = has_eq(tp)
    md = tp.mod
    chorus = md == 2
    mix = tp.mod_mix; rate = tp.mod_rate; depth = tp.mod_depth; fb = clamp(tp.mod_fb, 0f0, 0.9f0)
    @inbounds for k in 1:N
        l = bus[k, 1]; r = bus[k, 2]
        if eq
            l, r = process(fx.low, l, r)
            l, r = process(fx.mid, l, r)
            l, r = process(fx.high, l, r)
        end
        if md > 1
            l, r = process(fx.mod, chorus, l, r, mix, rate, depth, fb)
        end
        out[k, 1] += l
        out[k, 2] += r
    end
    return out
end

# ---------------------------------------------------------------------------
# Live audio
# ---------------------------------------------------------------------------

"Default audio buffer in seconds: larger on Windows, whose mixer and scheduler need more reserve."
const LATENCY_DEFAULT = Sys.iswindows() ? 0.15 : 0.08

"Audio buffer in seconds: `audio_latency` in the settings file (0.02–0.5, window \"Audio …\"), default `LATENCY_DEFAULT`."
function audio_latency()
    v = get(load_settings(), "audio_latency", LATENCY_DEFAULT)
    return v isa Real ? clamp(Float64(v), 0.02, 0.5) : LATENCY_DEFAULT
end

# Realtime priority for the audio thread (Linux): `start_drum.sh --prio` sets DRUMMACHINE_RT to
# the priority the user may use (RLIMIT_RTPRIO); the audio task then runs with SCHED_FIFO. Without
# the script, the setting `prio` (window "Audio …") asks for the same.
const SCHED_OTHER, SCHED_FIFO = Cint(0), Cint(1)

"""
Requested realtime priority of the audio thread, 0 = normal: the environment DRUMMACHINE_RT, else
with the setting `prio` what the user may use (`rt_allowed`). On Windows always "time critical":
it needs no rights there, and the thread that feeds the sound card must not wait behind the others.
"""
function rt_priority()
    p = tryparse(Int, get(ENV, "DRUMMACHINE_RT", ""))
    p === nothing || return clamp(p, 0, 99)
    return prio_setting() || Sys.iswindows() ? rt_allowed() : 0
end

"""
Scheduling of `thread` (see `current_thread`): `prio > 0` = SCHED_FIFO with that priority on Linux,
"time critical" on Windows; 0 = normal. `true` if it worked.
"""
function set_thread_sched!(thread::Culong, prio::Integer)
    @static if Sys.iswindows()                       # `thread` is a thread id; 15 = THREAD_PRIORITY_TIME_CRITICAL
        h = ccall((:OpenThread, "kernel32"), stdcall, Ptr{Cvoid}, (UInt32, Cint, UInt32), 0x00000020, 0, thread)
        h == C_NULL && return false
        ok = ccall((:SetThreadPriority, "kernel32"), stdcall, Cint, (Ptr{Cvoid}, Cint), h, prio > 0 ? 15 : 0) != 0
        ccall((:CloseHandle, "kernel32"), stdcall, Cint, (Ptr{Cvoid},), h)
        return ok
    end
    Sys.islinux() || return false
    param = Ref{Cint}(prio)                          # struct sched_param { int sched_priority; }
    return ccall(:pthread_setschedparam, Cint, (Culong, Cint, Ref{Cint}), thread,
                 prio > 0 ? SCHED_FIFO : SCHED_OTHER, param) == 0
end
"The running thread: POSIX thread, on Windows the thread id."
current_thread() = @static Sys.iswindows() ? ccall((:GetCurrentThreadId, "kernel32"), stdcall, UInt32, ()) % Culong :
                                             ccall(:pthread_self, Culong, ())

"""
Output buffer of `stream` for writing to the sound card directly from the audio task.
`write(stream, buf)` hands the block to a helper task of PortAudio.jl, which then calls the
blocking `Pa_WriteStream` on whatever thread it runs on; writing directly makes the audio thread
itself wait for the sound card, so its realtime priority applies where it matters.
`nothing` if this PortAudio.jl version is laid out differently (then `write` is used).
"""
function direct_sink(stream, frames::Int)
    try
        b = stream.sink_messenger.buffer
        return b.data isa Matrix{Float32} && size(b.data) == (2, frames) ? b : nothing
    catch
        return nothing
    end
end

"""
Writes `buf` (frames × 2) to the sound card: directly into `sink` if available, else via `write`.
`true` if the sound system reports that it had run out of audio before this block (an underflow).
"""
function write_block!(stream, sink, buf::Matrix{Float32})
    if sink === nothing
        write(stream, buf)
        return false
    end
    d = sink.data
    @inbounds for k in axes(buf, 1), c in 1:2
        d[c, k] = buf[k, c]
    end
    return Int(PortAudio.write_buffer(sink, size(buf, 1))) == Int(PortAudio.LibPortAudio.paOutputUnderflowed)
end

"""
Timing of the audio thread, to tell a dropout the program makes (a block comes later than the
buffer lasts, or computing takes longer than the block sounds) from one further down (driver, sound
system). Longest times in seconds; `busy` is the time spent waiting for the engine and computing.
"""
mutable struct AudioStats
    blocks::Int
    late::Int              # the buffer of the sound card ran empty (estimated, see `buffer_empty`)
    underflows::Int        # reported by the sound system
    gap::Float64           # between two blocks, outside the three below: the thread did not run
    lockwait::Float64      # waiting for the engine lock (held by the window)
    render::Float64        # computing the block
    write::Float64         # waiting for the sound card
    busy::Float64          # sum of lockwait and render
    peak::Float64          # highest sample value sent to the sound card (1 = full scale)
end
AudioStats() = AudioStats(0, 0, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
reset!(s::AudioStats) = (s.blocks = s.late = s.underflows = 0; s.gap = s.lockwait = s.render = s.write = s.busy = s.peak = 0.0; s)
Base.copy(s::AudioStats) = AudioStats(s.blocks, s.late, s.underflows, s.gap, s.lockwait, s.render, s.write, s.busy, s.peak)

"Since the last `audio_report!`; written by the audio thread while it holds the engine lock."
const AUDIO_STATS = AudioStats()
"Since something started to sound (see `audio_report!`)."
const AUDIO_TOTAL = AudioStats()

function note_block!(s::AudioStats, gap, lockwait, render, write, peak, late::Bool, underflow::Bool)
    s.blocks += 1
    s.peak = max(s.peak, peak)
    s.late += late
    s.underflows += underflow
    s.gap = max(s.gap, gap); s.lockwait = max(s.lockwait, lockwait)
    s.render = max(s.render, render); s.write = max(s.write, write)
    s.busy += lockwait + render
    return s
end

"""
Level of the song before the limiter at the end of `render!` (`tanh`), in dB above full scale, from
the highest sample `peak` after it: well above 0 the limiter works hard and the sound distorts.
(Metronome and setup player are mixed in after the limiter and can lift `peak` to 1 and more.)
"""
drive_db(peak::Real) = peak <= 0 ? -Inf : round(20 * log10(atanh(min(Float64(peak), 0.99999))); digits = 1)

"Share of the time of a block the audio thread needs for it, in percent: near 100 it cannot keep up."
audio_load(s::AudioStats) = s.blocks == 0 ? 0.0 : 100 * s.busy / (s.blocks * BLOCK / SR)

"""
    buffer_empty(fill, pause, wrote, capacity) -> (empty, fill)

Model of the sound card's buffer: `fill` seconds of audio were in it when the last block was handed
over; the program then took `pause` seconds until it had the next one, and handing that over took
`wrote` seconds. `empty` says that the buffer ran out during the pause, which is heard as a dropout.
Only the pause counts: while the write waits the buffer is full (a card that stalls there is not our
dropout). A write that waited leaves the buffer full, so the new `fill` is `capacity` then; this
keeps the estimate right where the card takes several blocks at once (MME) and at the start, when
nothing is known about the fill level.
"""
function buffer_empty(fill::Float64, pause::Float64, wrote::Float64, capacity::Float64)
    blk = BLOCK / SR
    cap = max(capacity, blk)
    left = fill - pause
    return left < 0, wrote > blk / 4 ? cap : min(max(left, 0.0) + blk - wrote, cap)
end

"Blocks after which the audio thread checks whether the output takes them faster than it plays them."
const RACE_BLOCKS = 256

"""
An output that does not wait: `audio` seconds were handed over in `wall` seconds, far faster than a
buffer of `capacity` seconds explains (seen with DirectSound, where a song ran 190 times too fast).
"""
output_races(audio::Real, wall::Real, capacity::Real) = wall < (audio - capacity) / 4

const GC_SEEN = Ref(Base.gc_num())
const AUDIO_SOUNDING = Ref(false)

ms(x) = round(1000x; digits = 1)

"""
    audio_report!(eng) -> String

Called about once a second by the windows' loops. Takes the timing of the audio thread since the
last call. If a dropout happened while something sounded, it goes to the log with the longest times
of each part and the garbage collection in that second, and a status text is returned (else `""`).
When the sound ends, a summary of the whole passage goes to the log (`audio timing`).
"""
function audio_report!(eng::Engine)
    busy = audio_busy(eng)
    s, total = lock(eng.lock) do
        c = copy(AUDIO_STATS); reset!(AUDIO_STATS)
        t = nothing
        if busy != AUDIO_SOUNDING[]
            busy || (t = copy(AUDIO_TOTAL))
            reset!(AUDIO_TOTAL)
            AUDIO_SOUNDING[] = busy
        end
        c, t
    end
    gc = Base.gc_num(); old = GC_SEEN[]; GC_SEEN[] = gc
    if total !== nothing && total.blocks > 0
        logev("audio timing"; seconds = round(total.blocks * BLOCK / SR; digits = 1), dropouts = total.late,
              underflows = total.underflows, load_percent = round(audio_load(total); digits = 1),
              gap_ms = ms(total.gap), lock_ms = ms(total.lockwait), render_ms = ms(total.render), write_ms = ms(total.write),
              peak = round(total.peak; digits = 3), drive_db = drive_db(total.peak),
              latency_ms = ms(eng.clock.latency), api = AUDIO_API[], rt = eng.rt[])
    end
    (busy && s.late + s.underflows > 0) || return ""
    logev("audio dropout"; dropouts = s.late, underflows = s.underflows, load_percent = round(audio_load(s); digits = 1),
          gap_ms = ms(s.gap), lock_ms = ms(s.lockwait), render_ms = ms(s.render), write_ms = ms(s.write),
          gc_runs = gc.pause - old.pause, gc_ms = round((gc.total_time - old.total_time) / 1e6; digits = 1))
    return L("Audio-Aussetzer: Auslastung {1} %, längste Zeiten: Pause {2}, Warten {3}, Rechnen {4}, Soundkarte {5} ms.",
             round(Int, audio_load(s)), ms(s.gap), ms(s.lockwait), ms(s.render), ms(s.write))
end

"Output latency of `stream` in s as reported by PortAudio, else the requested `fallback`."
function stream_latency(stream, fallback::Real)
    try
        p = PortAudio.LibPortAudio.Pa_GetStreamInfo(stream.pointer_to)
        if p != C_NULL
            l = unsafe_load(p).outputLatency
            l > 0 && return Float64(l)
        end
    catch e
        @debug "stream latency not available" exception = e
    end
    return Float64(fallback)
end

"Audio output chosen in the settings (`audio_device`, a device name); \"\" = the system's default."
audio_device_setting() = (v = get(load_settings(), "audio_device", ""); v isa AbstractString ? String(v) : "")

"Name of the audio output open right now (\"\" while none is open)."
const AUDIO_OPEN = Ref("")

"Host API of the open output, e.g. \"Windows WASAPI\" (\"\" while none is open)."
const AUDIO_API = Ref("")

# no DirectSound: its stream took the blocks without waiting (Windows test of 1.8.2), see output_races
const WIN_APIS = ["wasapi" => "Windows WASAPI", "mme" => "MME"]

"The setting `audio_api`: \"wasapi\" or \"mme\"; anything else is \"auto\" (WASAPI first)."
function audio_api_setting()
    v = get(load_settings(), "audio_api", "auto")
    return v isa AbstractString && any(p -> first(p) == lowercase(v), WIN_APIS) ? lowercase(v) : "auto"
end

"Host APIs of PortAudio that have a stereo output, by their names (see `WIN_APIS`)."
function host_apis()
    try
        return unique(d.host_api for d in PortAudio.devices() if d.output_bounds.max_channels >= 2)
    catch e
        @debug "host APIs not available" exception = e
        return String[]
    end
end

"""
Choices of the menu *Treiber* in the audio window as `key => label`: "auto" and those of `WIN_APIS`
that this PortAudio really has (`available`). Empty where PortAudio has one sound system only.
"""
function api_choices(; windows::Bool = Sys.iswindows(), available = windows ? host_apis() : String[])
    windows || return Pair{String,String}[]
    return vcat("auto" => L("Automatisch"), [k => replace(n, "Windows " => "") for (k, n) in WIN_APIS if n in available])
end

"""
    audio_apis(setting; windows) -> Vector{String}

PortAudio host APIs to try, best first. Windows: WASAPI, then MME; PortAudio itself would take MME,
the older one. The setting `audio_api` ("wasapi" or "mme") puts one of them first, the other stays
as a fallback. Empty on other systems: PortAudio's default API.
"""
function audio_apis(setting = audio_api_setting(); windows::Bool = Sys.iswindows())
    windows || return String[]
    names = last.(WIN_APIS)
    k = setting isa AbstractString ? findfirst(p -> first(p) == lowercase(setting), WIN_APIS) : nothing
    return k === nothing ? names : vcat(names[k], deleteat!(copy(names), k))
end

"Default output device of host API `api` (its name), or `nothing` if the API or a device is missing."
function api_default_output(api::AbstractString)
    LP = PortAudio.LibPortAudio
    for i in 0:(LP.Pa_GetHostApiCount() - 1)
        p = LP.Pa_GetHostApiInfo(i)
        p == C_NULL && continue
        info = unsafe_load(p)
        unsafe_string(info.name) == api || continue
        return info.defaultOutputDevice < 0 ? nothing : PortAudio.get_device(info.defaultOutputDevice)
    end
    return nothing
end

"""
    audio_outputs() -> Vector{String}

Names of the stereo outputs of one host API (the first of `audio_apis` that has any on Windows, the
API of the default output elsewhere), so a device is listed once and not again for every other host
API. Empty if PortAudio finds no output. The list is the one PortAudio read at its start or at the
last `restart_audio!(eng; rescan = true)`.
"""
function audio_outputs()
    try
        devs = [d for d in PortAudio.devices() if d.output_bounds.max_channels >= 2]
        for api in audio_apis()
            names = unique(d.name for d in devs if d.host_api == api)
            isempty(names) || return names
        end
        di = PortAudio.get_default_output_index()
        di < 0 && return unique(d.name for d in devs)
        api = PortAudio.get_device(di).host_api
        return unique(d.name for d in devs if d.host_api == api)
    catch e
        @debug "no audio device list" exception = e
        return String[]
    end
end

"""
Two names of the same output. MME cuts names off after 31 characters, so a name chosen with one
host API also fits the full name of another one.
"""
same_output(a::AbstractString, b::AbstractString) =
    a == b || (min(length(a), length(b)) >= 31 && (startswith(a, b) || startswith(b, a)))

"Output device `name` of the default host API (see `audio_outputs`), or `nothing`."
function audio_output(name::AbstractString)
    isempty(name) && return nothing
    di = PortAudio.get_default_output_index()
    api = di < 0 ? nothing : PortAudio.get_device(di).host_api
    devs = [d for d in PortAudio.devices() if d.name == name && d.output_bounds.max_channels >= 2]
    k = findfirst(d -> api === nothing || d.host_api == api, devs)
    return k === nothing ? (isempty(devs) ? nothing : devs[1]) : devs[k]
end

"`PaWasapiStreamInfo` of PortAudio 19.7 (pa_win_wasapi.h)."
struct WasapiInfo
    size::Culong
    api::Cint
    version::Culong
    flags::Culong
    channel_mask::Culong
    host_out::Ptr{Cvoid}
    host_in::Ptr{Cvoid}
    thread_priority::Cint
    category::Cint
    option::Cint
end

"""
WASAPI in shared mode with `paWinWasapiAutoConvert`: Windows converts our 44.1 kHz to the rate set
for the device (often 48 kHz); without the flag such a device could not be opened.
"""
wasapi_info() = WasapiInfo(sizeof(WasapiInfo), 13, 1, 1 << 6, 0, C_NULL, C_NULL, 0, 0, 0)

"""
    output_tries(name, apis, outputs) -> Vector{Tuple{String,String}}

Order in which `open_output` tries `(device, api)`; device `""` is the default of that API.
`outputs` has the device names per API. The first API that has outputs is the chosen driver: a
name it has is tried there, then with the other APIs, then the defaults. A name it does not have
belongs to another driver (MME's "Sound Mapper", or a device that is gone): the driver decides and
the defaults are tried at once, else such a name would keep the audio on the old driver.
"""
function output_tries(name::AbstractString, apis, outputs)
    k = findfirst(a -> !isempty(get(outputs, a, String[])), apis)
    known = !isempty(name) && k !== nothing && any(n -> same_output(n, name), outputs[apis[k]])
    return [(want, api) for want in (known ? (String(name), "") : ("",)) for api in apis]
end

"""
    open_output(name, latency) -> (stream, device)

Opens the output `name` (`""` = the system's default) for playback; `device` is `nothing` for
PortAudio's own default. On Windows the host APIs of `audio_apis` are tried in the order of
`output_tries`, an API that cannot open the device goes to the log. A chosen device the driver
does not have is reported and its default is taken.
"""
function open_output(name::AbstractString, latency::Real)
    # warn_xruns: no warning from inside the audio thread (it would make the next block late), see audio_report!
    kw = (samplerate = SR, latency = latency, frames_per_buffer = BLOCK, warn_xruns = false)
    apis = audio_apis()
    if !isempty(apis)
        devs = [d for d in PortAudio.devices() if d.output_bounds.max_channels >= 2]
        outputs = Dict(api => [d.name for d in devs if d.host_api == api] for api in apis)
        for (want, api) in output_tries(name, apis, outputs)
            dev = nothing
            try
                if isempty(want)
                    dev = api_default_output(api)
                else
                    k = findfirst(d -> d.host_api == api && same_output(d.name, want), devs)
                    dev = k === nothing ? nothing : devs[k]
                end
                if dev === nothing
                    logev("audio api has no such output"; api, device = isempty(want) ? "default" : want)
                    continue
                end
                info = Ref(wasapi_info())
                stream = GC.@preserve info begin
                    ptr = api == "Windows WASAPI" ? Ptr{Cvoid}(Base.unsafe_convert(Ptr{WasapiInfo}, info)) : C_NULL
                    PortAudio.PortAudioStream(dev, 0, 2; output_info = ptr, kw...)
                end
                isempty(name) || !isempty(want) || audio_not_found(name)
                return stream, dev
            catch e
                logev("audio output not opened"; api, device = dev === nothing ? "" : dev.name, error = sprint(showerror, e))
            end
        end
    end
    dev = audio_output(name)
    isempty(name) || dev !== nothing || audio_not_found(name)
    stream = dev === nothing ? PortAudio.PortAudioStream(0, 2; kw...) :
                               PortAudio.PortAudioStream(dev, 0, 2; kw...)
    return stream, dev
end

function audio_not_found(device)
    @warn L("Audio-Ausgang „{1}“ nicht gefunden, nehme den Standard.", device)
    logev("audio device not found"; device)
    return nothing
end

"""
Set while the audio is closed only to be opened again at once (`restart_audio!` with `keep`): the
audio thread then leaves the transport as it is, so a playing song goes on after the gap.
"""
const AUDIO_KEEP = Ref(false)

"""
    restart_audio!(eng; rescan = false, keep = false) -> eng

Closes the audio output and opens it again with the device of the settings (`audio_device`).
`rescan = true` lets PortAudio read the devices anew first, so a device plugged in meanwhile
appears, and "Standard" follows a default changed in the system (Windows: headphones plugged in).
`keep = true` leaves a playing song running: it goes on where it was once the output is open.
"""
function restart_audio!(eng::Engine; rescan::Bool = false, keep::Bool = false)
    AUDIO_KEEP[] = keep
    try
        stop_audio!(eng)
    finally
        AUDIO_KEEP[] = false
    end
    if rescan
        # the default as it is before PortAudio reads the devices: a change after this moment is
        # then seen by follow_default!, whichever of the two PortAudio has picked up
        d = system_default_output()
        isempty(d) || (DEFAULT_SEEN[] = d)
        try
            PortAudio.terminate(); PortAudio.initialize()
            logev("audio devices read again"; outputs = length(audio_outputs()))
        catch e
            @warn L("Audio-Geräte lassen sich nicht neu einlesen") exception = e
        end
    end
    return start_audio!(eng)
end

"Name of a waveOut device from the bytes of a WAVEOUTCAPSW (UTF-16 from byte 9, at most 32 units)."
function wave_name(caps::Vector{UInt8})
    u = collect(reinterpret(UInt16, caps[9:72]))
    n = findfirst(==(0x0000), u)
    return transcode(String, u[1:(n === nothing ? end : n - 1)])
end

"""
    system_default_output() -> String

Windows: number and name of the output device Windows plays on as default (winmm, the device the
wave mapper prefers), "" if unknown. PortAudio reads the default only at its start, so this is what
shows that the user switched the output in Windows. The name is part of it, as Windows lists the
default device first: the number stays 0 when another device becomes the default. Other systems:
"" (PipeWire and PulseAudio move a stream on their own).
"""
function system_default_output()
    @static if Sys.iswindows()
        try
            id = Ref{UInt32}(0); flags = Ref{UInt32}(0)
            WAVE_MAPPER = Ptr{Cvoid}(UInt(0xffffffff))    # (HWAVEOUT)WAVE_MAPPER
            DRVM_MAPPER_PREFERRED_GET = UInt32(0x2015)
            r = ccall((:waveOutMessage, "winmm"), UInt32, (Ptr{Cvoid}, UInt32, Ptr{UInt32}, Ptr{UInt32}),
                      WAVE_MAPPER, DRVM_MAPPER_PREFERRED_GET, id, flags)
            (r == 0 && id[] != typemax(UInt32)) || return ""
            caps = zeros(UInt8, 84)                       # sizeof(WAVEOUTCAPSW)
            r = ccall((:waveOutGetDevCapsW, "winmm"), UInt32, (UInt, Ptr{UInt8}, UInt32), UInt(id[]), caps, UInt32(84))
            return string(id[], ":", r == 0 ? wave_name(caps) : "")
        catch
            return ""
        end
    else
        return ""
    end
end

"""
System default output the open audio belongs to: what `system_default_output` gave just before the
audio was opened last (\"\" = not looked yet). A different value now means the default was changed.
"""
const DEFAULT_SEEN = Ref("")

"The audio thread ended with an error (device unplugged or switched off); `follow_default!` opens the audio again."
const AUDIO_LOST = Ref(false)
"Time (`time()`) of the next try to open a lost audio output again."
const AUDIO_RETRY = Ref(0.0)

"Name of the open output for messages: the chosen device, else the system's default (with its name, if known)."
function output_label()
    isempty(AUDIO_OPEN[]) || return AUDIO_OPEN[]
    name = last(split(DEFAULT_SEEN[], ':'; limit = 2))
    return isempty(name) ? L("Standard (System)") : L("Standard (System)") * ": " * name
end

"Something is sounding: song, setup player or metronome. Switching the output would cut it off."
audio_busy(eng::Engine) = eng.playing || player_active(eng.player) || eng.metro.on

"""
    follow_default!(eng; now = system_default_output()) -> Bool

Keeps the audio on a usable output; called about once a second by the windows' loops. Returns
`true` when it opened the audio again.

- The audio thread ended with an error (`AUDIO_LOST`: the device was unplugged or switched off,
  e.g. headphones or a monitor with speakers): reads the devices again and opens the output, the
  default if the chosen one is gone. If that fails, the next try comes 5 s later.
- The audio runs on the system's default (setting "Standard") and the default is another one than
  when the audio was opened (Windows: other speakers chosen, headphones or a monitor plugged in):
  opens the audio on the new default at once. A playing song goes on after the short gap. If the
  new device cannot be opened yet, it is tried again like a lost output.

`reopen!` is the restart (replaced in the tests, which use no sound card).
"""
function follow_default!(eng::Engine; now::AbstractString = system_default_output(),
                         reopen! = e -> restart_audio!(e; rescan = true, keep = true))
    if AUDIO_LOST[]
        time() < AUDIO_RETRY[] && return false
        AUDIO_RETRY[] = time() + 5
        isempty(now) || (DEFAULT_SEEN[] = now)
        logev("audio output lost, opening again"; default = now)
        reopen!(eng)                                 # throws if no output can be opened: try again later
        AUDIO_LOST[] = false
        return true
    end
    isempty(now) && return false
    prev = DEFAULT_SEEN[]
    if isempty(prev) || prev == now || !eng.running || !isempty(AUDIO_OPEN[])
        isempty(prev) && logev("system default output"; device = now)
        DEFAULT_SEEN[] = now                         # also when a device was chosen: no switch later
        return false
    end
    DEFAULT_SEEN[] = now
    logev("system default output changed"; from = prev, to = now, playing = audio_busy(eng))
    try
        reopen!(eng)
    catch
        AUDIO_LOST[] = true; AUDIO_RETRY[] = time() + 2      # a device just plugged in may not be ready yet
        rethrow()
    end
    return true
end

"""
    start_audio!(eng; device = audio_device_setting(), latency = audio_latency())

Opens the audio device and starts the audio thread. `device`: name of an output (see
`audio_outputs`), `""` or `nothing` for the system's default; a device that is not found is
reported and the default is used. `latency` (seconds) is the buffer to the
sound card: it is the delay of play/stop and metronome start, but too small a buffer lets garbage
collection pauses (Julia briefly halts all threads) cause dropouts.
"""
function start_audio!(eng::Engine; device = audio_device_setting(), latency::Real = audio_latency())
    eng.running && return eng
    if Threads.nthreads() < 2
        @warn L("Julia läuft mit nur einem Thread – Audio kann stottern. Starte mit `julia -t auto`.")
    end
    # Warm-up: precompile the render! paths so the JIT doesn't hit during playback
    warm = Engine(copy(eng.song), eng.kit)
    start_seq!(warm, [1], 1)
    metro_start!(warm.metro)
    warm.seqout.sent = sizehint!(Tuple{Float64,Int32}[], 4096)   # MIDI output path, nothing sent
    wp = warm.player                         # player path with pause, beep, EQ and reverb
    wp.items = [zeros(Float32, 4BLOCK, 2)]; wp.cues = [BLOCK]; wp.delays = [0.01]; wp.beeps = [true]; wp.hall = 2
    wp.mframe = [[1, 2BLOCK]]; wp.mmsg = [Int32[0x99, 0x89]]; wp.mchans = [0x0200]   # MIDI entry (no output open)
    player_eq!(wp, 1, 0, 800, 0); player_start!(wp, 1; pause = true)
    wbuf = zeros(Float32, BLOCK, 2)
    for _ in 1:200
        render!(warm, wbuf)
    end
    want = device === nothing ? "" : String(device)
    stream, dev = open_output(want, latency)
    # "" = the system's default (follow_default! then watches it), also after a chosen device was not found
    AUDIO_OPEN[] = isempty(want) || dev === nothing || !(dev.name == want || same_output(dev.name, want)) ? "" : dev.name
    AUDIO_API[] = dev === nothing ? "" : dev.host_api
    AUDIO_LOST[] = false
    eng.running = true
    eng.clock.latency = stream_latency(stream, latency)    # what the sound card reports
    eng.metro.latency = eng.clock.latency                # metronome display delay: the same
    eng.player.mlat = 1000 * hit_delay(eng.clock.latency, 0)   # player MIDI: rendering to hearing, ms
    eng.seqout.mlat = eng.player.mlat
    logev("audio started"; device = dev === nothing ? "default" : dev.name * " (" * dev.host_api * ")", latency_set = latency,
          latency_reported = round(eng.clock.latency; digits = 4), block = BLOCK, rate = SR)
    sink = direct_sink(stream, BLOCK)
    lock(() -> (eng.clock.n = 0), eng.lock)                # block times from before a restart no longer fit
    eng.task = Threads.@spawn begin
        buf = zeros(Float32, BLOCK, 2)
        rt = rt_priority(); rt_thread = Culong(0)
        # timing of the last block, noted at the next one while the engine lock is held (see AudioStats)
        cap = eng.clock.latency; fill = 0.0; n = 0; tprev = time_ns(); blk = BLOCK / SR
        gap = lockwait = render = wrote = peak = 0.0; late = under = false
        twin = tprev; pace = false; npace = 0; tpace = tprev      # see output_races
        try
            while eng.running
                if rt > 0 && (me = current_thread()) != rt_thread   # the task may move to another thread
                    if set_thread_sched!(me, rt)
                        rt_thread == 0 || set_thread_sched!(rt_thread, 0)   # the old thread back to normal
                        rt_thread == 0 && (@info L("Audio-Thread läuft mit Echtzeit-Priorität {1}.", rt); logev("audio realtime priority"; rt))
                        rt_thread = me
                        eng.rt[] = rt
                    else
                        @warn L("Echtzeit-Priorität für den Audio-Thread nicht erlaubt – normale Priorität.")
                        rt = 0; eng.rt[] = 0
                    end
                end
                t0 = time_ns()
                lock(eng.lock)
                t1 = time_ns()
                try
                    if n > 0
                        note_block!(AUDIO_STATS, gap, lockwait, render, wrote, peak, late, under)
                        note_block!(AUDIO_TOTAL, gap, lockwait, render, wrote, peak, late, under)
                    end
                    log_block!(eng.clock, t1, eng.samplepos)
                    render!(eng, buf)
                finally
                    unlock(eng.lock)
                end
                peak = Float64(maximum(abs, buf))
                t2 = time_ns()
                under = write_block!(stream, sink, buf)
                if pace                                        # the output does not wait: keep the tempo here
                    ahead = (n + 1 - npace) * blk - (time_ns() - tpace) / 1e9
                    ahead > cap / 2 && sleep(ahead - cap / 2)
                end
                t3 = time_ns()
                gap = (t0 - tprev) / 1e9; lockwait = (t1 - t0) / 1e9; render = (t2 - t1) / 1e9; wrote = (t3 - t2) / 1e9
                late, fill = buffer_empty(fill, (t2 - tprev) / 1e9, wrote, cap)
                (n += 1) * BLOCK < 2SR && (late = false)       # the first two seconds: the buffer is only filling
                if n % RACE_BLOCKS == 0
                    if !pace && output_races(RACE_BLOCKS * blk, (t3 - twin) / 1e9, cap)
                        pace = true; npace = n; tpace = t3
                        logev("audio output does not wait"; api = AUDIO_API[], audio_s = round(RACE_BLOCKS * blk; digits = 2),
                              wall_s = round((t3 - twin) / 1e9; digits = 3))
                        @warn L("Der Audio-Ausgang nimmt die Daten ohne zu warten; das Tempo hält jetzt das Programm. Bitte unter Audio … einen anderen Treiber oder Ausgang wählen.")
                    end
                    twin = t3
                end
                tprev = t3
            end
        catch e
            # typically the device is gone (unplugged, monitor switched off): follow_default! opens another
            if eng.running
                AUDIO_LOST[] = true; AUDIO_RETRY[] = 0.0
                logev("audio thread ended"; error = sprint(showerror, e))
                @warn L("Audio-Ausgang verloren, er wird neu geöffnet.") exception = e
            else
                @error "Audio-Thread beendet" exception = (e, catch_backtrace())
            end
        finally
            rt_thread == 0 || set_thread_sched!(rt_thread, 0)
            eng.rt[] = 0
            try close(stream) catch e; @debug "audio stream not closed" exception = e end   # a lost device may refuse
            AUDIO_OPEN[] = ""; AUDIO_API[] = ""
            # also after an error: show the transport stopped and let start_audio! open it again
            eng.running = false
            AUDIO_KEEP[] || lock(eng.lock) do
                eng.playing = false
                eng.shown_step[] = -1
                empty!(eng.pending); empty!(eng.humpend)
            end
        end
    end
    return eng
end

function stop_audio!(eng::Engine)
    eng.task === nothing || logev("audio stopped")
    eng.running = false
    eng.task === nothing || wait(eng.task)
    eng.task = nothing
    return eng
end

# ---------------------------------------------------------------------------
# Export
# ---------------------------------------------------------------------------

"""
    start_offline!(eng; countin, repeats) -> eng

Starts count-in + `repeats` × chain once, for the WAV and MIDI export. As in live playback, step 1
comes after a lead-in of `LEAD_IN` samples, so the grace notes of a flam or drag on step 1 have
room; the exports cut it off again (see [`offline_start`](@ref)). Events then come from
[`next_event`](@ref) and [`fire_event!`](@ref), the same path as in `render!`.
"""
function start_offline!(eng::Engine; countin::Int, repeats::Int)
    eng.samplepos = 0
    start_seq!(eng, vcat(fill(0, countin), repeat(eng.song.chain, max(repeats, 1))), 0)
    return eng
end

"""
    export_pickup(eng) -> (samples, den)

Pickup before step 1 in an export without loop: `(0, 0)` without grace notes before step 1;
with a flam or drag on step 1 (no count-in) a 16th of the tempo of step 1, doubled until it
holds the grace notes (`den` = note value 16, 8, ...). WAV and MIDI file both start that long
before beat 1. Call it right after [`start_offline!`](@ref).
"""
function export_pickup(eng::Engine)
    lead = eng.next_step_at - minimum(first, eng.pending; init = eng.next_step_at)
    lead > 0 || return 0, 0
    len, den = 60 / pattern_bpm(eng.song, current_pattern(eng)) * SR / 4, 16
    while len < lead && den > 1
        len *= 2; den ÷= 2
    end
    return round(Int, len), den
end

"""
First sample of an export without loop (0-based engine time, negative if the pickup is longer
than the lead-in): step 1, or with a flam or drag on step 1 the start of the pickup bar
(see [`export_pickup`](@ref)). Call it right after [`start_offline!`](@ref).
"""
offline_start(eng::Engine) = round(Int, eng.next_step_at) - export_pickup(eng)[1]

const LOOP_MIN_BARS = 8                  # a loop with Human or conditions has at least this many bars

"Song varies from pass to pass: *Human* is on or a note has a condition."
varies(song::Song) = song.human > 0 || any(p -> any(t -> has_cond(p, t), 1:NTRACKS), song.patterns)

"""
    loop_repeats(song, repeats) -> Int

Repeats of the chain in a loop export. A module or player plays the loop over and over, so with
*Human* or conditions a short loop would bring back the same deviations every few bars: then the
loop has at least `LOOP_MIN_BARS` bars (whole chains), otherwise `repeats` as given.
"""
function loop_repeats(song::Song, repeats::Int)
    repeats = max(repeats, 1)
    varies(song) || return repeats
    return max(repeats, cld(LOOP_MIN_BARS, length(song.chain)))
end

"""
    render_song(song, kit; repeats, countin, click, loop, tail) -> Matrix{Float32}

Renders count-in + `repeats` × chain offline as a stereo matrix (samples × 2).

`loop = true`: seamless loop. No count-in, the length matches the chain exactly, and the
decay after the last bar (cymbals, reverb) is added to the beginning and the grace notes of a
flam or drag on step 1 go to the end – so the file sounds as if played through when looped
endlessly, with no gap and no cut-off reverb.

Without loop and without count-in, a flam or drag on step 1 starts the file with a pickup of a
16th before beat 1 (longer for a long flam or drag at a fast tempo), the same as in the MIDI
export (see `DrumMachine.export_pickup`).

`tail` is the decay in seconds after the last step (silence below -70 dB is trimmed); with the
Echo effect it is at least as long as the repeats need (one 8th per repeat).
"""
function render_song(song::Song, kit::Kit; repeats::Int = song.repeats, countin::Int = song.countin,
                     click::Bool = song.click, loop::Bool = song.loop,
                     tail::Real = max(loop ? 4.0 : 2.0, song.fx == "Echo" ? fx_tail("Echo", song.bpm, SR) / SR : 0.0))
    loop && (countin = 0; repeats = loop_repeats(song, repeats))
    s = copy(song)
    s.click = click
    eng = Engine(s, kit)
    start_offline!(eng; countin, repeats)
    L = round(Int, eng.next_step_at)            # step 1 (after the lead-in)
    a = loop ? L : offline_start(eng)           # first sample of the file
    blocks = Matrix{Float32}[]
    buf = zeros(Float32, BLOCK, 2)
    while !eng.finished
        render!(eng, buf)
        push!(blocks, copy(buf))
    end
    songend = round(Int, eng.next_step_at)      # end of the last step
    for _ in 1:ceil(Int, tail * SR / BLOCK)     # decay; also plays the last ornament strokes
        render!(eng, buf)
        push!(blocks, copy(buf))
    end
    y = reduce(vcat, blocks)
    if loop
        # sample k of y is time k-1, i.e. loop position k-1-L: the decay after the end goes to the
        # beginning, the grace notes of step 1 in the lead-in to the end
        n = clamp(songend - L, 1, size(y, 1))
        out = zeros(Float32, n, 2)
        @inbounds for k in 1:size(y, 1), c in 1:2
            out[mod1(k - L, n), c] += y[k, c]
        end
        return out
    end
    # Trim the decay after the song end once it is quieter than -70 dB
    last = findlast(>(10^(-70 / 20)), vec(maximum(abs, y; dims = 2)))
    n = clamp(max(songend, something(last, 0)), max(a + 1, 1), size(y, 1))
    a >= 0 && return y[a+1:n, :]
    return vcat(zeros(Float32, -a, 2), y[1:n, :])     # pickup longer than the lead-in
end

const TRANSLIT = Dict('ä' => "ae", 'ö' => "oe", 'ü' => "ue", 'Ä' => "Ae", 'Ö' => "Oe", 'Ü' => "Ue", 'ß' => "ss")

"""
    ascii_filename(name) -> String

File name of ASCII characters only, as required e.g. by drum modules (Roland TD-27):
umlauts are spelled out (ä → ae, ß → ss), accents removed (é → e), all other
characters except letters, digits, spaces and `. _ - ( )` become `_`.
"""
function ascii_filename(name::AbstractString)
    s = join(get(TRANSLIT, c, string(c)) for c in name)
    s = Base.Unicode.normalize(s; stripmark = true)
    s = replace(s, r"[^A-Za-z0-9 ._()\-]" => "_")
    s = replace(s, r"_{2,}" => "_")
    return strip(s)
end

"""
    export_wav(path, song, kit; mono = song.mono, bits = 16, kw...) -> path

Writes the rendered song as a standard WAV (RIFF, PCM, 44.1 kHz, 16 bit like an audio CD):
stereo or, with `mono = true`, single-channel. The file name is converted to pure ASCII
with [`ascii_filename`](@ref); the path actually written is returned.
Other keywords as for [`render_song`](@ref).
"""
function export_wav(path::AbstractString, song::Song, kit::Kit; mono::Bool = song.mono, bits::Int = 16, kw...)
    path = joinpath(dirname(path), ascii_filename(basename(path)))
    s = copy(song)
    s.mono = mono
    y = render_song(s, kit; kw...)
    mono && (y = y[:, 1:1])                # both channels are identical
    mkpath(dirname(abspath(path)))
    bits in (16, 24) || error(L("bits muss 16 oder 24 sein"))
    q = 2^(bits - 1) - 1
    pcm = round.(Int32, clamp.(y, -1, 1) .* q)
    WAV.wavwrite(bits == 16 ? Int16.(pcm) : pcm, path; Fs = SR, nbits = bits,
                 compression = WAV.WAVE_FORMAT_PCM)
    logev("WAV exported"; path, song = song.name, kit = kit.name, seconds = round(size(y, 1) / SR; digits = 1), bits)
    return path
end


"""
    td27_name_warning(path) -> String

Hint for the Roland TD-27 song player: it shows only 16 characters of a file name correctly, and a
name ending in `_Click` is taken as the click track of another song. Returns `""` if all is fine.
"""
function td27_name_warning(path::AbstractString)
    base = splitext(basename(path))[1]
    msgs = String[]
    length(base) > 16 && push!(msgs, L("Name hat {1} Zeichen, das TD-27 zeigt nur 16", length(base)))
    endswith(lowercase(base), "_click") && push!(msgs, L("Name endet auf _Click – das TD-27 hält die Datei für eine Klick-Spur"))
    return join(msgs, "; ")
end

"Export length in seconds (without decay; with loop, without count-in)."
function song_seconds(song::Song; repeats::Int = song.repeats, countin::Int = song.loop ? 0 : song.countin)
    song.loop && (repeats = loop_repeats(song, repeats))
    bar(p) = sum(step_samples(song, s, p) for s in 0:p.steps-1) / SR
    first = song.patterns[song.chain[1]]
    return countin * bar(first) + max(repeats, 1) * sum(bar(song.patterns[i]) for i in song.chain)
end

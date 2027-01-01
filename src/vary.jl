# Pattern tools: shift, double, variations, pattern text for the clipboard.

"""
    shift_pattern(p, k) -> Pattern

Copy of `p` with every hit moved `k` steps later (negative: earlier), around the end of the bar.
Ornaments and conditions move with their hits, calls and arms with their step.
"""
function shift_pattern(p::Pattern, k::Integer)
    q = copy(p)
    n = p.steps
    for s in 1:n
        d = mod1(s + k, n)
        q.grid[:, d] = p.grid[:, s]
        q.orn[:, d] = p.orn[:, s]
        q.cond[:, d] = p.cond[:, s]
    end
    q.calls = sort!([(mod1(s + k, n), t, w) for (s, t, w) in p.calls if s <= n])
    q.arms = Dict(mod1(s + k, n) => w for (s, w) in p.arms if s <= n)
    return q
end

"""
    double_pattern(p) -> Pattern

Copy of `p` twice as long, the second half a copy of the first (e.g. 16 → 32 steps), so the
second bar can be varied. `nothing` if the result would have more than 32 steps.
"""
function double_pattern(p::Pattern)
    2p.steps > MAXSTEPS && return nothing
    q = copy(p)
    n = p.steps
    q.steps = 2n
    for m in (q.grid, q.orn, q.cond)
        m[:, n+1:2n] = m[:, 1:n]
    end
    append!(q.calls, [(s + n, t, w) for (s, t, w) in p.calls if s <= n]); sort!(q.calls)
    for (s, w) in p.arms
        s <= n && (q.arms[s+n] = w)
    end
    return q
end

# Variations: each takes the groove and returns a new pattern
"The 8th off-beat ('and') of a beat; for triplet grids the last triplet of the beat."
and_8th(s, spb) = spb in (3, 6) ? mod(s - 1, spb) == spb - spb ÷ 3 : mod(s - 1, spb) == spb ÷ 2

"Ghost notes on the snare between the 8th notes, each with 50 % probability (so every pass differs)."
function vary_ghosts(p::Pattern, spb::Int)
    q = copy(p)
    sn, k = track_index("Snare"), track_index("Kick")
    for s in 1:p.steps
        mod(s - 1, spb) == 0 && continue                 # not on the beat
        spb >= 4 && iseven(spb) && mod(s - 1, spb ÷ 2) == 0 && continue   # not on the 'and'
        q.grid[sn, s] == 0 && q.grid[k, s] == 0 || continue
        q.grid[sn, s] = 0x01; q.orn[sn, s] = 0x00; q.cond[sn, s] = 0x32
    end
    return q
end

"Extra bass drum: on the 'and' of the beats without kick or snare, each with 25 % probability, and on the 'and' before the last beat."
function vary_kick(p::Pattern, spb::Int)
    q = copy(p)
    sn, k = track_index("Snare"), track_index("Kick")
    nb = cld(p.steps, spb)
    for s in 1:p.steps
        and_8th(s, spb) || continue
        q.grid[sn, s] == 0 && q.grid[k, s] == 0 || continue
        last = cld(s, spb) == nb - 1                     # 'and' before the last beat: always
        q.grid[k, s] = 0x02; q.orn[k, s] = 0x00; q.cond[k, s] = last ? 0x00 : 0x19
    end
    return q
end

"Open hi-hat on the last 'and' of the bar (instead of the closed one), closed by the foot (pedal hi-hat) on beat 1."
function vary_open_hh(p::Pattern, spb::Int)
    q = copy(p)
    hh, ho, hp = track_index("HiHat"), track_index("HHOpen"), track_index("HHPedal")
    s = findlast(i -> and_8th(i, spb), 1:p.steps)
    s === nothing && return q
    lv = max(q.grid[hh, s], 0x02)
    q.grid[hh, s] = 0x00
    for x in s+1:p.steps                               # nothing closes it before the bar ends
        q.grid[hh, x] = 0x00
    end
    q.grid[ho, s] = lv; q.orn[ho, s] = 0x00; q.cond[ho, s] = 0x00
    q.grid[hh, 1] == 0 && q.grid[ho, 1] == 0 && (q.grid[hp, 1] = max(q.grid[hp, 1], 0x02))
    return q
end

"Crash and bass drum on beat 1 (e.g. the first bar after a fill), no hi-hat or ride there."
function vary_crash(p::Pattern, ::Int)
    q = copy(p)
    for id in ("HiHat", "HHOpen", "Ride", "RideBell")
        q.grid[track_index(id), 1] = 0x00
    end
    c, k = track_index("Crash"), track_index("Kick")
    q.grid[c, 1] = 0x03; q.cond[c, 1] = 0x00
    q.grid[k, 1] = max(q.grid[k, 1], 0x02)
    return q
end

"""
Half as many hi-hat and ride notes: a track with notes between the 8ths keeps only the 8ths
(16th grid), otherwise only the beats are kept.
"""
function vary_thin(p::Pattern, spb::Int)
    q = copy(p)
    on8(s) = spb >= 4 && iseven(spb) && mod(s - 1, spb ÷ 2) == 0
    for id in ("HiHat", "Ride")
        t = track_index(id)
        eighths = any(s -> p.grid[t, s] > 0 && !on8(s) && mod(s - 1, spb) != 0, 1:p.steps) && spb >= 4 && iseven(spb)
        for s in 1:p.steps
            (eighths ? on8(s) : mod(s - 1, spb) == 0) || (q.grid[t, s] = 0x00)
        end
    end
    return q
end

"Variations: (name, generator)."
const VARIATIONS = [
    ("Ghost Notes (50 %)",  vary_ghosts),   # i18n-ok: names translated at display
    ("Bassdrum",            vary_kick),   # i18n-ok
    ("Offene Hi-Hat am Ende", vary_open_hh),   # i18n-ok
    ("Crash auf 1",         vary_crash),   # i18n-ok
    ("Hi-Hat halbiert",     vary_thin),   # i18n-ok
]

"""
    make_variation(p, steps_per_beat, kind) -> Pattern

New pattern from `p` with the variation `VARIATIONS[kind]`: 1 ghost notes on the snare (each
with 50 % probability), 2 extra bass drum, 3 open hi-hat at the end of the bar, 4 crash on beat
1, 5 half as many hi-hat and ride notes.
"""
make_variation(p::Pattern, spb::Int, kind::Integer) = VARIATIONS[kind][2](p, spb)

# Pattern as text (clipboard): the TOML of one [[pattern]] of a song file, with a first line that
# marks it, so Ctrl+V can tell it from a drum JSON.
const PATTERN_TEXT_MARK = "# DrumMachine pattern"

"""
    pattern_text(p) -> String

Pattern `p` as text: the `[[pattern]]` table of the song format (see [`pattern_from_text`](@ref)).
"""
function pattern_text(p::Pattern)
    io = IOBuffer()
    println(io, PATTERN_TEXT_MARK)
    TOML.print(io, Dict("pattern" => [pattern_to_dict(p)]); sorted = true)
    return String(take!(io))
end

"""
    pattern_from_text(txt) -> Pattern or nothing

Pattern from text written by [`pattern_text`](@ref), also a `[[pattern]]` copied from a song
file. `nothing` if the text is no pattern.
"""
function pattern_from_text(txt::AbstractString)
    occursin("[[pattern]]", txt) || startswith(lstrip(txt), PATTERN_TEXT_MARK) || return nothing
    d = try
        TOML.parse(txt)
    catch
        return nothing
    end
    ps = get(d, "pattern", nothing)
    ps isa AbstractVector && !isempty(ps) && ps[1] isa AbstractDict || return nothing
    return song_from_dict(Dict("pattern" => ps[1:1])).patterns[1]
end

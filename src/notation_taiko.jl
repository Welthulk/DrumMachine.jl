# Taiko notation: the staves of the score (one line per instrument) and kuchi shoga, the syllables
# the strokes are spoken with. The layout itself is `sheet` in notation.jl.

# One staff: name and `track => (position, head, syllable family)`; position 4 is the line.
function taiko_staff(name, tracks::Pair...)
    heads = fill((0, :none), NTRACKS); says = fill(:none, NTRACKS)
    for (id, (pos, shape, say)) in tracks
        t = track_index(id)
        heads[t] = (pos, shape); says[t] = say
    end
    return StaffDef(name, Tuple(heads), 1, Tuple(says))
end

"""
The staves of a taiko score from the highest to the lowest instrument. The stroke on the skin is
a note on the line, the stroke on the rim a cross above it. The metal shares one staff: kane on
the line (ringing as a diamond, damped as a cross), chappa above, suzu below.
"""
const TAIKO_STAVES = (
    taiko_staff("Kane", "Kane" => (4, :diamond, :chan), "KaneChi" => (4, :x, :chi), "Chappa" => (6, :xbold, :jan), "Suzu" => (2, :x, :shan)),
    taiko_staff("Shime", "Shime" => (4, :dot, :ten), "ShimeKa" => (6, :x, :ka)),
    taiko_staff("Ko-Daiko", "Ko" => (4, :dot, :don), "KoKa" => (6, :x, :ka)),
    taiko_staff("Chu-Daiko", "Chu" => (4, :dot, :don), "ChuKa" => (6, :x, :ka)),
    taiko_staff("O-Daiko", "ODaiko" => (4, :dot, :don), "ODaikoKa" => (6, :x, :ka)),
)

"""
    score_staves(song) -> Vector{StaffDef}

The staves `song` is set on: the drum staff, or for a taiko song the staves of the instruments
that play anywhere in its chain (all of them if nothing plays yet). The metal staff is named
after the instrument on it, or Narimono if several share it.
"""
function score_staves(song::Song)
    is_taiko(song) || return [DRUM_STAFF]
    pats = [song.patterns[p] for p in unique(song.chain) if 1 <= p <= length(song.patterns)]
    plays(t) = any(p -> any(!iszero, @view p.grid[t, 1:p.steps]), pats)
    staves = StaffDef[]
    for st in TAIKO_STAVES
        on = [t for t in 1:NTRACKS if st.heads[t][2] !== :none && plays(t)]
        isempty(on) && continue
        name = st.name
        if st.name == "Kane"                               # one instrument: its name, several: the small percussion
            names = unique(first(split(TAIKO_TRACKS[t][2])) for t in on)
            name = length(names) == 1 ? names[1] : "Narimono"
        end
        push!(staves, StaffDef(name, st.heads, st.lines, st.says))
    end
    return isempty(staves) ? collect(TAIKO_STAVES) : staves
end

"Syllables of the stroke on the rim from the setting `taiko_rim`: `:kara` (ka, ra) or `:taka` (ta, ka, and tak for a long one)."
rim_syllables() = get(load_settings(), "taiko_rim", "kara") == "taka" ? :taka : :kara

"Syllables of the shime from the setting `taiko_shime`: `:ten` (ten, te ke) or `:don` (don, do ko, as on the other drums)."
shime_syllables() = get(load_settings(), "taiko_shime", "ten") == "don" ? :don : :ten

"Syllables of the figure short, long, short on the skin from the setting `taiko_sync`: `:dokon` (do kon ko) or `:yokata` (yo ka ta)."
sync_syllables() = get(load_settings(), "taiko_sync", "dokon") == "yokata" ? :yokata : :dokon

# Whether that figure starts with stroke `i` (see `taiko_strokes`): an 8th on the beat, a quarter, an 8th,
# and the next stroke on a beat again; `q` = half steps of a quarter.
function is_yokata(strokes, i::Int, q::Int)
    i + 2 <= length(strokes) || return false
    a, b, c = strokes[i], strokes[i+1], strokes[i+2]
    return a[1] % q == 0 && 2 * (b[1] - a[1]) == q && c[1] - b[1] == q && (c[1] + c[7]) % q == 0 &&
           all(s -> s[3] in (:don, :ten) && !s[4], (a, b, c))
end

# Syllable of one stroke: family, left hand, length class (3 = a quarter or longer, 2 = an 8th,
# 1 = shorter), ghost note.
function syllable(say::Symbol, left::Bool, len::Int, ghost::Bool, rim::Symbol)
    if say === :don
        ghost && return left ? "ku" : "tsu"
        return len == 3 ? (left ? "kon" : "don") : len == 2 ? (left ? "ko" : "do") : (left ? "go" : "do")
    elseif say === :ten
        ghost && return left ? "ku" : "tsu"
        return len == 3 ? (left ? "ken" : "ten") : (left ? "ke" : "te")
    elseif say === :ka
        rim === :taka && return len == 3 ? "tak" : left ? "ka" : "ta"
        return left ? "ra" : "ka"
    elseif say === :chan
        return len == 3 ? "chan" : "cha"
    elseif say === :chi
        return left ? "ki" : "chi"
    elseif say === :jan
        return len == 3 ? "jan" : "ja"
    else
        return len == 3 ? "shan" : "sha"
    end
end

# The strokes of pattern `p` on staff `st` with the hand that plays them (rules: see `kuchi_shoga`):
# half step, track, syllable family, ghost note, accent, left hand (damped kane: up), half steps
# until the next stroke or the bar line.
function taiko_strokes(p::Pattern, st::StaffDef, spb::Int)
    q = 2spb
    strokes = Tuple{Int,Int,Symbol,Bool,Bool,Bool}[]       # half step, track, family, ghost, accent, left by ornament
    for s in 1:p.steps, second in (false, true)
        ts = [t for t in 1:NTRACKS if st.says[t] !== :none && p.grid[t, s] > 0 && (!second || p.orn[t, s] == ORN_DOUBLE)]
        isempty(ts) && continue
        t = ts[argmin([st.heads[t][1] for t in ts])]       # skin and rim at once: the skin is spoken
        lv = maximum(p.grid[t, s] for t in ts)
        push!(strokes, (2 * (s - 1) + second, t, st.says[t], lv == 1, lv == 3, !second && p.orn[t, s] == ORN_LEFT))
    end
    out = Tuple{Int,Int,Symbol,Bool,Bool,Bool,Int}[]
    left = false; prevgap = typemax(Int); up = false
    for (i, (h, t, say, ghost, accent, forced)) in enumerate(strokes)
        gap = (i < length(strokes) ? strokes[i+1][1] : 2 * p.steps) - h      # until the next stroke or the bar line
        since = i > 1 ? h - strokes[i-1][1] : typemax(Int)
        # faster strokes start with the right hand again, but not a single short one that leads to the beat (swing)
        again = gap < prevgap && i < length(strokes) && strokes[i+1][1] % q != 0
        left = forced || isodd(h) || (since < q && !again && !left)          # odd: second stroke of a double stroke
        # the damped kane goes down and up (chi ki), a ringing stroke between starts it anew
        up = say === :chi && i > 1 && strokes[i-1][3] === :chi && since < q && !up
        push!(out, (h, t, say, ghost, accent, say === :chi ? up : left, gap))
        prevgap = gap
    end
    return out
end

# The left hand sounds a little different. A long or accented kon is hardly softer than the don: in a
# practice video of beginners it was about 2 dB and 0.13 semitones, good players are more even, so it is
# less here, still less on the o-daiko, which the experienced ones play, and nothing on the shime.
# The short ko between two strokes of the right hand is light, on every drum: don do ko is heard as
# an even pulse of the right hand (don, do) with the ko in between, not as a stroke and a double stroke.
# In the opening of a performance, played by the shime alone, the ko is about 3 dB softer than the do.
const KON_DB = -0.9
const KON_PITCH = -0.08
const KO_DB = -3.0
const STROKE_KON = 0x01
const STROKE_KO = 0x02

"Level in dB and pitch in semitones of a stroke with the left hand (`STROKE_KON` or `STROKE_KO`) on track `t`, against the right hand."
function kon_sound(t::Int, hand::UInt8)
    share = TRACK_IDS[t] == "Kick" ? 0.8 : TRACK_IDS[t] == "HiHat" ? 0.0 : 1.0     # o-daiko, shime, the others
    return hand == STROKE_KO ? KO_DB : share * KON_DB, share * KON_PITCH
end

"Whether the left hand sounds different (setting `taiko_kon`, default yes; switch in the notation window)."
kon_setting() = get(load_settings(), "taiko_kon", true) !== false

"""
Sets `out[t, s]` for the strokes on the skin that the left hand plays in pattern `p` (see [`kuchi_shoga`](@ref)):
`STROKE_KO` for a plain short stroke off the beat right after one with the right hand (the ko of doko),
`STROKE_KON` for all others, 0 = right hand.
"""
function left_hands!(out::Matrix{UInt8}, p::Pattern, spb::Int)
    fill!(out, 0x00)
    q = 2spb
    for st in TAIKO_STAVES
        prev = -q; prevleft = true
        for (h, t, say, ghost, accent, left, gap) in taiko_strokes(p, st, spb)
            if left && iseven(h) && say in (:don, :ten)
                light = !ghost && !accent && !prevleft && h % q != 0 && h - prev < q && gap < q
                out[t, h÷2+1] = light ? STROKE_KO : STROKE_KON
            end
            prev = h; prevleft = left
        end
    end
    return out
end

"""
    kuchi_shoga(p, staff, steps_per_beat; rim = :kara, shime = :ten, sync = :dokon, counted = true) -> Vector{Tuple{Int,String}}

The strokes of pattern `p` on `staff` as spoken syllables: position in half steps from the start
of the bar (odd for the second stroke of a double stroke) and the syllable.

The syllable tells the hand and the length. A stroke on the skin that lasts a quarter or longer
is *don* with the right hand and *kon* with the left, an 8th *do* and *ko*, anything shorter *do*
and *go*; on the shime *ten*/*ken* and *te*/*ke* (with `shime = :don` as on the other drums). A stroke on the rim is *ka* and *ra* (with
`rim = :taka`: *ta* and *ka*, a long one *tak*). Ghost notes are *tsu* and *ku*, accents are
written in capitals. The kane rings as *chan* (short: *cha*) and is damped as *chi* and *ki*,
chappa are *jan*, suzu *shan*. With `sync = :yokata` the figure 8th, quarter, 8th on the skin is
*yo ka ta* instead of *do kon ko*. A rest that is counted aloud is *su*: where a beat begins with a
rest and a stroke follows in it, and on an empty first or third beat before a stroke on the next.
It is left out with `counted = false`, for a piece that says itself what is called (`Pattern.calls`).

The hands are not in the song, they follow from the rhythm: a stroke is played with the right
hand unless it comes less than a quarter after the one before, then the hands alternate; a group
of faster strokes within a beat starts with the right again (do do-go: right, right, left), a
single short one before the beat does not (swing: the right hand stays on the beats). The ornament `l`
(`ORN_LEFT`) sets a stroke to the left hand where a piece wants it otherwise (don kon).
"""
function kuchi_shoga(p::Pattern, st::StaffDef, spb::Int; rim::Symbol = :kara, shime::Symbol = :ten,
                     sync::Symbol = :dokon, counted::Bool = true)
    q = 2spb
    out = Tuple{Int,String}[]
    strokes = taiko_strokes(p, st, spb)
    figure = 0; held = Int[]                               # where the last yo ka ta began; beats its ka lasts over
    for (i, (h, _, say, ghost, accent, left, gap)) in enumerate(strokes)
        sync === :yokata && (figure == 0 || i > figure + 2) && is_yokata(strokes, i, q) && (figure = i; push!(held, h + q))
        len = gap >= q ? 3 : 3gap >= q ? 2 : 1
        str = figure > 0 && i <= figure + 2 ? ("yo", "ka", "ta")[i-figure+1] :
              syllable(say === :ten ? shime : say, left, len, ghost, rim)
        push!(out, (h, accent ? uppercase(str) : str))
    end
    counted || return out
    # rests counted aloud
    at = Set(first.(strokes))
    nbeats = p.steps ÷ spb
    first_in(b) = minimum((h for h in at if (b - 1) * q <= h < b * q); init = typemax(Int))
    for b in 1:nbeats
        f = first_in(b); start = (b - 1) * q
        if f != typemax(Int)
            f > start && !(start in held) && push!(out, (start, "su"))
        elseif isodd(b) && b < nbeats && first_in(b + 1) == b * q
            push!(out, (start, "su"))
        end
    end
    return sort!(out; by = first)
end

"Does the instrument of staff `st` play at step `s`?"
plays_at(st::StaffDef, p::Pattern, s::Int) = any(t -> st.heads[t][2] !== :none && p.grid[t, s] > 0, 1:NTRACKS)

"""
The staff of `staves` a call of pattern `p` stands above: that of its drum; without a drum (or if
its drum has no staff) the lowest one that rests there, else the top one.
"""
function call_staff(p::Pattern, staves, (s, t, _)::Call)
    k = t > 0 ? findfirst(st -> st.heads[t][2] !== :none, staves) : nothing
    return something(k, findlast(st -> !plays_at(st, p, s), staves), 1)
end

"The track that stands for a staff: the skin of its drum, on the metal staff the kane."
staff_track(st::StaffDef) = something(findfirst(h -> h[2] in (:dot, :diamond), st.heads), 1)

"The calls of pattern `p` above staff `k` of `staves`, as position in half steps and the words in quotation marks."
function calls_on(p::Pattern, staves, k::Int)
    here = [c for c in p.calls if c[1] <= p.steps && call_staff(p, staves, c) == k]
    return [(2 * (s - 1), join((string('"', c[3], '"') for c in here if c[1] == s), " ")) for s in unique(first.(here))]
end

"""
    edited_calls(p, staves, k, step, word) -> Vector{Call}

The calls of pattern `p` after choosing `word` for `step` on staff `k`: it takes the place of the
word there, the sticks (*Klack*) stand beside a word. What is there already is taken away, as is
everything there with `word = ""`.
"""
function edited_calls(p::Pattern, staves, k::Int, step::Int, word::AbstractString)
    here(c) = c[1] == step && call_staff(p, staves, c) == k
    isempty(word) && return filter(!here, p.calls)
    out = filter(c -> !(here(c) && is_sticks(c[3]) == is_sticks(word)), p.calls)
    any(c -> here(c) && c[3] == word, p.calls) || push!(out, (step, staff_track(staves[k]), String(word)))
    return sort!(out)
end

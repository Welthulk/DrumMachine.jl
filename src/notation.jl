# Drum notation: turns a song into the drawing elements of a score (pure functions, no window).
# One voice, as common drum tabs on the web write it: all hits of a step share one stem, the
# stems point down to a beam line below the staff, beams per beat. Note values come from the
# onsets (the grid has no note lengths), so nothing is ever tied over a bar line. Coordinates are
# pixels, x to the right, y upwards (the rows go down from 0), sized by the staff space `sp`.

# Staff position (half spaces above the bottom line, 8 = top line) and head shape per track, in
# the order of TRACKS: kick, snare, side stick, hi-hat, open hi-hat, hi-hat pedal, tom 1, tom 2,
# floor tom, ride, ride bell, crash.
const NOTE_HEADS = ((1, :dot), (5, :dot), (5, :x), (9, :x), (9, :ox), (-1, :x), (7, :dot), (6, :dot), (3, :dot),
                    (8, :x), (8, :diamond), (10, :xbold))
# Tracks that keep time, as groups read together: hi-hat (closed and open) and ride. Their
# accents are left out of the score when they only mark the beats (see `beat_accents`).
const TIMEKEEPERS = ((4, 5), (10,))

"""
One staff of a score: its name, per track the position and shape of the note head (`:none` = the
track is not on this staff), the number of lines (5, or 1 with the line at position 4), and per
track how its stroke is spoken (`:none` everywhere = no syllables above this staff, see
`kuchi_shoga`).
"""
struct StaffDef
    name::String
    heads::NTuple{NTRACKS,Tuple{Int,Symbol}}
    lines::Int
    says::NTuple{NTRACKS,Symbol}
end
const DRUM_STAFF = StaffDef("", NOTE_HEADS, 5, ntuple(_ -> :none, NTRACKS))
has_syllables(st::StaffDef) = any(!=(:none), st.says)

"Where a staff is in its row, in pixels: top and bottom line, position 0, beam line, middle, ends of the bar lines."
struct StaffGeo
    ytop::Float32
    ybot::Float32
    y0::Float32
    ybeam::Float32
    ymid::Float32
    bartop::Float32
    barbot::Float32
end
five_lines(ytop, sp) = StaffGeo(ytop, ytop - 4sp, ytop - 4sp, ytop - 6.6f0sp, ytop - 2sp, ytop, ytop - 4sp)
one_line(y, sp) = StaffGeo(y, y, y - 2sp, y - 3.0f0sp, y, y + 1.5f0sp, y - 1.5f0sp)

"A note value: length in half steps, number of beams (0 = quarter, 1 = 8th, 2 = 16th …), dotted, inside a tuplet."
struct NoteValue
    len::Int
    beams::Int
    dotted::Bool
    tuplet::Bool
end

"""
    note_values(q) -> Vector{NoteValue}

The note values that fit the grid, longest first. `q` is the length of a quarter note in half
steps (twice the steps per beat, so the two strokes of a double stroke have whole positions).
Triplet grids (`q` divisible by 3) give triplet values.
"""
function note_values(q::Int)
    vals = NoteValue[]
    add(len, beams, dotted, tuplet) =
        isinteger(len) && len >= 1 && push!(vals, NoteValue(Int(len), beams, dotted, tuplet))
    if q % 3 == 0
        t = q // 3                                         # one triplet 8th
        add(q, 0, false, false); add(2t, 0, false, true)
        for (k, d) in enumerate((1, 2, 4, 8))
            add(3t // 2d, k, true, true); add(t // d, k, false, true)
        end
    else
        add(q, 0, false, false)
        for (k, d) in enumerate((2, 4, 8, 16))
            add(3q // 2d, k, true, false); add(q // d, k, false, false)
        end
    end
    return sort!(vals; by = v -> -v.len)
end

"One note or rest of a beat: start in half steps from the beat start, its value, rest or note."
struct Fig
    at::Int
    value::NoteValue
    rest::Bool
end

"""
    beat_figures(onsets, n, q) -> Vector{Fig}

Notes and rests of one beat. `onsets` are the positions of the hits in half steps from the beat
start (sorted), `n` the length of the beat in half steps (shorter than `q` for the cut last beat
of an odd bar), `q` the half steps of a quarter. A note lasts until the next one or the end of the
beat, as far as a note value allows; rests fill what is left. With steps `x..x` in the 16th grid
this gives a dotted 8th and a 16th, with `..x.` an 8th rest and an 8th.
"""
function beat_figures(onsets::Vector{Int}, n::Int, q::Int)
    vals = note_values(q)
    figs = Fig[]
    function rests!(a, b)
        while a < b
            v = vals[findfirst(v -> !v.dotted && v.len <= b - a && a % v.len == 0, vals)]
            push!(figs, Fig(a, v, true))
            a += v.len
        end
    end
    rests!(0, isempty(onsets) ? n : onsets[1])
    for (i, o) in enumerate(onsets)
        stop = i < length(onsets) ? onsets[i+1] : n
        v = vals[findfirst(v -> v.len <= stop - o, vals)]
        push!(figs, Fig(o, v, false))
        rests!(o + v.len, stop)
    end
    return figs
end

"""
    time_signature(steps, steps_per_beat) -> (beats, unit)

Time signature of a pattern: 16 steps of 16ths are 4/4, 8 are 2/4, 14 are 7/8, 3 are 3/16.
"""
function time_signature(steps::Int, spb::Int)
    steps % spb == 0 && return (steps ÷ spb, 4)
    spb % 3 == 0 && return (cld(steps, spb), 4)           # cut beat in a triplet grid: no plain signature
    r = steps // 4spb                                      # length in whole notes
    d = max(denominator(r), 4)
    return (numerator(r) * (d ÷ denominator(r)), d)
end

"""
    beat_accents(p, tracks, steps_per_beat) -> Bool

Whether the accents of the time keeping `tracks` (read as one line, e.g. closed and open hi-hat)
in pattern `p` do nothing but mark a steady pulse, the beats or the 8ths: every accent is on the
pulse, every hit on the pulse is accented, and there are hits between. The score leaves such
accents out, an accent sign on every beat of every bar would only be noise.
"""
function beat_accents(p::Pattern, tracks, spb::Int)
    for pulse in (spb, spb ÷ 2)
        (pulse >= 2 && spb % pulse == 0) || continue
        acc = plain = false
        ok = true
        for s in 1:p.steps
            lv = maximum(p.grid[t, s] for t in tracks)
            lv == 0 && continue
            on = (s - 1) % pulse == 0
            if (lv == 3) != on                             # accent off the pulse, or a plain hit on it
                ok = false
                break
            end
            on ? (acc = true) : (plain = true)
        end
        ok && acc && plain && return true
    end
    return false
end

"""
    cymbal_accents!(song, mode) -> song

Sets the accents of hi-hat (closed and open) and ride in all patterns of `song`: with `:down` the
hits on the beats are accents and all others normal, with `:up` the hits on the off-beats (the
8th between two beats, in the 8th triplet grid the third triplet), with `:none` all are normal.
Ghost notes stay ghost notes.
"""
function cymbal_accents!(song::Song, mode::Symbol)
    mode in (:down, :up, :none) || throw(ArgumentError("mode must be :down, :up or :none"))
    spb = song.steps_per_beat
    for p in song.patterns, s in 1:p.steps, ts in TIMEKEEPERS, t in ts
        p.grid[t, s] >= 2 && (p.grid[t, s] = cymbal_level(mode, s, spb))
    end
    return song
end

# Level of a hi-hat or ride hit on step `s` under an accent scheme (see `cymbal_accents!`).
function cymbal_level(mode::Symbol, s::Int, spb::Int)
    o = (s - 1) % spb
    up = spb == 3 ? 2 : spb ÷ 2
    return (mode === :down && o == 0) || (mode === :up && spb > 1 && o == up) ? 0x03 : 0x02
end

"""
    cymbal_accent_mode(song) -> Symbol

Which accent scheme of [`cymbal_accents!`](@ref) the hi-hat and ride of `song` follow: `:none`,
`:down` or `:up`; `:mixed` if none of them (accents set by hand).
"""
function cymbal_accent_mode(song::Song)
    spb = song.steps_per_beat
    for mode in (:none, :down, :up)
        all(p.grid[t, s] < 2 || p.grid[t, s] == cymbal_level(mode, s, spb)
            for p in song.patterns for s in 1:p.steps for ts in TIMEKEEPERS for t in ts) && return mode
    end
    return :mixed
end

"One bar of the score: chain position, pattern, row, and where its steps are (for the cursor and for clicks)."
struct BarBox
    pos::Int                     # position in the chain
    pat::Int                     # pattern number
    row::Int
    x0::Float32                  # left and right edge
    x1::Float32
    ytop::Float32                # top and bottom of the row band
    ybot::Float32
    ctop::Float32                # top and bottom of the cursor: the staves of the row
    cbot::Float32
    stepx::Vector{Float32}       # x where each step starts, and the end of the last one
    staffy::Vector{Float32}      # middle of each staff
end

"""
The drawing elements of a score, see [`sheet`](@ref). Line kinds are lists of point pairs
(`staff`, `barlines`, `stems`, `beams`, `flags`, `xheads`, `xbold`, `strokes`), `heads`, `graces`,
`dots`, `rings`, `diamonds` and `arms` are centres, `texts` holds `(position, string)` per kind
(`:barno`, `:pat`, `:timesig`, `:tuplet`, `:cond`, `:paren`, `:buzz`, `:title`, `:info`, and in a
score with several staves `:staffname`, `:syll`, the spoken syllables, `:call`, the words called out,
and `:arm`, the letters on the discs of the arms).
"""
struct Sheet
    sp::Float32
    width::Float32
    height::Base.RefValue{Float32}
    staff::Vector{Point2f}       # staff and ledger lines
    barlines::Vector{Point2f}
    stems::Vector{Point2f}
    beams::Vector{Point2f}       # thick: beams, half and whole rests, clef, final bar line
    flags::Vector{Point2f}
    xheads::Vector{Point2f}      # cross heads (cymbals, side stick)
    xbold::Vector{Point2f}       # crash
    strokes::Vector{Point2f}     # rests, accents, slashes of grace notes
    heads::Vector{Point2f}       # filled heads (drums)
    graces::Vector{Point2f}      # small heads of flam and drag
    dots::Vector{Point2f}        # dots of dotted notes and of rests
    rings::Vector{Point2f}       # circle of the open hi-hat
    diamonds::Vector{Point2f}    # ride bell
    arms::Vector{Point2f}        # discs of the arms that swing in a taiko score, the letter is in `texts`
    texts::Dict{Symbol,Vector{Tuple{Point2f,String}}}
    bars::Vector{BarBox}
    rows::Vector{NTuple{2,Float32}}   # top and bottom of each row band
end
Sheet(sp, width) = Sheet(sp, width, Ref(0.0f0), (Point2f[] for _ in 1:14)..., Dict{Symbol,Vector{Tuple{Point2f,String}}}(),
                         BarBox[], NTuple{2,Float32}[])

"""
    chord(p, s; second = false, heads = NOTE_HEADS) -> (tracks, aside)

The hits of step `s` of pattern `p` as one chord: the tracks from the lowest head up, and for each
whether its head stands on the other side of the stem. Heads a second apart or on the same line
do not fit above each other, so the upper one moves aside. `second` gives the second stroke of a
double stroke (only the tracks that have one). `heads` are the heads of the staff (see `StaffDef`),
tracks that are not on it are left out.
"""
function chord(p::Pattern, s::Int; second::Bool = false, heads = NOTE_HEADS)
    tracks = sort!([t for t in 1:NTRACKS if heads[t][2] !== :none && p.grid[t, s] > 0 && !(second && p.orn[t, s] != ORN_DOUBLE)];
                   by = t -> heads[t][1])
    aside = falses(length(tracks))
    last = -100
    for (i, t) in enumerate(tracks)
        pos = heads[t][1]
        aside[i] = pos - last <= 1
        aside[i] || (last = pos)
    end
    return tracks, aside
end

seg!(v::Vector{Point2f}, x0, y0, x1, y1) = (push!(v, Point2f(x0, y0), Point2f(x1, y1)); nothing)
label!(sh::Sheet, kind::Symbol, x, y, str) = (push!(get!(sh.texts, kind, Tuple{Point2f,String}[]), (Point2f(x, y), str)); nothing)

# Width of the steps of a pattern in staff spaces, and the room left of each note for grace
# notes. A step with a double stroke holds two notes, flam and drag need room before the note.
# The staves of a score share the widths, so their steps stand below each other; syllables need
# more room than notes.
function step_widths(p::Pattern, spb::Int, staves = (DRUM_STAFF,))
    base = spb <= 2 ? 2.6f0 : spb == 3 ? 2.0f0 : spb == 4 ? 1.55f0 : spb <= 6 ? 1.4f0 : 1.35f0
    any(has_syllables, staves) && (base *= 1.3f0)
    w = fill(base, p.steps); pad = zeros(Float32, p.steps)
    for s in 1:p.steps
        hit = false; dbl = false; ghost = false; grace = 0.0f0
        for t in 1:NTRACKS
            p.grid[t, s] == 0 && continue
            hit = true
            ghost |= p.grid[t, s] == 1
            o = p.orn[t, s]
            dbl |= o == ORN_DOUBLE
            grace = max(grace, o == ORN_FLAM ? 1.0f0 : o == ORN_DRAG ? 1.8f0 : 0.0f0)
        end
        hit || continue
        dbl && (w[s] = max(1.8f0 * base, 2.9f0))
        ghost && (w[s] += 0.45f0)
        any(st -> any(chord(p, s; heads = st.heads)[2]), staves) && (grace += 1.1f0)   # a head on the other side of the stem
        pad[s] = grace
        w[s] += grace
    end
    return w, pad
end

# Rest of a value with `beams` hooks (0 = quarter rest), centred on the middle of the staff.
function rest!(sh::Sheet, x, ymid, beams::Int)
    sp = sh.sp
    pt(dx, dy) = Point2f(x + dx * sp, ymid + dy * sp)
    line!(pts) = for i in 1:length(pts)-1
        push!(sh.strokes, pts[i], pts[i+1])
    end
    if beams == 0
        line!([pt(-0.22, 1.35), pt(0.28, 0.62), pt(-0.24, -0.02), pt(0.26, -0.62), pt(-0.12, -0.5), pt(-0.32, -0.92), pt(0.05, -1.35)])
    else
        up = (beams - 1) / 2                               # centre rests with several hooks
        for k in 0:beams-1
            dx = -0.26 * k; dy = up - k
            push!(sh.dots, pt(-0.3 + dx, 0.42 + dy))
            line!([pt(-0.3 + dx, 0.3 + dy), pt(0.04 + dx, 0.22 + dy), pt(0.38 + dx, 0.55 + dy)])
        end
        line!([pt(0.38, 0.55 + up), pt(0.38 - 0.26 * (beams - 1) - 0.4, 0.55 + up - (beams - 1) - 1.55)])
    end
    return
end

"""
    sheet(song; width = 1200, sp = 10) -> Sheet

Sets `song` as drum notation: one bar per chain entry, rows as wide as `width` pixels, staff space
`sp` pixels. Returns the drawing elements (see [`Sheet`](@ref)) and, in `bars`, where every bar
and every step is, for the cursor and for clicks.

One voice with the stems down. Accents get the accent sign above the notes (left out on hi-hat and
ride when they only mark the beats), ghost notes stand in parentheses, a double stroke is written
out as two notes of half the length, flam and drag as small notes before the note, the buzz roll
as a z on the stem. Conditions (`50%`, `1:4`) stand below the beam.

A taiko song (`song.style == "taiko"`) is set as a score: one line per instrument that plays,
the strokes on the skin on the line, the strokes on the rim as crosses above it, and above each
staff the syllables the strokes are spoken with (see `kuchi_shoga`; `rim` chooses the syllables
of the rim, `:kara` or `:taka`, `shime` those of the shime, `:ten` or `:don`, `sync` those of the
figure short, long, short, `:dokon` or `:yokata`). Where the song has
marks for the arms (`Pattern.arms`), they stand as discs with R or L above the syllables of the
chu-daiko, or of the lowest drum if none plays.
"""
function sheet(song::Song; width::Real = 1200, sp::Real = 10, rim::Symbol = rim_syllables(),
               shime::Symbol = shime_syllables(), sync::Symbol = sync_syllables())
    sp = Float32(sp); W = Float32(width)
    sh = Sheet(sp, W)
    spb = song.steps_per_beat; q = 2spb
    npat = length(song.patterns)
    chain = [p for p in song.chain if 1 <= p <= npat]
    staves = score_staves(song)
    score = is_taiko(song)                                 # a score: one-line staves with their names
    counted = !has_calls(song)                             # rests counted aloud; not if the piece says what is called
    margin = 1.6f0sp; tsw = 2.3f0sp; padl = 0.9f0sp; padr = 0.35f0sp
    clefw = score ? (0.62f0 * maximum(length(st.name) for st in staves) + 1.6f0) * sp : 2.6f0sp
    head = score ? 6.2f0sp : 4.7f0sp                       # from the top of a row to its first staff line
    # a call over a stroke of the top staff stands a line higher: room below the bar numbers
    score && any(p -> any(c -> c[1] <= p.steps && call_staff(p, staves, c) == 1 && plays_at(staves[1], p, c[1]), p.calls), song.patterns[unique(chain)]) &&
        (head += 1.5f0sp)
    pitch = 9.4f0sp                                        # from staff to staff in a score
    armk = !score || all(p -> isempty(song.patterns[p].arms), chain) ? 0 :       # staff with the arms above it, 0 = none
           something(findfirst(st -> st.name == "Chu-Daiko", staves), length(staves))
    armh = armk > 0 ? 2.1f0sp : 0.0f0                      # their room above that staff
    rowh = score ? head + (length(staves) - 1) * pitch + armh + 5.4f0sp : 13.7f0sp
    titleh = 4.4f0sp
    hw = 1.25f0sp                                          # width of a note head

    label!(sh, :title, margin, -1.9f0sp, song.name)
    grid = spb == 4 ? L("16tel") : spb == 2 ? L("8tel") : spb == 3 ? L("8tel-Triolen") : spb == 6 ? L("16tel-Triolen") : L("32tel")
    info = string(round(Int, song.bpm), " BPM  ·  ", grid, "  ·  ", length(chain) == 1 ? L("1 Takt") : L("{1} Takte", length(chain)))
    abs(song.swing - default_swing(spb)) > 0.005 && (info *= string("  ·  Swing ", round(Int, 100 * song.swing), " %"))
    if score
        info *= "  ·  Taiko"
    else
        # the accents of a steady pulse are not drawn (see `beat_accents`), so the header names the scheme
        mode = cymbal_accent_mode(song)
        mode === :down && (info *= "  ·  " * L("Hi-Hat/Ride: Downbeat betont"))
        mode === :up && (info *= "  ·  " * L("Hi-Hat/Ride: Upbeat betont"))
    end
    label!(sh, :info, margin, -3.5f0sp, info)

    # pass 1: widths of the bars, rows filled from the left
    plans = Dict(p => step_widths(song.patterns[p], spb, staves) for p in unique(chain))
    sigs = [time_signature(song.patterns[p].steps, spb) for p in chain]
    showsig = [i == 1 || sigs[i] != sigs[i-1] for i in eachindex(chain)]
    fixed = [padl + padr + (showsig[i] ? tsw : 0.0f0) for i in eachindex(chain)]
    flex = [sum(plans[p][1]) * sp for p in chain]
    avail = W - 2margin - clefw
    rows = UnitRange{Int}[]
    let a = 1, used = 0.0f0
        for i in eachindex(chain)
            need = fixed[i] + flex[i]
            if i > a && used + need > avail
                push!(rows, a:i-1); a = i; used = 0.0f0
            end
            used += need
        end
        isempty(chain) || push!(rows, a:length(chain))
    end

    # pass 2: draw
    scale = 1.0f0
    for (r, range) in enumerate(rows)
        f = (avail - sum(fixed[range])) / sum(flex[range])
        # the last row is not stretched to the full width, it keeps the density of the row before
        scale = r == length(rows) && f > 1 ? min(f, r == 1 ? 1.0f0 : scale) : clamp(f, 0.5f0, 1.6f0)
        rowtop = -(titleh + (r - 1) * rowh)
        geos = [score ? one_line(rowtop - head - (k - 1) * pitch - (k >= armk ? armh : 0.0f0), sp) : five_lines(rowtop - head, sp) for k in eachindex(staves)]
        ctop = score ? geos[1].ytop + 2.0f0sp : rowtop - 3.4f0sp          # the cursor covers the staves
        cbot = score ? geos[end].ybot - 3.4f0sp : rowtop - 12.1f0sp
        push!(sh.rows, (rowtop, rowtop - rowh))
        left = score ? margin + clefw - 0.5f0sp : margin                   # where the staff lines start
        if score
            for (st, g) in zip(staves, geos)
                label!(sh, :staffname, margin, g.ytop - 0.38f0sp, st.name)
            end
            armk > 0 && label!(sh, :staffname, margin, geos[armk].ytop + 5.65f0sp, L("Arme"))
        else
            seg!(sh.beams, margin + 0.75f0sp, geos[1].y0 + sp, margin + 0.75f0sp, geos[1].y0 + 3sp)     # percussion clef
            seg!(sh.beams, margin + 1.45f0sp, geos[1].y0 + sp, margin + 1.45f0sp, geos[1].y0 + 3sp)
        end
        x = margin + clefw
        for i in range
            pnum = chain[i]; p = song.patterns[pnum]
            widths, pads = plans[pnum]
            x0 = x
            label!(sh, :barno, x0 + 0.15f0sp, rowtop - 0.9f0sp, string(i))
            pl = string("P", pnum)
            p.bpm > 0 && (pl *= string("  ·  ", round(Int, p.bpm), " BPM"))
            label!(sh, :pat, x0 + (0.75f0 * ndigits(i) + 0.9f0) * sp, rowtop - 0.9f0sp, pl)
            if showsig[i]
                for g in geos
                    label!(sh, :timesig, x + 1.15f0sp, g.y0 + 3sp, string(sigs[i][1]))
                    label!(sh, :timesig, x + 1.15f0sp, g.y0 + sp, string(sigs[i][2]))
                end
                x += tsw
            end
            x += padl
            stepx = Vector{Float32}(undef, p.steps + 1)
            for s in 1:p.steps
                stepx[s] = x
                x += widths[s] * sp * scale
            end
            stepx[end] = x
            x += padr
            push!(sh.bars, BarBox(i, pnum, r, x0, x, rowtop, rowtop - rowh, ctop, cbot, stepx, [g.ymid for g in geos]))
            if armk > 0
                for (s, arm) in p.arms
                    s <= p.steps || continue
                    xa = stepx[s] + (pads[s] + 0.15f0) * sp + hw / 2                 # above the note of the step
                    push!(sh.arms, Point2f(xa, geos[armk].ytop + 6.0f0sp))
                    label!(sh, :arm, xa, geos[armk].ytop + 6.0f0sp, arm)
                end
            end
            for (k, (st, g)) in enumerate(zip(staves, geos))
                seg!(sh.barlines, x, g.barbot, x, g.bartop)
                i == length(chain) && seg!(sh.beams, x + 0.45f0sp, g.barbot, x + 0.45f0sp, g.bartop)   # final bar line
                draw_bar!(sh, p, spb, q, stepx, pads, hw, st, g, rim, shime, sync, score ? calls_on(p, staves, k) : Tuple{Int,String}[]; counted)
            end
        end
        xend = r == length(rows) ? x + 0.45f0sp : x      # the last row ends with the final bar line
        seg!(sh.barlines, left, geos[end].barbot, left, geos[1].bartop)       # joins the staves of a score
        for g in geos, k in 0:round(Int, (g.ytop - g.ybot) / sp)
            seg!(sh.staff, left, g.ybot + k * sp, xend, g.ybot + k * sp)
        end
    end
    sh.height[] = titleh + length(rows) * rowh + 2sp
    return sh
end

# Notes, rests, beams and signs of one bar.
function draw_bar!(sh::Sheet, p::Pattern, spb::Int, q::Int, stepx, pads, hw, st::StaffDef, g::StaffGeo, rim::Symbol, shime::Symbol, sync::Symbol,
                   calls = Tuple{Int,String}[]; counted::Bool = true)
    sp = sh.sp
    ypos(pos) = g.y0 + pos * sp / 2
    ybeam = g.ybeam; ymid = g.ymid; ytop = g.ytop
    # accents left out: only in drum notation, in a score the shime is no hi-hat
    quiet = st.lines == 5 ? Tuple(ts for ts in TIMEKEEPERS if beat_accents(p, ts, spb)) : ()
    mine(t) = st.heads[t][2] !== :none
    nbeats = cld(p.steps, spb)
    onsets = [Int[] for _ in 1:nbeats]
    for s in 1:p.steps
        any(t -> mine(t) && p.grid[t, s] > 0, 1:NTRACKS) || continue
        b = (s - 1) ÷ spb + 1; u = 2 * ((s - 1) % spb)
        push!(onsets[b], u)
        any(t -> mine(t) && p.grid[t, s] > 0 && p.orn[t, s] == ORN_DOUBLE, 1:NTRACKS) && push!(onsets[b], u + 1)
    end
    # x of the note at half step `h` of the bar (odd: the second stroke of a double stroke)
    function xat(h)
        s = h ÷ 2 + 1
        left = stepx[s] + pads[s] * sp
        isodd(h) && (left += (stepx[s+1] - left) / 2)
        return left + hw / 2 + 0.15f0sp
    end
    for (h, str) in calls                                  # over a stroke above its syllable
        label!(sh, :call, xat(h), ytop + (plays_at(st, p, h ÷ 2 + 1) ? 5.5f0sp : 4.0f0sp), str)
    end
    if all(isempty, onsets)                                # empty bar: whole rest, hanging from the 4th line
        xm = (stepx[1] + stepx[end]) / 2
        yr = ypos(st.lines == 5 ? 6 : 4) - 0.25f0sp
        seg!(sh.beams, xm - 0.6f0sp, yr, xm + 0.6f0sp, yr)
        return
    end
    if has_syllables(st)
        for (h, str) in kuchi_shoga(p, st, spb; rim, shime, sync, counted)
            any(c -> c[1] == h, calls) && !plays_at(st, p, h ÷ 2 + 1) && continue       # a call instead of a counted su
            label!(sh, :syll, xat(h), ytop + 4.0f0sp, str)
        end
    end
    b = 1
    while b <= nbeats
        first_step = (b - 1) * spb + 1
        n = 2 * (min(b * spb, p.steps) - first_step + 1)   # length of the beat in half steps
        # two empty beats from an odd beat on: half rest, sitting on the middle line
        if isempty(onsets[b]) && isodd(b) && b < nbeats && isempty(onsets[b+1]) && n == q && b * spb + spb <= p.steps
            xr = stepx[first_step] + hw / 2 + 0.15f0sp
            seg!(sh.beams, xr - 0.6f0sp, ymid + 0.25f0sp, xr + 0.6f0sp, ymid + 0.25f0sp)
            b += 2
            continue
        end
        figs = beat_figures(onsets[b], n, q)
        beamed = Tuple{Float32,Int,Bool}[]                 # stem x, beams, dotted: the notes of the beat
        tuplet = false; fine = false; xs = Float32[]
        for f in figs
            s = first_step + f.at ÷ 2
            xc = xat(2 * (first_step - 1) + f.at)
            tuplet |= f.value.tuplet
            fine |= f.value.tuplet && f.value.len < q ÷ 3  # shorter than a triplet 8th: sextuplet
            f.value.tuplet && push!(xs, xc)
            if f.rest
                rest!(sh, xc, ymid, f.value.beams)
                continue
            end
            xstem = xc - hw / 2
            second = isodd(f.at)                           # second stroke of a double stroke
            accent = false; nconds = 0
            tracks, asides = chord(p, s; second, heads = st.heads)
            top = st.heads[tracks[end]][1]
            for (t, aside) in zip(tracks, asides)
                pos, shape = st.heads[t]
                lv = p.grid[t, s]; o = p.orn[t, s]
                xh = aside ? xc - hw : xc
                y = ypos(pos)
                if shape === :dot
                    push!(sh.heads, Point2f(xh, y))
                elseif shape === :diamond
                    push!(sh.diamonds, Point2f(xh, y))
                else
                    v = shape === :xbold ? sh.xbold : sh.xheads
                    h = shape === :xbold ? 0.52f0sp : 0.44f0sp
                    seg!(v, xh - h, y - h, xh + h, y + h); seg!(v, xh - h, y + h, xh + h, y - h)
                    shape === :ox && push!(sh.rings, Point2f(xh, y))
                end
                st.lines == 5 && pos >= 10 && seg!(sh.staff, xh - 0.95f0sp, ypos(10), xh + 0.95f0sp, ypos(10))
                if lv == 1                                 # ghost note
                    label!(sh, :paren, xh - 0.92f0 * hw, y, "(")
                    label!(sh, :paren, xh + 0.92f0 * hw, y, ")")
                end
                f.value.dotted && !aside && push!(sh.dots, Point2f(xc + 0.95f0 * hw, y + (iseven(pos) ? sp / 4 : 0)))
                accent |= lv == 3 && !any(ts -> t in ts, quiet)
                second && continue
                if o == ORN_FLAM || o == ORN_DRAG          # small notes before the note, stem up with a slash
                    for k in 1:(o == ORN_DRAG ? 2 : 1)
                        xg = xh - hw * (0.45f0 + 0.72f0 * k)
                        push!(sh.graces, Point2f(xg, y))
                        seg!(sh.stems, xg + 0.36f0sp, y, xg + 0.36f0sp, y + 1.9f0sp)
                        k == 1 && seg!(sh.strokes, xg - 0.15f0sp, y + 0.7f0sp, xg + 0.85f0sp, y + 1.5f0sp)
                    end
                elseif o == ORN_BUZZ
                    label!(sh, :buzz, xstem, (ybeam + min(y, ypos(0))) / 2 + 0.3f0sp, "z")
                end
                c = p.cond[t, s]
                if c > 0                                   # several conditions of one step: below each other
                    label!(sh, :cond, xc, ybeam - (1.0f0 + 0.95f0 * nconds) * sp, cond_string(c))
                    nconds += 1
                end
            end
            seg!(sh.stems, xstem, ybeam, xstem, ypos(top))
            if accent
                ya = ytop + 2.6f0sp
                seg!(sh.strokes, xc - 0.55f0sp, ya + 0.36f0sp, xc + 0.55f0sp, ya)
                seg!(sh.strokes, xc - 0.55f0sp, ya - 0.36f0sp, xc + 0.55f0sp, ya)
            end
            push!(beamed, (xstem, f.value.beams, f.value.dotted))
        end
        beam_group!(sh, beamed, ybeam)
        if tuplet && !isempty(xs)
            label!(sh, :tuplet, (minimum(xs) + maximum(xs)) / 2 - hw / 2, ybeam - 0.95f0sp, fine ? "6" : "3")
        end
        b += 1
    end
    return
end

# Beams of the notes of one beat (`(stem x, beams, dotted)` each): notes of an 8th and shorter
# are joined, a single one gets flags. Notes with fewer beams than a neighbour get a short beam.
function beam_group!(sh::Sheet, notes, ybeam)
    sp = sh.sp
    idx = [i for i in eachindex(notes) if notes[i][2] > 0]
    isempty(idx) && return
    if length(idx) == 1
        x, nb, _ = notes[idx[1]]
        for k in 0:nb-1
            seg!(sh.flags, x, ybeam + 0.6f0sp * k, x + 0.8f0sp, ybeam + 0.6f0sp * k + 0.95f0sp)
        end
        return
    end
    seg!(sh.beams, notes[idx[1]][1], ybeam, notes[idx[end]][1], ybeam)
    for level in 2:maximum(notes[i][2] for i in idx)
        y = ybeam + 0.72f0sp * (level - 1)
        k = 1
        while k <= length(idx)
            if notes[idx[k]][2] < level
                k += 1
                continue
            end
            j = k
            while j < length(idx) && notes[idx[j+1]][2] >= level
                j += 1
            end
            x1 = notes[idx[k]][1]; x2 = notes[idx[j]][1]
            if j == k                                      # short beam: towards the note it belongs to
                left = k == length(idx) || k > 1 && notes[idx[k-1]][3]
                x2 = left ? x1 - 0.8f0sp : x1 + 0.8f0sp
            end
            seg!(sh.beams, x1, y, x2, y)
            k = j + 1
        end
    end
    return
end

"""
    song_seq(chain, countin, from) -> (seq, loop_from)

Bars for playing a song from chain position `from` (see the field `seq` of the engine): the
count-in, the chain from there to its end, and then the whole chain, which is what repeats.
`from = 1` gives the count-in and the chain.
"""
function song_seq(chain::Vector{Int}, countin::Int, from::Int = 1)
    ci = fill(0, countin)
    from = clamp(from, 1, max(1, length(chain)))
    from == 1 && return (vcat(ci, chain), countin + 1)
    head = chain[from:end]
    return (vcat(ci, head, chain), countin + length(head) + 1)
end

"""
    seq_bar(seq, pos, n) -> Int

Chain position (1 to `n`) of entry `pos` of a sequence made by [`song_seq`](@ref) for a chain of
`n` bars; 0 for the count-in and for sequences that are not a song.
"""
function seq_bar(seq::Vector{Int}, pos::Int, n::Int)
    (n > 0 && 1 <= pos <= length(seq) && seq[pos] > 0) || return 0
    ci = something(findfirst(!=(0), seq), 1) - 1
    body = length(seq) - ci
    body == n && return pos - ci
    body > n || return 0
    head = body - n                                        # bars before the repeating chain
    k = pos - ci
    return k <= head ? n - head + k : k - head
end

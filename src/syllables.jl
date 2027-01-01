# Import of taiko pieces typed as syllables (kuchi shoga): "Don doko Don ka" becomes a taiko
# song. The way back, from the strokes to the syllables, is in notation_taiko.jl.

# One syllable, or half of a two-part one: what it plays (:rest = nothing), its length, the left
# hand, a ghost note. Lengths: :half = half a beat, :full = until the next beat, :flex = :full when
# it stands alone and :half inside a word, :long and :short = 2/3 and 1/3 of a beat (swing), :beat = a
# whole beat, wherever it starts.
struct SylAtom
    sound::Symbol
    len::Symbol
    left::Bool
    ghost::Bool
end
SylAtom(sound, len; left = false, ghost = false) = SylAtom(sound, len, left, ghost)

const SYLLABLES = Dict{String,Vector{SylAtom}}(
    # skin
    (s => [SylAtom(:skin, :full)] for s in ("don", "dom", "dun", "ton", "ten"))...,
    (s => [SylAtom(:skin, :full; left = true)] for s in ("kon", "ken", "gon"))...,
    (s => [SylAtom(:skin, :half)] for s in ("do", "te"))...,
    (s => [SylAtom(:skin, :half; left = true)] for s in ("ko", "go", "ro", "ke", "re"))...,
    "tsu" => [SylAtom(:skin, :flex; ghost = true)],
    "zu" => [SylAtom(:skin, :flex; ghost = true)],
    "ku" => [SylAtom(:skin, :half; left = true, ghost = true)],
    "doku" => [SylAtom(:skin, :half), SylAtom(:skin, :half; left = true)],              # another spelling of doko
    # rim
    (s => [SylAtom(:rim, :full)] for s in ("tak", "tat", "kat", "katsu"))...,
    "ka" => [SylAtom(:rim, :flex)],
    "ta" => [SylAtom(:rim, :half)],
    "ra" => [SylAtom(:rim, :half; left = true)],
    # swing: long, short
    (s => [SylAtom(:skin, :long), SylAtom(:skin, :short; left = true)] for s in ("dongo", "dokko", "tekke"))...,
    "kakka" => [SylAtom(:rim, :long), SylAtom(:rim, :short; left = true)],
    # metal
    "chan" => [SylAtom(:chan, :full)], "cha" => [SylAtom(:chan, :flex)],
    "chi" => [SylAtom(:chi, :flex)], "ki" => [SylAtom(:chi, :half; left = true)], "ri" => [SylAtom(:chi, :half; left = true)],
    "jan" => [SylAtom(:jan, :full)], "ja" => [SylAtom(:jan, :flex)],
    "shan" => [SylAtom(:shan, :full)], "sha" => [SylAtom(:shan, :flex)],
    # rests that are spoken
    "su" => [SylAtom(:rest, :flex)], "un" => [SylAtom(:rest, :half)],
    (s => [SylAtom(:rest, :full)] for s in ("hup", "yo", "yoi", "ho", "ha", "hai", "sei", "da"))...,
    "sore" => [SylAtom(:rest, :full), SylAtom(:rest, :full)], "iya" => [SylAtom(:rest, :full), SylAtom(:rest, :full)],
)
const SYL_MAXLEN = maximum(length, keys(SYLLABLES))

# "yo ka ta" (also jo ga da): short, long, short on the skin, two beats together. A "yo" of its own is a call.
const YOKATA = (SylAtom(:skin, :half), SylAtom(:skin, :beat; left = true), SylAtom(:skin, :half; left = true))

"Drum of a typed label (`Shime`, `Chu-Daiko`, `Nagado`, `O`), `\"Arms\"` for the line of the arms, `\"\"` if there is none of that name."
function syllable_drum(label::AbstractString)
    s = replace(plain_vowels(label), r"[^\p{L}]" => "")
    s = replace(s, r"(daiko|taiko)$" => "")
    s in ("", "chu", "nagado", "miya", "normale", "mittlere") && return "Chu"
    s in ("o", "oo", "gross", "große", "grosse") && return "ODaiko"      # i18n-ok: names people type
    s in ("ko", "klein", "kleine") && return "Ko"
    s == "shime" && return "Shime"
    s in ("kane", "atarigane") && return "Kane"
    s in ("chappa", "chappas") && return "Chappa"
    s in ("arme", "arm", "arms") && return "Arms"
    return s == "suzu" ? "Suzu" : ""
end

plain_vowels(s::AbstractString) = replace(lowercase(s), 'ō' => 'o', 'ū' => 'u')

"Track of a sound on `drum`: the metal syllables name their instrument themselves."
function syllable_track(drum::String, sound::Symbol)
    metal = get(Dict(:chan => "Kane", :chi => "KaneChi", :jan => "Chappa", :shan => "Suzu"), sound, "")
    metal == "" || return track_index(metal)
    sound === :rim && drum == "Kane" && return track_index("KaneChi")
    return track_index(sound === :rim && !(drum in ("Chappa", "Suzu")) ? drum * "Ka" : drum)
end

"""
Splits a word into known syllables, as a list of (letters, atoms); where several ways are open, the
longest syllable first (`dondoko` = don, do, ko). `nothing` if the word does not come out even.
"""
function split_syllables(word::Vector{Char})
    n = length(word)
    low = collect(plain_vowels(String(word)))
    length(low) == n || return nothing
    take = zeros(Int, n + 1)                               # length of the syllable at each letter, 0 = no way to the end
    take[n+1] = 1
    for i in n:-1:1
        k = findlast(k -> take[i+k] > 0 && haskey(SYLLABLES, String(low[i:i+k-1])), 1:min(n - i + 1, SYL_MAXLEN))
        take[i] = something(k, 0)
    end
    out = Tuple{Vector{Char},Vector{SylAtom}}[]
    i = 1
    while i <= n
        take[i] == 0 && return nothing
        push!(out, (word[i:i+take[i]-1], SYLLABLES[String(low[i:i+take[i]-1])]))
        i += take[i]
    end
    return out
end

# A token of a line: a syllable with its accent, a call, an arm (:arm), or a sign (:open and :close for the
# parentheses, :bar, :from and :to for the repeat signs, :times, :unknown).
struct SylToken
    kind::Symbol
    atom::SylAtom
    accent::Bool
    word::String
    n::Int
end
SylToken(kind::Symbol; atom = SylAtom(:rest, :full), accent = false, word = "", n = 0) = SylToken(kind, atom, accent, word, n)

const SYL_TOKEN = r"""
    ["„“”«»](?<call>[^"„“”«»]*)["„“”«»]
  | (?:[x×*]\s?(?<n1>\d{1,3})|(?<n2>\d{1,3})\s?[x×*])(?!\s?[\p{L}\d])
  | (?<both>:\|+:) | (?<from>\|+:) | (?<to>:\|+) | (?<bar>\|+)
  | (?<paren>[()])
  | (?<sign>[<>]?)(?<yokata>[yj]o[\s-]*[kg]a[\s-]*[td]a)(?!-?\p{L})
  | (?<acc>[<>]?)(?<word>\p{L}+(?:-\p{L}+)*)(?<acc2>>?)
  | (?<rest>[-–—_⊔.])
  | (?<other>\d+|[^\s,;])"""xi

"The tokens of a line; in the line of the arms (`arms = true`) the words are R and L."
function syllable_tokens(line::AbstractString; arms::Bool = false)
    out = SylToken[]
    for m in eachmatch(SYL_TOKEN, line)
        if m[:call] !== nothing
            push!(out, SylToken(:call; word = strip(m[:call])))
        elseif m[:n1] !== nothing || m[:n2] !== nothing
            push!(out, SylToken(:times; n = parse(Int, something(m[:n1], m[:n2])), word = m.match))
        elseif m[:both] !== nothing
            push!(out, SylToken(:to; n = 2), SylToken(:from))
        elseif m[:from] !== nothing
            push!(out, SylToken(:from))
        elseif m[:to] !== nothing
            push!(out, SylToken(:to; n = 2))
        elseif m[:bar] !== nothing
            push!(out, SylToken(:bar))
        elseif m[:paren] !== nothing
            push!(out, SylToken(m[:paren] == "(" ? :open : :close))
        elseif m[:rest] !== nothing
            push!(out, SylToken(:syl; atom = SylAtom(:rest, m[:rest] == "." ? :half : :full)))
        elseif m[:yokata] !== nothing && !arms
            letters = filter(isletter, m[:yokata])
            for (i, a) in enumerate(YOKATA)
                accent = all(isuppercase, letters[2i-1:2i]) || (i == 1 && m[:sign] == ">")
                push!(out, SylToken(:syl; atom = SylAtom(a.sound, a.len, a.left, m[:sign] == "<"), accent))
            end
        elseif m[:word] !== nothing && arms
            push!(out, SylToken(m[:word] in ("R", "L", "r", "l") ? :arm : :unknown; word = m[:word]))
        elseif m[:word] !== nothing
            if is_sticks(m[:word])          # the sticks: heard and written like a call
                push!(out, SylToken(:call; word = titlecase(m[:word])))
                continue
            end
            word = collect(replace(m[:word], "-" => ""))
            syls = split_syllables(word)
            if syls === nothing
                push!(out, SylToken(:unknown; word = m[:word]))
                continue
            end
            alone = sum(s -> length(s[2]), syls) == 1
            for (i, (letters, atoms)) in enumerate(syls)
                # capitals are an accent: the whole syllable (DON, doKON) or its first letter inside a word (doKon)
                accent = all(isuppercase, letters) || (i > 1 && isuppercase(letters[1]) && islowercase(word[1])) ||
                         (i == 1 && m[:acc] == ">") || (i == length(syls) && m[:acc2] != "")
                for a in atoms
                    len = a.len === :flex && !alone ? :half : a.len
                    push!(out, SylToken(:syl; atom = SylAtom(a.sound, len, a.left, a.ghost || m[:acc] == "<"), accent))
                end
            end
        else
            push!(out, SylToken(:unknown; word = m[:other]))
        end
    end
    # x2 belongs to the repeat sign before it; at the end of a line without one it repeats the line
    for k in length(out):-1:2
        out[k].kind === :times && out[k-1].kind === :to || continue
        out[k-1] = SylToken(:to; n = out[k].n)
        deleteat!(out, k)
    end
    if length(out) > 1 && out[end].kind === :times && out[end].n > 0
        n = pop!(out).n
        pushfirst!(out, SylToken(:from)); push!(out, SylToken(:to; n))
    end
    return out
end

const SYL_MAXBARS = 1000         # bars of one drum in a section: stops nested repeats that got out of hand

# A stroke or a call in a bar: position in beats
struct SylEvent
    pos::Rational{Int}
    sound::Symbol                # :call for a call, :arm for an arm
    level::UInt8
    left::Bool
    word::String
end

# "ka ra", "tsu ku", "su ko": the first one is only half a beat, though it stands alone
is_half(toks, i) = toks[i].kind === :syl && (toks[i].atom.len === :half ||
    toks[i].atom.len === :flex && i < length(toks) && toks[i+1].kind === :syl && toks[i+1].atom.left && toks[i+1].atom.len === :half)

# "do don do don" is short, long, short, long: a stroke off the beat that would last until the next
# beat takes a whole one if a single half beat and then a long syllable follow (not in "kodon doko don").
function syncopated(toks, i, unit)
    u = unit; s = 0 // 1
    for j in i+1:length(toks)
        k = toks[j].kind
        k === :open ? (u /= 2) : k === :close ? (u = min(1 // 1, 2u)) : is_half(toks, j) ? (s += u / 2) : break
    end
    return s == unit / 2
end

"Reads lines of tokens as bars of `len` beats; `note` takes the messages, with the line number in front."
function syllable_bars(lines, len::Rational{Int}, note)
    bars = Vector{SylEvent}[]
    ev = SylEvent[]; pos = 0 // 1; unit = 1 // 1
    starts = Int[]; full = 0                               # full = bars filled since the last bar line
    close_bar!() = (push!(bars, ev); ev = SylEvent[])
    function bar_line!(k, toks)
        pos > 0 && full > 0 && any(t -> t.kind === :bar, toks) &&
            note(L("Zeile {1}: Zwischen zwei Taktstrichen stehen mehr als {2} Schläge", k, isinteger(len) ? Int(len) : Float64(len)))
        pos > 0 && close_bar!()
        pos = 0 // 1; full = 0
    end
    for (k, toks) in lines
        any(t -> t.kind in (:syl, :call, :arm), toks) || filter!(t -> t.kind !== :unknown, toks)     # a line of plain text
        for (i, t) in enumerate(toks)
            if t.kind in (:syl, :call, :arm, :unknown)           # an unknown word is a rest, so that the bar stays in place
                a = t.atom
                t.kind === :unknown && !isletter(t.word[1]) && continue
                if t.kind in (:call, :arm)
                    push!(ev, SylEvent(pos, t.kind, 0x00, false, uppercasefirst(t.word)))
                elseif t.kind === :syl && a.sound !== :rest
                    push!(ev, SylEvent(pos, a.sound, t.accent ? 0x03 : a.ghost ? 0x01 : 0x02, a.left, ""))
                end
                pos += is_half(toks, i) ? unit / 2 : t.kind === :syl && a.len === :beat ? unit : a.len === :long ? 2unit / 3 : a.len === :short ? unit / 3 :
                       t.kind === :syl && a.sound !== :rest && !isinteger(pos / unit) && syncopated(toks, i, unit) ? unit :
                       min((fld(pos, unit) + 1) * unit, len) - pos                           # until the next beat
                if pos >= len
                    close_bar!(); pos -= len; full += 1
                end
            elseif t.kind === :open
                unit /= 2
            elseif t.kind === :close
                unit = min(1 // 1, 2unit)
            elseif t.kind === :from
                bar_line!(k, toks); push!(starts, length(bars))
            elseif t.kind === :to
                bar_line!(k, toks)
                a = isempty(starts) ? 0 : pop!(starts)
                part = bars[a+1:end]
                length(bars) + length(part) * (t.n - 1) > SYL_MAXBARS && error(L("Zeile {1}: zu viele Wiederholungen", k))
                foreach(_ -> append!(bars, part), 2:t.n)
                t.n == 0 && resize!(bars, a)
            elseif t.kind === :bar
                bar_line!(k, toks)
            end
        end
        bar_line!(k, toks); unit = 1 // 1
    end
    return bars
end

"The pattern for `p` in `pats`: an equal one that is there already, else `p` is added."
function pattern_id!(pats::Vector{Pattern}, p::Pattern)
    id = findfirst(q -> q.steps == p.steps && q.grid == p.grid && q.orn == p.orn && q.bpm == p.bpm &&
                        q.calls == p.calls && q.arms == p.arms, pats)
    id === nothing || return id
    push!(pats, p)
    return length(pats)
end

"Text of a file as people save it: UTF-8, UTF-16 or the old Windows encoding."
function text_file(path::AbstractString)
    bytes = read(path)
    txt = decode_xml(bytes)
    return isvalid(txt) ? txt : String(Char.(bytes))
end

# The piece as sections: per section its tempo, the bar length in beats and the lines per drum.
# Returns also the headers and the labels that are no drum, with the drums that play the line.
function syllable_sections(text::AbstractString)
    head = Dict{String,String}(); odd = Tuple{String,Vector{String}}[]
    sections = @NamedTuple{bpm::Float64, len::Rational{Int}, runs::Vector{Pair{Vector{String},Vector{Tuple{Int,Vector{SylToken}}}}}}[]
    bpm = 100.0; len = 4 // 1; fresh = true
    drums = ["Chu"]; playing = drums                       # of this line; the last ones that are not the arms
    for (k, raw) in enumerate(split(replace(text, "\r\n" => '\n', '\r' => '\n'), '\n'))
        line = strip(first(split(raw, '#'; limit = 2)))
        if isempty(line)
            isempty(strip(raw)) && (fresh = true)          # a comment line does not end the section
            continue
        end
        m = match(r"^([\p{L}\d][^|:\"„“”]*):(?!\|)(.*)$", line)
        if m !== nothing
            key = lowercase(strip(m[1])); val = strip(m[2])
            if key in ("titel", "title", "name", "stück")   # i18n-ok: typed key
                head["name"] = val; continue
            elseif key == "kit"
                head["kit"] = val; continue
            elseif key in ("tempo", "bpm")
                x = match(r"\d+(?:[.,]\d+)?", val)
                x === nothing || (bpm = clamp(parse(Float64, replace(x.match, ',' => '.')), BPM_RANGE...))
                fresh = true; continue
            elseif key in ("takt", "taktart", "time")
                x = match(r"^(\d{1,2})\s*/\s*(\d{1,2})$", val)
                n = x === nothing ? 0 // 1 : parse(Int, x[2]) in (2, 4, 8) ? parse(Int, x[1]) * 4 // parse(Int, x[2]) : 0 // 1
                1 <= n <= 8 || error(L("Taktart „{1}“ wird nicht gelesen (zum Beispiel 4/4 oder 3/4)", val))
                len = n; fresh = true; continue
            end
            names = syllable_drum.(split(key, r"\s*[+&,/]\s*|\s+(?:und|and)\s+"))   # i18n-ok: typed by people
            if "" in names || ("Arms" in names && length(names) > 1)      # a heading such as "Strophe 2:"
                drums = playing
                isempty(val) || push!(odd, (strip(m[1]), drums))
                fresh = true
            else
                drums = unique(names)
                drums == ["Arms"] || (playing = drums)
            end
            line = val
        end
        isempty(line) && continue
        fresh && m === nothing && (drums = playing)
        if fresh || isempty(sections)
            push!(sections, (; bpm, len, runs = Pair{Vector{String},Vector{Tuple{Int,Vector{SylToken}}}}[]))
            fresh = false
        end
        runs = sections[end].runs
        (isempty(runs) || runs[end][1] != drums) && push!(runs, drums => Tuple{Int,Vector{SylToken}}[])
        push!(runs[end][2], (k, syllable_tokens(line; arms = drums == ["Arms"])))
    end
    return sections, head, odd
end

"""
    import_syllables(src; name = "") -> (song, notes)

Reads a taiko piece typed as syllables (kuchi shoga) as a song. `src` is a text file or the text
itself, `notes` lists what was not understood.

    Titel: Übung
    Tempo: 120

    Shime: ||: ten teke ten teke :|| x4
    Chu:   DON ka don ka | don doko kara ka
           don - Kon - | "Hey" doko DON -

A syllable that ends in a consonant (don, kon, tak, ten) lasts until the next beat, one that ends
in a vowel (do, ko, ta, ka) half a beat (`do don do don` is short, long, short, long); `ka`, `tsu`, `chi`, `su` alone last until the next beat.
`-` is a rest until the next beat, `.` one of half a beat, a word in quotation marks a rest with a
call. In parentheses everything is twice as fast, `dongo` is a swung pair. Capitals or `>` are an
accent, `<don` is soft, `klack` the sticks struck together. A bar line and the end of a line fill the bar with rests. `||: :||` repeats, `x3` behind it
three times. Lines of different drums below each other sound together, an empty line starts the next
section; a line without a drum belongs to the drum before it. A line `Arme: R - L -` tells which
arm swings, it is only shown in the score. See `docs/notation.md`.
"""
function import_syllables(src::AbstractString; name::AbstractString = "")
    isfile_ = !occursin('\n', src) && ncodeunits(src) < 4000 && try isfile(src) catch; false end
    sections, head, odd = syllable_sections(isfile_ ? text_file(src) : src)
    drum_name(d) = replace(TAIKO_TRACKS[track_index(d)][2], " chan" => "")
    notes = [L("„{1}“ ist keine Trommel, die Zeile spielt {2}", o, join(drum_name.(ds), " + ")) for (o, ds) in unique(odd)]
    unknown = unique(t.word for s in sections for (_, lines) in s.runs for (_, toks) in lines for t in toks if t.kind in (:unknown, :times))
    isempty(unknown) || push!(notes, L("nicht verstanden: {1}", join(first(unknown, 8), ", ") * (length(unknown) > 8 ? ", …" : "")))

    calls = unique(t.word for s in sections for (_, lines) in s.runs for (_, toks) in lines for t in toks if t.kind === :call)
    for w in calls
        occursin(CALL_WORD, w) || push!(notes, L("Ruf „{1}“ ausgelassen: nur Buchstaben, höchstens 12", w))
    end

    # all bars: length, tempo and the strokes of all drums as (track, stroke)
    bars = @NamedTuple{len::Rational{Int}, bpm::Float64, hits::Vector{Tuple{Int,SylEvent}}}[]
    for s in sections
        parts = Dict{String,Vector{Vector{SylEvent}}}()
        for (drums, lines) in s.runs
            new = syllable_bars(lines, s.len, n -> push!(notes, n))
            at = maximum(length(get(parts, d, ())) for d in drums)               # drums that go on together start together
            for d in drums
                v = get!(parts, d, Vector{SylEvent}[])
                while length(v) < at; push!(v, SylEvent[]); end
                append!(v, new)
            end
        end
        for b in 1:maximum(length, values(parts); init = 0)
            # a call gets the negative track of its drum
            hits = [(e.sound === :arm ? 0 : e.sound === :call ? -track_index(d) : syllable_track(d, e.sound), e) for (d, v) in parts if b <= length(v) for e in v[b]]
            push!(bars, (; len = s.len, bpm = s.bpm, hits))
        end
    end
    any(b -> any(h -> h[1] > 0, b.hits), bars) || error(L("Im Text sind keine Silben (don, doko, taka, tak …)."))

    # the grid: the coarsest one that holds all strokes
    misfits(spb) = sum(count(h -> !isinteger(h[2].pos * spb), b.hits) + !isinteger(b.len * spb) for b in bars)
    cands = (4, 3, 6, 8)
    miss = misfits.(cands)
    spb = cands[argmin(miss)]
    minimum(miss) > 0 && push!(notes, L("{1} Noten passen nicht ins Raster und sind auf den nächsten Schritt gerückt", minimum(miss)))
    chunk = (MAXSTEPS ÷ spb) * spb
    pats = Pattern[]; chain = Int[]
    for b in bars
        steps = ceil(Int, b.len * spb)
        for a in 0:chunk:steps-1                           # a bar longer than a pattern can be: in pieces
            p = Pattern(min(chunk, steps - a))
            b.bpm == bars[1].bpm || (p.bpm = b.bpm)
            left = Tuple{Int,Int}[]; called = Call[]
            for (t, e) in b.hits
                s = clamp(floor(Int, e.pos * spb + 1 // 2) + 1, 1, steps) - a
                1 <= s <= p.steps || continue
                if e.sound === :arm
                    p.arms[s] = e.word
                elseif e.sound === :call
                    occursin(CALL_WORD, e.word) && push!(called, (s, -t, e.word))
                else
                    p.grid[t, s] = max(p.grid[t, s], e.level)
                    e.left && e.sound === :skin && push!(left, (s, t))
                end
            end
            # a call typed on the line of one drum belongs to it, one that several share to none
            for (s, w) in unique((c[1], c[3]) for c in called)
                ts = unique(c[2] for c in called if c[1] == s && c[3] == w)
                add_call!(p, s, w, length(ts) == 1 ? ts[1] : 0)
            end
            # kon and ko where the score would give the stroke to the right hand: the ornament l
            for (s, t) in sort!(left), st in TAIKO_STAVES
                any(x -> x[1] == 2 * (s - 1) && x[2] == t && x[3] in (:don, :ten) && !x[6], taiko_strokes(p, st, spb)) &&
                    (p.orn[t, s] = ORN_LEFT)
            end
            push!(chain, pattern_id!(pats, p))
        end
    end
    length(pats) > MAXPATTERNS &&
        push!(notes, L("{1} verschiedene Takte – im Programm sind nur {2} Patterns bearbeitbar", length(pats), MAXPATTERNS))
    nm = !isempty(name) ? String(name) : !isempty(get(head, "name", "")) ? head["name"] :
         isfile_ ? splitext(basename(src))[1] : "Taiko"
    song = Song(name = nm, bpm = bars[1].bpm, steps_per_beat = spb, patterns = pats, chain = chain, repeats = 1,
                style = "taiko", kit = get(head, "kit", "Taiko"))
    return song, unique(notes)
end

"Is `text` a piece in syllables? At least three strokes, and not more than one unknown word for two of them."
function is_syllables(text::AbstractString)
    (length(text) > 100_000 || !isvalid(text) || occursin(r"^\s*[<{\[]", text)) && return false
    sections, _, _ = try syllable_sections(text) catch; return false end
    toks = [t for s in sections for (_, lines) in s.runs for (_, ts) in lines for t in ts]
    n = count(t -> t.kind === :syl && t.atom.sound !== :rest, toks)
    return n >= 3 && 2 * count(t -> t.kind === :unknown, toks) <= n
end

# MusicXML: reading the drum part of a score as a song, and writing a song as a drum part.
# MusicXML is the exchange format of notation programs (MuseScore, Sibelius, Dorico, Guitar Pro).
# The file is read with a small XML reader of its own (elements, attributes, text), so no XML
# package is needed.

# ---------------------------------------------------------------------------
# XML
# ---------------------------------------------------------------------------

mutable struct XmlNode
    tag::String
    attrs::Dict{String,String}
    children::Vector{XmlNode}
    text::String
end

const XML_ENTITIES = Dict("amp" => "&", "lt" => "<", "gt" => ">", "quot" => "\"", "apos" => "'")

function xml_unescape(s::AbstractString)
    occursin('&', s) || return String(s)
    replace(s, r"&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);" => m -> begin
        e = m[2:end-1]
        startswith(e, "#x") ? string(Char(parse(UInt32, e[3:end]; base = 16))) :
        startswith(e, "#") ? string(Char(parse(UInt32, e[2:end]))) : get(XML_ENTITIES, e, String(m))
    end)
end

xml_escape(s::AbstractString) = replace(s, "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;")

"""
    parse_xml(text) -> XmlNode

Reads an XML document into a tree of [`XmlNode`](@ref)s (tag, attributes, children, text) and
returns the root element. Comments, processing instructions and the DOCTYPE are skipped; there
is no validation.
"""
function parse_xml(text::AbstractString)
    s = String(text)
    n = ncodeunits(s)
    root = nothing
    stack = XmlNode[]
    bad() = error(L("Die Datei ist kein gültiges XML."))
    upto(pat, from) = (r = findnext(pat, s, from); r === nothing ? bad() : r)
    i = 1
    while i <= n
        lt = findnext('<', s, i)
        stop = lt === nothing ? n + 1 : lt
        if stop > i && !isempty(stack)
            t = SubString(s, i, prevind(s, stop))
            all(isspace, t) || (stack[end].text *= xml_unescape(t))
        end
        lt === nothing && break
        rest = SubString(s, lt)
        if startswith(rest, "<!--")
            i = last(upto("-->", lt + 4)) + 1
        elseif startswith(rest, "<![CDATA[")
            r = upto("]]>", lt + 9)
            isempty(stack) || (stack[end].text *= SubString(s, lt + 9, prevind(s, first(r))))
            i = last(r) + 1
        elseif startswith(rest, "<?")
            i = last(upto("?>", lt + 2)) + 1
        elseif startswith(rest, "<!")                      # DOCTYPE, with or without an internal subset
            depth = 0; j = lt + 2
            while j <= n
                c = codeunit(s, j)
                c == UInt8('[') && (depth += 1)
                c == UInt8(']') && (depth -= 1)
                c == UInt8('>') && depth <= 0 && break
                j += 1
            end
            j > n && bad()
            i = j + 1
        elseif startswith(rest, "</")
            isempty(stack) && bad()
            pop!(stack)
            i = upto('>', lt) + 1
        else
            j = lt + 1; quote_ = 0x00                      # the end of the tag, not inside a quoted value
            while j <= n
                c = codeunit(s, j)
                if quote_ != 0x00
                    c == quote_ && (quote_ = 0x00)
                elseif c == UInt8('"') || c == UInt8('\'')
                    quote_ = c
                elseif c == UInt8('>')
                    break
                end
                j += 1
            end
            j > n && bad()
            body = SubString(s, lt + 1, prevind(s, j))
            closed = endswith(body, '/')
            closed && (body = chop(body))
            m = match(r"^\s*([^\s/>]+)", body)
            m === nothing && bad()
            attrs = Dict{String,String}()
            for a in eachmatch(r"([^\s=]+)\s*=\s*(?:\"([^\"]*)\"|'([^']*)')", SubString(body, m.offset + ncodeunits(m.match)))
                attrs[a.captures[1]] = xml_unescape(something(a.captures[2], a.captures[3]))
            end
            node = XmlNode(String(m.captures[1]), attrs, XmlNode[], "")
            isempty(stack) ? (root === nothing && (root = node)) : push!(stack[end].children, node)
            closed || push!(stack, node)
            i = j + 1
        end
    end
    root === nothing && bad()
    return root
end

xml_child(x::XmlNode, tag) = (k = findfirst(c -> c.tag == tag, x.children); k === nothing ? nothing : x.children[k])
xml_child(::Nothing, tag) = nothing
xml_children(x::XmlNode, tag) = (c for c in x.children if c.tag == tag)
xml_text(x::XmlNode, tag, default = "") = (c = xml_child(x, tag); c === nothing ? default : strip(c.text))
xml_text(::Nothing, tag, default = "") = default
xml_int(x, tag, default) = something(tryparse(Int, xml_text(x, tag)), default)
"The first node below `x` on the path of tags, or nothing."
xml_path(x, tags...) = foldl(xml_child, tags; init = x)

"Text of a MusicXML file: plain (`.musicxml`, `.xml`, UTF-8 or UTF-16) or packed (`.mxl`, a ZIP)."
# The member names of an archive from the listing bsdtar prints: one per line, on Windows with
# `\r\n` at the end (with the `\r` left on, no name matched and no .mxl file could be read there).
archive_names(listing::AbstractString) = [String(n) for n in strip.(split(listing, '\n')) if !isempty(n)]

function musicxml_text(path::AbstractString)
    bytes = read(path)
    if length(bytes) >= 2 && bytes[1:2] == b"PK"           # .mxl: the container names the score file
        member(name) = read(pipeline(`$(bsdtar()) -xOf $path $name`; stderr = devnull))
        names = archive_names(read(pipeline(`$(bsdtar()) -tf $path`; stderr = devnull), String))
        root = ""
        if "META-INF/container.xml" in names
            rf = xml_path(parse_xml(decode_xml(member("META-INF/container.xml"))), "rootfiles", "rootfile")
            rf === nothing || (root = get(rf.attrs, "full-path", ""))
        end
        if !(root in names)
            k = findfirst(f -> !startswith(f, "META-INF") && (endswith(lowercase(f), ".musicxml") || endswith(lowercase(f), ".xml")), names)
            k === nothing && error(L("In der .mxl-Datei ist keine Partitur."))
            root = names[k]
        end
        bytes = member(root)
    end
    return decode_xml(bytes)
end

function decode_xml(b::Vector{UInt8})
    length(b) >= 2 && b[1] == 0xff && b[2] == 0xfe && return transcode(String, reinterpret(UInt16, b[3:2*(length(b)÷2)]))
    length(b) >= 2 && b[1] == 0xfe && b[2] == 0xff && return transcode(String, bswap.(reinterpret(UInt16, b[3:2*(length(b)÷2)])))
    length(b) >= 3 && b[1:3] == [0xef, 0xbb, 0xbf] && return String(b[4:end])
    return String(copy(b))
end

# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------

# Staff position of a note in the percussion clef, counted in lines and spaces from the bottom
# line (E4 = 0, as `NOTE_HEADS`).
const XML_STEPS = "CDEFGAB"
xml_staff_pos(step::AbstractString, octave::Int) = octave * 7 + something(findfirst(step, XML_STEPS), 1:1)[1] - 1 - 30
xml_pitch(pos::Int) = (d = pos + 30; (string(XML_STEPS[mod(d, 7)+1]), fld(d, 7)))

# Track of a note without a MIDI number, from its place on the staff and its head (the usual drum key).
const XML_HEADS_X = Dict(-1 => "HHPedal", 5 => "Rim", 8 => "Ride", 9 => "HiHat", 10 => "Crash", 11 => "Crash", 12 => "Crash")
const XML_HEADS_DOT = Dict(0 => "Kick", 1 => "Kick", 2 => "FloorTom", 3 => "FloorTom", 5 => "Snare", 6 => "Tom2", 7 => "Tom", 8 => "Tom")

function xml_track_by_head(pos::Int, head::AbstractString)
    head == "circle-x" && pos >= 8 && return track_index("HHOpen")
    head == "diamond" && pos >= 8 && return track_index("RideBell")
    id = get(head in ("x", "cross", "circle-x", "diamond", "triangle") ? XML_HEADS_X : XML_HEADS_DOT, pos, nothing)
    return id === nothing ? nothing : track_index(id)
end

"One hit of a bar: `pos` in quarter notes from the start of the bar; `len` its written length (for rolls)."
struct XmlHit
    pos::Rational{Int}
    track::Int
    level::UInt8
    orn::UInt8
    len::Rational{Int}
end

mutable struct XmlBar
    len::Rational{Int}           # quarter notes
    compound::Bool               # 6/8, 9/8, 12/8: the beat is a dotted quarter
    qpm::Float64                 # quarter notes per minute, 0 = as before
    hits::Vector{XmlHit}
    forward::Bool                # repeat sign at the start
    times::Int                   # repeat sign at the end: how often the section is played, 0 = none
    volta::Vector{Int}           # numbers of the ending this bar belongs to
    segno::Bool; coda::Bool; dacapo::Bool; dalsegno::Bool; tocoda::Bool; fine::Bool
end
XmlBar() = XmlBar(4, false, 0.0, XmlHit[], false, 0, Int[], false, false, false, false, false, false)

const XML_BEAT_UNITS = Dict("whole" => 4 // 1, "half" => 2 // 1, "quarter" => 1 // 1, "eighth" => 1 // 2, "16th" => 1 // 4)

"""
    musicxml_bars(root) -> (bars, title, notes)

The bars of the drum part of a MusicXML score (`score-partwise`), not yet on a grid.
"""
function musicxml_bars(root::XmlNode)
    root.tag == "score-partwise" ||
        error(root.tag == "score-timewise" ? L("MusicXML in der Form „score-timewise“ wird nicht gelesen.") : L("Die Datei ist kein MusicXML."))
    notes = String[]
    notemap = midi_note_map(Dict{String,Any}())
    # instruments of each part: id -> (number in the file, name)
    inst = Dict{String,Tuple{Int,String}}()
    pl = xml_child(root, "part-list")
    if pl !== nothing
        for sp in xml_children(pl, "score-part")
            for si in xml_children(sp, "score-instrument")
                inst[get(si.attrs, "id", "")] = (-1, String(xml_text(si, "instrument-name")))
            end
            for mi in xml_children(sp, "midi-instrument")
                id = get(mi.attrs, "id", "")
                u = tryparse(Int, xml_text(mi, "midi-unpitched"))
                u === nothing || (inst[id] = (u, get(inst, id, (-1, ""))[2]))
            end
        end
    end
    named(nm) = (id = isempty(nm) ? nothing : djson_track(nm, 0); id === nothing ? nothing : track_index(id))
    # MusicXML counts the drum numbers from 1 (37 = MIDI note 36, the kick), but some programs write
    # the MIDI note itself. The names of the instruments tell which: the reading that agrees with
    # more of them is taken, the standard one if they do not decide.
    agree(off) = count(((u, nm),) -> u >= 0 && named(nm) !== nothing && get(notemap, u - off, nothing) == named(nm), values(inst))
    offset = agree(0) > agree(1) ? 0 : 1
    parts = collect(xml_children(root, "part"))
    isempty(parts) && error(L("Die Datei enthält keine Stimme."))
    drumnotes(p) = count(nt -> xml_child(nt, "unpitched") !== nothing, (nt for m in xml_children(p, "measure") for nt in xml_children(m, "note")))
    counts = drumnotes.(parts)
    k = argmax(counts)
    if counts[k] == 0                                      # no drum notes: a part in the percussion clef, with rests only
        percussion(p) = any(m -> xml_text(xml_path(m, "attributes", "clef"), "sign") == "percussion", xml_children(p, "measure"))
        k = something(findfirst(percussion, parts), 0)
        k == 0 && error(L("Die Datei enthält keine Schlagzeugstimme."))
    end
    part = parts[k]
    length(parts) > 1 && push!(notes, L("{1} Stimmen, die Schlagzeugstimme ist gelesen", length(parts)))

    bars = XmlBar[]
    divisions = 1; beats = 4; beat_type = 4
    unknown = Dict{String,Int}()
    volta = Int[]                                          # ending that is open
    repeat_of = 0                                          # > 0: bars repeat the bars that far back
    midtempo = false; overfull = 0
    for m in xml_children(part, "measure")
        bar = XmlBar()
        cursor = 0 // 1; onset = 0 // 1; extent = 0 // 1
        graces = Tuple{Int,Int}[]                          # (track, index of the grace note) before the next note
        pending = Dict{Rational{Int},Vector{Int}}()        # onset -> tracks of its grace notes
        function sound!(snd::XmlNode)
            t = tryparse(Float64, get(snd.attrs, "tempo", ""))
            if t !== nothing && t > 0
                cursor == 0 && bar.qpm == 0 ? (bar.qpm = t) : (midtempo = true)
            end
            haskey(snd.attrs, "segno") && (bar.segno = true)
            haskey(snd.attrs, "coda") && (bar.coda = true)
            get(snd.attrs, "dacapo", "") == "yes" && (bar.dacapo = true)
            haskey(snd.attrs, "dalsegno") && (bar.dalsegno = true)
            haskey(snd.attrs, "tocoda") && (bar.tocoda = true)
            haskey(snd.attrs, "fine") && (bar.fine = true)
        end
        for el in m.children
            if el.tag == "attributes"
                divisions = xml_int(el, "divisions", divisions)
                tm = xml_child(el, "time")
                if tm !== nothing
                    beats = sum(something(tryparse(Int, strip(x)), 0) for x in split(xml_text(tm, "beats", "4"), '+'))
                    beat_type = xml_int(tm, "beat-type", 4)
                    beats > 0 && beat_type > 0 || (beats = 4; beat_type = 4)
                end
                mr = xml_path(el, "measure-style", "measure-repeat")
                mr === nothing || (repeat_of = get(mr.attrs, "type", "") == "start" ? something(tryparse(Int, strip(mr.text)), 1) : 0)
            elseif el.tag == "backup"
                cursor -= xml_int(el, "duration", 0) // divisions
            elseif el.tag == "forward"
                cursor += xml_int(el, "duration", 0) // divisions
                extent = max(extent, cursor)
            elseif el.tag == "sound"
                sound!(el)
            elseif el.tag == "direction"
                snd = xml_child(el, "sound")
                snd === nothing || sound!(snd)
                if snd === nothing || !haskey(snd.attrs, "tempo")          # only a metronome mark
                    for dt in xml_children(el, "direction-type")
                        mt = xml_child(dt, "metronome")
                        pm = mt === nothing ? nothing : tryparse(Float64, replace(xml_text(mt, "per-minute"), r"[^0-9.]" => ""))
                        (pm === nothing || pm <= 0) && continue
                        unit = get(XML_BEAT_UNITS, xml_text(mt, "beat-unit", "quarter"), 1 // 1)
                        xml_child(mt, "beat-unit-dot") === nothing || (unit *= 3 // 2)
                        cursor == 0 && bar.qpm == 0 ? (bar.qpm = pm * Float64(unit)) : (midtempo = true)
                    end
                end
            elseif el.tag == "barline"
                rp = xml_child(el, "repeat")
                if rp !== nothing
                    if get(rp.attrs, "direction", "") == "forward"
                        bar.forward = true
                    else
                        bar.times = max(2, something(tryparse(Int, get(rp.attrs, "times", "")), 2))
                    end
                end
                en = xml_child(el, "ending")
                if en !== nothing
                    if get(en.attrs, "type", "") == "start"
                        volta = [n for n in (tryparse(Int, strip(x)) for x in split(get(en.attrs, "number", "1"), r"[,\s]+")) if n !== nothing]
                        bar.volta = copy(volta)
                    else                                   # stop, discontinue: this bar is the last one of the ending
                        isempty(bar.volta) && (bar.volta = copy(volta))
                        volta = Int[]
                    end
                end
            elseif el.tag == "note"
                xml_child(el, "cue") === nothing || continue
                dur = xml_int(el, "duration", 0) // divisions
                grace = xml_child(el, "grace") !== nothing
                chorded = xml_child(el, "chord") !== nothing
                if !grace
                    chorded || (onset = cursor; cursor += dur; extent = max(extent, cursor))
                end
                xml_child(el, "rest") === nothing || continue
                any(t -> get(t.attrs, "type", "") == "stop", xml_children(el, "tie")) && continue   # the held part of a tie
                # which drum
                up = xml_child(el, "unpitched")
                head = xml_text(el, "notehead", "normal")
                ins = xml_child(el, "instrument")
                track = nothing; what = ""
                if ins !== nothing && haskey(inst, get(ins.attrs, "id", ""))
                    u, nm = inst[ins.attrs["id"]]
                    track = u >= 0 ? get(notemap, u - offset, nothing) : nothing
                    u < 0 && (track = named(nm))                       # no number in the file: by its name
                    what = isempty(nm) ? L("MIDI-Note {1}", u - offset) : nm
                elseif up !== nothing
                    pos = xml_staff_pos(xml_text(up, "display-step", "C"), xml_int(up, "display-octave", 5))
                    track = xml_track_by_head(pos, head)
                    what = string(xml_text(up, "display-step", "C"), xml_int(up, "display-octave", 5), head == "normal" ? "" : " ($head)")
                else                                       # drums written as pitched notes
                    pt = xml_child(el, "pitch")
                    st = xml_text(pt, "step", "C"); oc = xml_int(pt, "octave", 4)
                    midi = (oc + 1) * 12 + (0, 2, 4, 5, 7, 9, 11)[something(findfirst(st, XML_STEPS), 1:1)[1]] + xml_int(pt, "alter", 0)
                    # low notes are MIDI drum numbers (36 = kick), notes on the staff are places in the drum key
                    track = pt === nothing ? nothing : midi < 60 ? get(notemap, midi, nothing) : xml_track_by_head(xml_staff_pos(st, oc), head)
                    what = pt === nothing ? L("Note mit Tonhöhe") : string(st, oc, head == "normal" ? "" : " ($head)")
                end
                if track === nothing
                    unknown[what] = get(unknown, what, 0) + 1
                    continue
                end
                if grace
                    push!(graces, (track, length(graces) + 1))
                    continue
                end
                if !isempty(graces)                        # the small notes before this note
                    append!(get!(pending, onset, Int[]), first.(graces)); empty!(graces)
                end
                nh = xml_child(el, "notehead")
                nt = xml_child(el, "notations")
                art = xml_child(nt, "articulations")
                level = nh !== nothing && get(nh.attrs, "parentheses", "") == "yes" ? 0x01 :
                        art !== nothing && (xml_child(art, "accent") !== nothing || xml_child(art, "strong-accent") !== nothing) ? 0x03 : 0x02
                tr = xml_path(nt, "ornaments", "tremolo")
                if tr === nothing
                    push!(bar.hits, XmlHit(onset, track, level, 0x00, dur))
                elseif get(tr.attrs, "type", "single") == "unmeasured"        # the z on the stem: one pressed stroke
                    push!(bar.hits, XmlHit(onset, track, level, ORN_BUZZ, 0 // 1))
                else
                    marks = something(tryparse(Int, strip(tr.text)), 3)
                    if marks >= 3                          # a roll over the length of the note
                        push!(bar.hits, XmlHit(onset, track, level, ORN_BUZZ, dur))
                    else                                   # one slash: 8ths, two: 16ths
                        step = 1 // 2^marks
                        for k in 0:max(1, Int(cld(dur, step)))-1
                            push!(bar.hits, XmlHit(onset + k * step, track, level, 0x00, step))
                        end
                    end
                end
            end
        end
        # flam and drag: on the hit of the same drum at that place, else on the first one there
        for (at, tracks) in pending
            for t in unique(tracks)
                k = something(findfirst(h -> h.pos == at && h.track == t, bar.hits), findfirst(h -> h.pos == at, bar.hits), 0)
                k == 0 && continue
                h = bar.hits[k]
                h.orn == 0 && (bar.hits[k] = XmlHit(h.pos, h.track, h.level, count(==(t), tracks) >= 2 ? ORN_DRAG : ORN_FLAM, h.len))
            end
        end
        bar.len = beats * 4 // beat_type
        bar.compound = beat_type == 8 && beats >= 6 && beats % 3 == 0
        extent > bar.len && (overfull += 1)
        (get(m.attrs, "implicit", "") == "yes" && extent > 0 || extent > bar.len) && (bar.len = extent)   # pickup, or more than the signature says
        if repeat_of > 0 && isempty(bar.hits) && length(bars) >= repeat_of    # the sign "repeat the bar before"
            bar.hits = copy(bars[end-repeat_of+1].hits)
        end
        isempty(bar.volta) && !isempty(volta) && (bar.volta = copy(volta))
        push!(bars, bar)
    end
    isempty(bars) && error(L("Die Schlagzeugstimme hat keine Takte."))
    for (what, k) in sort!(collect(unknown); by = last, rev = true)
        push!(notes, L("{1}× „{2}“ ohne passende Spur übersprungen", k, what))
    end
    midtempo && push!(notes, L("Tempowechsel mitten im Takt nicht übernommen"))
    overfull > 0 && push!(notes, L("{1} Takte enthalten mehr, als ihre Taktart fasst, und sind entsprechend länger", overfull))
    offset == 0 && push!(notes, L("Instrumentennummern als MIDI-Noten gelesen (die Datei zählt nicht ab 1)"))
    title = xml_text(xml_child(root, "work"), "work-title")
    isempty(title) && (title = xml_text(root, "movement-title"))
    return bars, String(title), notes
end

"""
    musicxml_order(bars) -> Vector{Int}

The order in which the bars are played: repeat signs, endings, D.C., D.S., Fine and Coda are
followed (after a D.C. or D.S. the repeats are played once, with their last ending).
"""
function musicxml_order(bars::Vector{XmlBar}; limit::Int = 4000)
    n = length(bars)
    # the highest ending number of each group of endings
    last_volta = zeros(Int, n)
    i = 1
    while i <= n
        if isempty(bars[i].volta)
            i += 1
            continue
        end
        j = i
        while j < n && !isempty(bars[j+1].volta)
            j += 1
        end
        last_volta[i:j] .= maximum(maximum(bars[k].volta) for k in i:j)
        i = j + 1
    end
    order = Int[]
    start = 1; pass = 1; jumped = false; i = 1; was_volta = false
    while i <= n && length(order) < limit
        b = bars[i]
        b.forward && start != i && (start = i; pass = 1)
        if isempty(b.volta)
            was_volta && pass > 1 && (start = i; pass = 1)   # behind the endings: a new section
            was_volta = false
        else
            was_volta = true
            if !((jumped ? last_volta[i] : pass) in b.volta)
                i += 1
                continue
            end
        end
        push!(order, i)
        jumped && b.fine && break
        if jumped && b.tocoda
            k = findfirst(x -> x.coda, bars)
            k === nothing || (i = k; continue)
        end
        if b.times > 0 && !jumped
            if pass < max(b.times, last_volta[i])
                pass += 1; i = start; was_volta = false
                continue
            end
            start = i + 1; pass = 1
        end
        if (b.dacapo || b.dalsegno) && !jumped
            jumped = true
            i = b.dacapo ? 1 : something(findfirst(x -> x.segno, bars), 1)
            continue
        end
        i += 1
    end
    return order
end

"""
    import_musicxml(src; name = "") -> (song, notes)

Reads the drum part of a MusicXML score as a song. `src` is a file (`.musicxml`, `.xml` or the
packed `.mxl`) or the XML text itself. `notes` lists what could not be taken over.

One bar becomes one pattern, equal bars share a pattern, and the chain plays them in the order of
the score: repeat signs, endings, D.C., D.S., Fine and Coda are written out. The drums come from
the MIDI numbers of the instruments in the file (General MIDI), or from the place on the staff
and the note head where a file has none. Accents and note heads in parentheses give accent and
ghost note, one small note before a note a flam, two a drag, the buzz sign a buzz roll, two notes
of half a step on one drum a double stroke.

The grid is the coarsest one that holds all notes: 16ths, 32nds, 8th triplets or 16th triplets;
in 6/8, 9/8 and 12/8 the dotted quarter is the beat. Notes that fit none are moved to the nearest
step and counted in `notes`. Tempo changes at the start of a bar become the tempo of its pattern.
"""
function import_musicxml(src::AbstractString; name::AbstractString = "")
    isxml = startswith(lstrip(src), "<")
    root = parse_xml(isxml ? src : musicxml_text(src))
    bars, title, notes = musicxml_bars(root)
    order = musicxml_order(bars)
    isempty(order) && error(L("Die Schlagzeugstimme hat keine Takte."))
    played = bars[unique(order)]

    # the grid: steps per beat, a beat being a quarter or (compound time) a dotted quarter
    compound = all(b -> b.compound, played)
    beat = compound ? 3 // 2 : 1 // 1
    hint = xml_path(root, "identification", "miscellaneous")
    hints = hint === nothing ? Dict{String,String}() :
            Dict(get(f.attrs, "name", "") => strip(f.text) for f in xml_children(hint, "miscellaneous-field"))
    # a second note half a step after a hit of the same drum is the second stroke of a double stroke
    function second_stroke(b::XmlBar, h::XmlHit, spb)
        u = h.pos / beat * spb
        denominator(u) == 2 || return false
        at = (floor(Int, u) // spb) * beat
        return any(x -> x.pos == at && x.track == h.track, b.hits)
    end
    misfits(spb) = sum(count(h -> !isinteger(h.pos / beat * spb) && !second_stroke(b, h, spb), b.hits) for b in played)
    cands = compound ? (3, 6) : (4, 8, 3, 6)
    want = tryparse(Int, get(hints, "drummachine-steps-per-beat", ""))
    want !== nothing && !compound && want in (2, 3, 4, 6, 8) && misfits(want) == 0 && (cands = (want,))
    miss = [misfits(c) for c in cands]
    spb = cands[argmin(miss)]                              # the first one that holds all notes, else the best
    moved = minimum(miss)
    moved > 0 && push!(notes, L("{1} Noten passen nicht ins Raster und sind auf den nächsten Schritt gerückt", moved))

    # the tempo runs on through the bars as written; without any mark it is 120
    k0 = findfirst(b -> b.qpm > 0, bars)
    tempo_at = fill(k0 === nothing ? 120.0 : bars[k0].qpm, length(bars))
    for k in 2:length(bars)
        tempo_at[k] = bars[k].qpm > 0 ? bars[k].qpm : k <= something(k0, 0) ? tempo_at[k] : tempo_at[k-1]
    end
    qpm0 = tempo_at[order[1]]
    bpm(q) = round(q / Float64(beat); digits = 2)
    # patterns with their own swing, written as `bar:swing` by `musicxml_string`
    swing_at = Dict{Int,Float64}()
    for m in eachmatch(r"(\d+):([\d.]+)", get(hints, "drummachine-pattern-swing", ""))
        b, v = tryparse(Int, m[1]), tryparse(Float64, m[2])
        b !== nothing && v !== nothing && v > 0 && (swing_at[b] = swing_value(v))
    end
    chunk = (MAXSTEPS ÷ spb) * spb                         # longest pattern in whole beats
    pats = Pattern[]; chain = Int[]
    made = Dict{Int,Vector{Int}}()                         # bar -> its patterns
    nsplit = 0; odd = 0
    for k in order
        if !haskey(made, k)
            b = bars[k]
            exact = b.len / beat * spb
            steps = max(1, ceil(Int, exact))
            isinteger(exact) || (odd += 1)
            grid = zeros(UInt8, NTRACKS, steps); orn = zeros(UInt8, NTRACKS, steps)
            for h in sort(b.hits; by = h -> h.pos)
                u = h.pos / beat * spb
                if !isinteger(u) && second_stroke(b, h, spb)
                    s = floor(Int, u) + 1
                    s <= steps && orn[h.track, s] == 0 && (orn[h.track, s] = ORN_DOUBLE)
                    continue
                end
                s = clamp(floor(Int, u + 1 // 2) + 1, 1, steps)
                grid[h.track, s] = max(grid[h.track, s], h.level)
                h.orn != 0 && (orn[h.track, s] = h.orn)
                if h.orn == ORN_BUZZ && h.len > 0          # a roll: a buzz on every step of its length
                    for r in s+1:min(steps, s + ceil(Int, h.len / beat * spb) - 1)
                        grid[h.track, r] == 0 && (grid[h.track, r] = h.level; orn[h.track, r] = ORN_BUZZ)
                    end
                end
            end
            orn[grid .== 0] .= 0
            tempo = bpm(tempo_at[k]) == bpm(qpm0) ? 0.0 : bpm(tempo_at[k])
            ids = Int[]
            for a in 1:chunk:steps                         # a bar longer than a pattern can be: in pieces
                r = a:min(a + chunk - 1, steps)
                g = zeros(UInt8, NTRACKS, MAXSTEPS); o = zeros(UInt8, NTRACKS, MAXSTEPS)
                g[:, 1:length(r)] .= grid[:, r]; o[:, 1:length(r)] .= orn[:, r]
                q = Pattern(length(r), g, o, tempo); q.swing = get(swing_at, k, 0.0)
                push!(ids, pattern_id!(pats, q))
            end
            length(ids) > 1 && (nsplit += 1)
            made[k] = ids
        end
        append!(chain, made[k])
    end
    nsplit > 0 && push!(notes, L("{1} Takte sind länger als {2} Schritte und in mehrere Patterns geteilt", nsplit, MAXSTEPS))
    odd > 0 && push!(notes, L("{1} Takte gehen im Raster nicht auf und sind aufgerundet", odd))
    length(pats) > MAXPATTERNS &&
        push!(notes, L("{1} verschiedene Takte – im Programm sind nur {2} Patterns bearbeitbar", length(pats), MAXPATTERNS))

    nm = !isempty(name) ? String(name) : !isempty(title) ? title : isxml ? "MusicXML-Import" : splitext(basename(src))[1]
    swing = something(tryparse(Float64, get(hints, "drummachine-swing", "")), default_swing(spb))
    song = Song(name = nm, bpm = bpm(qpm0), steps_per_beat = spb, swing = clamp(swing, 0.5, 0.8),
                patterns = pats, chain = chain, repeats = 1,
                style = get(hints, "drummachine-style", "") == "taiko" ? "taiko" : "drums")
    return song, unique(notes)
end

"Is `text` a MusicXML score?"
is_musicxml(text::AbstractString) = startswith(lstrip(text), "<") && occursin("<score-partwise", text)

# ---------------------------------------------------------------------------
# Writing
# ---------------------------------------------------------------------------

const XML_TYPES = ("quarter", "eighth", "16th", "32nd", "64th", "128th")
const XML_HEAD_NAMES = Dict(:x => "x", :ox => "circle-x", :diamond => "diamond", :xbold => "x")

"""
    musicxml_string(song) -> String

The chain of `song` as a MusicXML score with one drum part (see [`export_musicxml`](@ref)).
"""
function musicxml_string(song::Song)
    spb = song.steps_per_beat
    q = 2spb                                               # half steps per quarter: the unit of all lengths
    used = [t for t in 1:NTRACKS if any(p -> any(>(0), @view p.grid[t, 1:p.steps]), song.patterns[unique(song.chain)])]
    io = IOBuffer()
    w(xs...) = print(io, xs..., '\n')
    inst(t) = string("P1-I", MIDI_OUT_NOTES[t] + 1)
    w("""<?xml version="1.0" encoding="UTF-8"?>""")
    w("""<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 4.0 Partwise//EN" "http://www.musicxml.org/dtds/partwise.dtd">""")
    w("""<score-partwise version="4.0">""")
    w("  <work><work-title>", xml_escape(song.name), "</work-title></work>")
    w("  <identification>")
    w("    <encoding><software>DrumMachine.jl</software></encoding>")
    w("    <miscellaneous>")
    w("""      <miscellaneous-field name="drummachine-steps-per-beat">""", spb, "</miscellaneous-field>")
    w("""      <miscellaneous-field name="drummachine-swing">""", song.swing, "</miscellaneous-field>")
    own = [string(k, ":", song.patterns[c].swing) for (k, c) in enumerate(song.chain) if song.patterns[c].swing > 0]
    isempty(own) || w("""      <miscellaneous-field name="drummachine-pattern-swing">""", join(own, " "), "</miscellaneous-field>")
    is_taiko(song) && w("""      <miscellaneous-field name="drummachine-style">taiko</miscellaneous-field>""")
    w("    </miscellaneous>")
    w("  </identification>")
    w("  <part-list>")
    w("""    <score-part id="P1">""")
    w("      <part-name>Drumset</part-name>")
    for t in used
        w("""      <score-instrument id=\"""", inst(t), "\"><instrument-name>", xml_escape(track_label(song, t)), "</instrument-name></score-instrument>")
    end
    for t in used
        w("""      <midi-instrument id=\"""", inst(t), "\"><midi-channel>10</midi-channel><midi-program>1</midi-program><midi-unpitched>",
          MIDI_OUT_NOTES[t] + 1, "</midi-unpitched></midi-instrument>")
    end
    w("    </score-part>")
    w("  </part-list>")
    w("""  <part id="P1">""")

    # one note of a chord, or a rest (`t == 0`)
    function note!(p, t, s, v::NoteValue; chorded = false, grace = 0, tuplet = "")
        w("      <note>")
        grace > 0 && w(grace == 1 ? """        <grace slash="yes"/>""" : "        <grace/>")
        chorded && w("        <chord/>")
        if t == 0
            w("        <rest/>")
        else
            step, octave = xml_pitch(NOTE_HEADS[t][1])
            w("        <unpitched><display-step>", step, "</display-step><display-octave>", octave, "</display-octave></unpitched>")
        end
        grace > 0 || w("        <duration>", v.len, "</duration>")
        t == 0 || w("""        <instrument id=\"""", inst(t), "\"/>")
        w("        <voice>1</voice>")
        w("        <type>", grace == 1 ? "eighth" : grace == 2 ? "16th" : XML_TYPES[v.beams+1], "</type>")
        grace == 0 && v.dotted && w("        <dot/>")
        grace == 0 && v.tuplet && w("        <time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>")
        if t != 0
            w("        <stem>", grace > 0 ? "up" : "down", "</stem>")
            shape = NOTE_HEADS[t][2]
            ghost = grace == 0 && p.grid[t, s] == 1
            (shape !== :dot || ghost) &&
                w("        <notehead", ghost ? """ parentheses="yes">""" : ">", get(XML_HEAD_NAMES, shape, "normal"), "</notehead>")
        end
        marks = String[]
        if t != 0 && grace == 0
            p.grid[t, s] == 3 && push!(marks, "<articulations><accent/></articulations>")
            p.orn[t, s] == ORN_BUZZ && push!(marks, """<ornaments><tremolo type="unmeasured">0</tremolo></ornaments>""")
        end
        isempty(tuplet) || chorded || push!(marks, """<tuplet type="$tuplet"/>""")
        isempty(marks) || w("        <notations>", join(marks), "</notations>")
        w("      </note>")
    end

    sig = (0, 0); tempo = 0.0
    for (k, id) in enumerate(song.chain)
        p = song.patterns[id]
        w("""    <measure number=\"""", k, "\">")
        s2 = time_signature(p.steps, spb)
        if k == 1 || s2 != sig
            w("      <attributes>")
            k == 1 && w("        <divisions>", q, "</divisions>")
            k == 1 && w("        <key><fifths>0</fifths></key>")
            w("        <time><beats>", s2[1], "</beats><beat-type>", s2[2], "</beat-type></time>")
            k == 1 && w("        <clef><sign>percussion</sign><line>2</line></clef>")
            w("      </attributes>")
            sig = s2
        end
        t2 = pattern_bpm(song, p)
        if t2 != tempo
            n = isinteger(t2) ? string(Int(t2)) : string(t2)
            w("""      <direction placement="above"><direction-type><metronome><beat-unit>quarter</beat-unit><per-minute>""", n,
              "</per-minute></metronome></direction-type><sound tempo=\"", n, "\"/></direction>")
            tempo = t2
        end
        if !any(>(0), @view p.grid[:, 1:p.steps])          # empty bar: one rest for the whole bar
            w("""      <note><rest measure="yes"/><duration>""", 2 * p.steps, "</duration><voice>1</voice></note>")
            w("    </measure>")
            continue
        end
        for b in 1:cld(p.steps, spb)
            first_step = (b - 1) * spb + 1
            last_step = min(b * spb, p.steps)
            onsets = Int[]
            for s in first_step:last_step
                any(>(0), @view p.grid[:, s]) || continue
                u = 2 * (s - first_step)
                push!(onsets, u)
                any(t -> p.grid[t, s] > 0 && p.orn[t, s] == ORN_DOUBLE, 1:NTRACKS) && push!(onsets, u + 1)
            end
            figs = beat_figures(onsets, 2 * (last_step - first_step + 1), q)
            grouped = length(figs) > 1 && any(f -> f.value.tuplet, figs)
            for (j, f) in enumerate(figs)
                tup = !grouped ? "" : j == 1 ? "start" : j == length(figs) ? "stop" : ""
                if f.rest
                    note!(p, 0, 0, f.value; tuplet = tup)
                    continue
                end
                s = first_step + f.at ÷ 2
                second = isodd(f.at)
                tracks, _ = chord(p, s; second)
                if !second                                 # flam: one small note before, drag: two
                    for t in tracks, g in 1:(p.orn[t, s] == ORN_FLAM ? 1 : p.orn[t, s] == ORN_DRAG ? 2 : 0)
                        note!(p, t, s, f.value; grace = p.orn[t, s] == ORN_FLAM ? 1 : 2)
                    end
                end
                for (i, t) in enumerate(tracks)
                    note!(p, t, s, f.value; chorded = i > 1, tuplet = tup)
                end
            end
        end
        w("    </measure>")
    end
    w("  </part>")
    w("</score-partwise>")
    return String(take!(io))
end

"""
    export_musicxml(path, song) -> path

Writes the chain of `song` as MusicXML (`.musicxml`, not packed): one drum part in one voice with
the note values of the notation window, for MuseScore and other notation programs. Accents, ghost
notes (heads in parentheses), flam, drag, buzz roll, double strokes, triplets, time signatures and
tempo changes are written. Not in the file: the count-in, repeats of the chain, conditions and
the sound settings; the swing is only kept for reading the file back with [`import_musicxml`](@ref).
A triplet grid is written as quarter beats with triplets.
"""
function export_musicxml(path::AbstractString, song::Song)
    mkpath(dirname(abspath(path)))
    write(path, musicxml_string(song))
    logev("MusicXML exported"; path, song = song.name, bars = length(song.chain))
    return path
end

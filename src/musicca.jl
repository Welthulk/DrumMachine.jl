# Import of grooves shared as links by the drum machine of musicca.com: the link holds tempo,
# swing, meter, kit, muted rows and the hits in `#data=` (or `?data=`).
#
# Current format "bpm-swing-meter-kit-muted-main-alt", e.g. "90-n-44-a--5acegikmo6em7ai-": swing
# `y`/`n`, meter 44, 34, 54 or 68, kit letter a-f, muted rows as digits 0-6. `main` and `alt` are
# groups "<row 1-7><step letters>"; main sound: a = step 1 … p = 16, second sound of a row (open
# hi-hat, side stick, tom 2): q = 1 … z = 10, a = 11 … f = 16. Main and second sound on one step
# cancel each other, as on the site. Older links: "row.step.value" (value 1 main, 2 second sound),
# "t.4", "tmp.90", "s.1", "m.<digits>", joined by "-" and in quotes.
#
# Timing on the site: 4/4 and 3/4 have 4 steps per beat; with swing steps 1-3 of a beat fall on
# 8th triplets and step 4 is not played. 5/4 has 8ths, 6/8 16ths of the 8th beat; with swing the
# second of two steps comes at 2/3. The tempo counts the beats (in 6/8 the 8ths).

# rows top to bottom: (main sound, second sound) as track ids here
const MUSICCA_ROWS = (("HHPedal", "HHPedal"), ("Tom", "Tom2"), ("FloorTom", "FloorTom"), ("Ride", "Ride"),
                      ("HiHat", "HHOpen"), ("Snare", "Rim"), ("Kick", "Kick"))
const MUSICCA_MAIN = "abcdefghijklmnop"
const MUSICCA_ALT = "qrstuvwxyzabcdef"
const MUSICCA_METERS = Dict("44" => 4, "34" => 3, "54" => 5, "68" => 6)   # beats per bar

"The `data` value of a musicca link (percent-decoded), `nothing` if `text` has none."
function musicca_data(text::AbstractString)
    occursin("musicca", text) || return nothing
    m = match(r"[#?&]data=([^&\s#]+)", text)
    m === nothing && return nothing
    return replace(m[1], r"%[0-9A-Fa-f]{2}" => s -> string(Char(parse(UInt8, s[2:3]; base = 16))))
end

"Does `text` contain a musicca drum machine link with a groove?"
is_musicca_link(text::AbstractString) = musicca_data(text) !== nothing

# -> (bpm, swing, beats, muted rows (0-based), cells: row (0-based) => step (0-based) => 1 or 2)
function musicca_parse(data::AbstractString)
    cells = zeros(Int, length(MUSICCA_ROWS), 16)
    muted = Int[]
    if occursin('"', data)                                   # older format
        bpm, beats, swing = 90, 4, false
        hits = Tuple{Int,Int,Int}[]
        for tok in split(replace(data, '"' => ""), '-')
            if (m = match(r"^(\d+)\.(\d+)\.(\d+)$", tok)) !== nothing
                push!(hits, (parse(Int, m[1]), parse(Int, m[2]), parse(Int, m[3])))
            elseif (m = match(r"^m\.(\d*)$", tok)) !== nothing
                append!(muted, (parse(Int, c) for c in m[1] if c <= '6'))
            elseif (m = match(r"^t\.(\d+)$", tok)) !== nothing
                beats = get(Dict("4" => 4, "3" => 3, "5" => 5, "6" => 6), m[1], 4)
            elseif (m = match(r"^tmp\.(\d+)$", tok)) !== nothing
                bpm = parse(Int, m[1])
            elseif (m = match(r"^s\.(\d+)$", tok)) !== nothing
                swing = m[1] == "1"
            else
                return nothing
            end
        end
        for (r, s, v) in reverse(hits)                       # the first entry of a cell wins
            0 <= r < size(cells, 1) && 0 <= s < 16 || continue
            cells[r+1, s+1] = v
        end
        return bpm, swing, beats, muted, cells
    end
    t = split(data, '-')
    length(t) >= 5 || return nothing
    bpm = tryparse(Int, t[1]); beats = get(MUSICCA_METERS, t[3], nothing)
    (bpm === nothing || beats === nothing) && return nothing
    append!(muted, (parse(Int, c) for c in t[5] if '0' <= c <= '6'))
    for (k, letters, v) in ((6, MUSICCA_MAIN, 1), (7, MUSICCA_ALT, 2))
        k <= length(t) && !isempty(t[k]) || continue
        for grp in split(t[k], r"(?=\d)"; keepempty = false)
            isdigit(grp[1]) && '1' <= grp[1] <= '7' || return nothing
            r = grp[1] - '0'
            for c in grp[2:end]
                s = findfirst(==(c), letters)
                s === nothing || (cells[r, s] += v)
            end
        end
    end
    cells[cells .> 2] .= 0                                   # main and second sound: nothing
    return bpm, t[2] == "y", beats, muted, cells
end

"""
    import_musicca(text; name = "musicca") -> (song, notes)

Song from a link of the musicca.com drum machine (the whole URL or text containing it): one
pattern, tempo, meter, swing and muted rows; all hits at normal level. `notes` lists what could not
be taken over.
"""
function import_musicca(text::AbstractString; name::AbstractString = "musicca")
    data = musicca_data(text)
    data === nothing && error(L("Kein musicca-Link mit Groove (#data=…)"))
    r = musicca_parse(data)
    r === nothing && error(L("musicca-Link nicht lesbar: {1}", data))
    bpm, swing, beats, muted, cells = r
    notes = String[]
    # grid here and position of each musicca step in it (0 = not played)
    if beats == 6                                            # 6/8: two dotted quarters of six 16ths
        spb, steps, at = 6, 12, collect(1:12)
        bpm /= 3
        swing && push!(notes, L("Swing in 6/8 nicht übernommen"))
        swing = false
    elseif beats == 5                                        # 5/4 in 8ths
        spb, steps, at = 2, 10, collect(1:10)
    elseif swing                                             # steps 1-3 of a beat on 8th triplets
        spb, steps = 3, 3beats
        at = [mod(s - 1, 4) == 3 ? 0 : 3 * ((s - 1) ÷ 4) + mod(s - 1, 4) + 1 for s in 1:4beats]
        swing = false                                        # the triplet grid is the swing
    else
        spb, steps, at = 4, 4beats, collect(1:4beats)
    end
    p = Pattern(steps)
    dropped = 0
    for (row, (main, alt)) in enumerate(MUSICCA_ROWS), s in eachindex(at)
        v = cells[row, s]
        v in (1, 2) || continue
        at[s] == 0 && (dropped += 1; continue)
        p.grid[track_index(v == 1 ? main : alt), at[s]] = 0x02
    end
    dropped > 0 && push!(notes, L("{1} Schläge auf dem 4. 16tel spielt musicca mit Swing nicht, ausgelassen", dropped))
    song = Song(name = name, bpm = clamp(Float64(bpm), BPM_RANGE...), steps_per_beat = spb,
                swing = swing ? 2 / 3 : nothing, swing_on = swing ? 8 : 0,
                patterns = [p], chain = [1], kit = djson_kit(""), repeats = 4)
    for r in muted, id in unique(MUSICCA_ROWS[r+1])
        song.tracks[track_index(id)].mute = true
    end
    return song, notes
end

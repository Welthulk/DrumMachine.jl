# Menus for kits, presets and songs of the main window: a button, and next to it a panel with all
# entries in groups and several columns (one long list needed scrolling with a dozen entries or more).

"""
    kit_groups(names, downloads = []) -> Vector{Pair{String,Vector{Tuple{String,String,Bool}}}}

Groups of the kit menu, `heading => [(label, kit, is a download), …]`: drum kits, then every family of
three or more kits whose names start with the same word, the synth kits, the taiko kits and the
kits that can be downloaded (`downloads`: entries of `DOWNLOADABLE_KITS`). Sorted by name.
"""
function kit_groups(names, downloads = [])
    taiko(n) = startswith(n, "Taiko")
    synth(n) = endswith(n, "(Synth)")
    word(n) = occursin(' ', n) ? String(first(split(n))) : ""
    rest = filter(n -> !taiko(n) && !synth(n), names)
    families = sort(filter(w -> w != "" && count(n -> word(n) == w, rest) >= 3, unique(word.(rest))); by = lowercase)
    entries(f) = [(String(n), String(n), false) for n in sort(filter(f, names); by = n -> (synth(n), lowercase(n)))]
    groups = [L("Schlagzeug") => entries(n -> n in rest && !(word(n) in families));
              [w => entries(n -> n in rest && word(n) == w) for w in families];
              "Synthesizer" => entries(n -> synth(n) && !taiko(n));
              "Taiko" => entries(taiko);
              L("Zum Herunterladen") => [(L("{1} (laden, {2})", k[1], k[2]), String(k[1]), true) for k in downloads]]
    return filter(g -> !isempty(g.second), groups)
end

"""
    preset_groups(names = PRESET_NAMES)

Groups of the preset menu, built like `kit_groups`: by the word before the colon (`"Funk: Linear"` is
`"Linear"` under `"Funk"`). Presets without a colon or alone in their group come last, in full.
"""
function preset_groups(names = PRESET_NAMES)
    style(n) = occursin(": ", n) ? String(first(split(n, ": "))) : ""
    styles = filter(w -> w != "" && count(n -> style(n) == w, names) > 1, unique(style.(names)))
    groups = [w => [(String(n[nextind(n, 0, length(w) + 3):end]), String(n), false) for n in names if style(n) == w] for w in styles]
    push!(groups, L("Weitere") => [(String(n), String(n), false) for n in names if !(style(n) in styles)])
    return filter(g -> !isempty(g.second), groups)
end

"Groups of the song menu, built like `kit_groups`: the songs in `own`, then the other `names` (the example songs)."
function song_groups(names, own)
    entries(f) = [(String(n), String(n), false) for n in sort(filter(f, names); by = lowercase)]
    return filter(g -> !isempty(g.second), [(all(in(own), names) ? "Songs" : L("Eigene Songs")) => entries(in(own)), L("Beispiel-Songs") => entries(!in(own))])
end

const PICK_ROW = 27.0f0                                   # height of a line of the kit menu in pixels
const PICK_PAD = 8.0f0

"""
    kit_layout(groups, maxh) -> (cells, heads, w, h)

Places the groups of `kit_groups` in a panel of `w` × `h` pixels: two columns, more if it would get
higher than `maxh`. `cells` are `(label, kit, is a download, box)`, `heads` are `(heading, point)`;
the origin is the lower left corner, a column reads from top to bottom.
"""
function kit_layout(groups, maxh::Real)
    height(cols) = 2PICK_PAD + PICK_ROW * sum(1 + cld(length(g.second), cols) for g in groups; init = 0)
    cols = something(findfirst(c -> c > 1 && height(c) <= maxh, 1:5), 5)
    colw = clamp(20 + 7.5f0 * maximum(length(c[1]) for g in groups for c in g.second; init = 0), 150.0f0, 250.0f0)
    h = height(cols)
    cells = Tuple{String,String,Bool,Rect2f}[]; heads = Tuple{String,Point2f}[]
    y = h - PICK_PAD
    for (head, kits) in groups
        push!(heads, (head, Point2f(PICK_PAD + 8, y - 0.55f0 * PICK_ROW)))
        y -= PICK_ROW
        rows = cld(length(kits), cols)
        for (i, (label, kit, load)) in enumerate(kits)
            c, r = fldmod(i - 1, rows)
            push!(cells, (label, kit, load, Rect2f(PICK_PAD + c * colw, y - (r + 1) * PICK_ROW, colw, PICK_ROW)))
        end
        y -= rows * PICK_ROW
    end
    return cells, heads, 2PICK_PAD + cols * colw, h
end

"""
    flow_layout(groups, maxh) -> (cells, heads, w, h)

Like `kit_layout`, for many small groups: whole groups one below the other, column after column,
in the smallest number of columns that is not higher than `maxh` (at most 5).
"""
function flow_layout(groups, maxh::Real)
    sizes = [1 + length(g.second) for g in groups]
    function starts(rows)                                 # (column, row) of every group
        c, r = 0, 0
        return map(sizes) do n
            r > 0 && r + n > rows && (c += 1; r = 0)
            at = (c, r); r += n
            return at
        end
    end
    lowest = maximum(sizes; init = 1)
    rows(cols) = something(findfirst(n -> n >= lowest && starts(n)[end][1] < cols, 1:sum(sizes; init = 1)), 1)
    height(cols) = 2PICK_PAD + PICK_ROW * rows(cols)
    cells = Tuple{String,String,Bool,Rect2f}[]; heads = Tuple{String,Point2f}[]
    isempty(groups) && return cells, heads, 2PICK_PAD, 2PICK_PAD
    cols = something(findfirst(c -> c > 1 && height(c) <= maxh, 1:5), 5)
    colw = clamp(20 + 7.5f0 * maximum(length(c[1]) for g in groups for c in g.second), 150.0f0, 250.0f0)
    h = height(cols); at = starts(rows(cols))
    for ((head, entries), (c, r)) in zip(groups, at)
        x = PICK_PAD + c * colw; y = h - PICK_PAD - r * PICK_ROW
        push!(heads, (head, Point2f(x + 8, y - 0.55f0 * PICK_ROW)))
        for (i, (label, name, load)) in enumerate(entries)
            push!(cells, (label, name, load, Rect2f(x, y - (i + 1) * PICK_ROW, colw, PICK_ROW)))
        end
    end
    return cells, heads, 2PICK_PAD + (at[end][1] + 1) * colw, h
end

"""
    kit_picker!(fig, pos, names, downloads, current) -> (; pick, shown, open, show!, close!, update!)

Puts the kit menu at the layout position `pos` of `fig`. `pick` is set to `(kit, is a download)` by a
click on a kit, `shown` is the name on the button, `open` says whether the panel is open (`show!()`,
`close!()`), `update!(names, downloads)` sets new kits.
"""
function kit_picker!(fig::Figure, pos, names, downloads, current)
    groups = Ref(kit_groups(names, downloads))
    p = picker!(fig, pos, () -> groups[], current; width = 150)
    update!(names, downloads) = (p.close!(); groups[] = kit_groups(names, downloads); nothing)
    return (; p..., update!)
end

"""
    picker!(fig, pos, groups, text; width, layout = kit_layout, remove = nothing) -> (; pick, shown, open, show!, close!)

Button with the observable text `shown` (first `text`) that opens a panel with the entries of
`groups()`, asked for at every opening, placed by `layout` (`kit_layout` or `flow_layout`). The panel
opens on the side of the button with more room; what does not fit is reached with the mouse wheel.

With `remove(name, sure) -> Bool` a right click asks to remove an entry: the first one calls
`remove(name, false)`, and if that is `true` the entry turns red; a second right click on it calls
`remove(name, true)` and shows the entries anew. Any other click takes the question back.
"""
function picker!(fig::Figure, pos, groups, text; width, layout = kit_layout, remove = nothing)
    chars = round(Int, 0.12width)
    pick = Observable(("", false)); shown = Observable(String(text)); open = Observable(false)
    btn = Button(pos, label = "", width = width, height = 32, cornerradius = 0)
    Label(pos, lift(s -> short_text(s, chars), shown); halign = :left, padding = (8, 0, 0, 0), tellwidth = false, tellheight = false,
          fontsize = lift(s -> length(s) > chars - 3 ? 12.5 : 14.0, shown))
    Label(pos, "▾"; halign = :right, padding = (0, 8, 0, 0), tellwidth = false, tellheight = false, color = C_TEXT2)

    area = Observable(Rect2i(0, 0, 0, 0))
    none = Rect2f(0, 0, 0, 0)
    sc = Scene(fig.scene, area; camera = campixel!, clear = true, visible = open, backgroundcolor = C_BTN)
    translate!(sc, 0, 0, 200)                             # above all controls, like the lists of the other menus
    box = Observable(none); now = Observable(none); hover = Observable(none); ask = Observable(none)
    heads, kits, loads = (Observable(Tuple{String,Point2f}[]) for _ in 1:3)
    plots = (poly!(sc, box; color = C_BTN, strokecolor = C_DIM, strokewidth = 1),
             poly!(sc, now; color = C_ACT_DIM, strokewidth = 0), poly!(sc, hover; color = C_BTN_A, strokewidth = 0),
             poly!(sc, ask; color = C_MUTE, strokewidth = 0),
             text!(sc, heads; fontsize = 12, font = :bold, color = C_TEXT2, align = (:left, :center)),
             text!(sc, kits; fontsize = 14, color = C_TEXT, align = (:left, :center)),
             text!(sc, loads; fontsize = 14, color = C_TEXT2, align = (:left, :center)))
    foreach(((i, p),) -> translate!(p, 0, 0, i), enumerate(plots))
    cells = Ref(first(kit_layout([], 0)))
    asked = Ref(0)                                        # entry that asks whether to remove it, 0 = none
    hidden = Ref(0.0f0); off = Ref(0.0f0)                 # height that does not fit, shift of the entries
    function scroll!(y)                                   # y = 0: top of the list
        off[] = clamp(y, 0, hidden[]) - hidden[]
        foreach(i -> translate!(plots[i], 0, off[], i), 2:length(plots))
    end

    short(c) = short_text(c[1], floor(Int, c[4].widths[1] / 7))
    at(c) = Point2f(c[4].origin[1] + 8, c[4].origin[2] + PICK_ROW / 2)
    function ask!(i)
        asked[] = i
        ask[] = i == 0 ? none : cells[][i][4]
        kits[] = [(j == i ? L("Löschen? Rechtsklick") : short(c), at(c)) for (j, c) in enumerate(cells[]) if !c[3]]
    end
    function close!()
        open[] = false
        area[] = Rect2i(0, 0, 0, 0)
    end
    function show!()
        bb = btn.layoutobservables.computedbbox[]; W, H = size(fig.scene)
        below = bb.origin[2] - 6; above = H - bb.origin[2] - bb.widths[2] - 6
        room = max(below, above)
        cells[], hs, w, h = layout(groups(), min(0.6H, room))
        v = min(h, room)                                  # visible height
        x = clamp(bb.origin[1], 0, max(W - w - 4, 0)); y = above > below ? H - above - 2 : below + 2 - v
        hidden[] = h - v; scroll!(0)
        k = findfirst(c -> c[2] == shown[] && !c[3], cells[])
        box[] = Rect2f(1, 1, w - 2, v - 2); hover[] = none
        now[] = k === nothing ? none : cells[][k][4]
        heads[] = hs
        ask!(0); loads[] = [(short(c), at(c)) for c in cells[] if c[3]]
        area[] = Rect2i(round(Int, x), round(Int, y), round(Int, w), round(Int, v))
        open[] = true
    end
    e = events(fig)
    inside() = (p = e.mouseposition[]; a = area[]; all(a.origin .<= p .< a.origin .+ a.widths))
    under_mouse() = (p = Point2f(e.mouseposition[] .- area[].origin) - Point2f(0, off[]); findfirst(c -> p in c[4], cells[]))

    on(_ -> open[] ? close!() : show!(), btn.clicks)
    # While the panel is open it takes the mouse: a click beside it only closes it
    on(sc, e.mousebutton; priority = 70) do ev
        open[] && ev.action == Mouse.press || return Consume(false)
        i = inside() ? under_mouse() : nothing
        if remove !== nothing && i !== nothing && (ev.button == Mouse.right || asked[] == i)
            name = cells[][i][2]
            if ev.button != Mouse.right                   # left click on the question: no
                ask!(0)
            elseif asked[] != i
                ask!(remove(name, false) ? i : 0)
            else
                y = off[] + hidden[]
                remove(name, true); show!(); scroll!(y)   # the list stays open at the same place
            end
            return Consume(true)
        end
        (i !== nothing || !inside()) && close!()
        i !== nothing && ev.button == Mouse.left && (pick[] = cells[][i][2:3])
        return Consume(true)
    end
    on(sc, e.mouseposition; priority = 70) do _
        open[] || return Consume(false)
        i = inside() ? under_mouse() : nothing
        r = i === nothing ? none : cells[][i][4]
        r == hover[] || (hover[] = r)
        return Consume(inside())
    end
    on(sc, e.scroll; priority = 70) do d
        open[] && inside() || return Consume(false)
        hidden[] > 0 && (hover[] = none; scroll!(off[] + hidden[] - d[2] * PICK_ROW))
        return Consume(true)
    end
    on(sc, e.keyboardbutton; priority = 70) do ev
        open[] && ev.key == Keyboard.escape && ev.action == Keyboard.press || return Consume(false)
        close!()
        return Consume(true)
    end
    on(_ -> open[] && close!(), sc, fig.scene.viewport)    # window resized
    return (; pick, shown, open, show!, close!)
end

# Kit menu of the main window: a button with the name of the kit, and below it a panel with all kits
# in groups and several columns (one long list needed scrolling with a dozen kits or more).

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
    kit_picker!(fig, pos, names, downloads, current) -> (; pick, shown, open, show!, close!, update!)

Puts the kit menu at the layout position `pos` of `fig`. `pick` is set to `(kit, is a download)` by a
click on a kit, `shown` is the name on the button, `open` says whether the panel is open (`show!()`,
`close!()`), `update!(names, downloads)` sets new kits.
"""
function kit_picker!(fig::Figure, pos, names, downloads, current)
    groups = Ref(kit_groups(names, downloads))
    pick = Observable(("", false)); shown = Observable(String(current)); open = Observable(false)
    btn = Button(pos, label = "", width = 150, height = 32, cornerradius = 0)
    Label(pos, lift(s -> short_text(s, 18), shown); halign = :left, padding = (8, 0, 0, 0), tellwidth = false, tellheight = false,
          fontsize = lift(s -> length(s) > 15 ? 12.5 : 14.0, shown))
    Label(pos, "▾"; halign = :right, padding = (0, 8, 0, 0), tellwidth = false, tellheight = false, color = C_TEXT2)

    area = Observable(Rect2i(0, 0, 0, 0))
    none = Rect2f(0, 0, 0, 0)
    sc = Scene(fig.scene, area; camera = campixel!, clear = true, visible = open, backgroundcolor = C_BTN)
    translate!(sc, 0, 0, 200)                             # above all controls, like the lists of the other menus
    box = Observable(none); now = Observable(none); hover = Observable(none)
    heads, kits, loads = (Observable(Tuple{String,Point2f}[]) for _ in 1:3)
    plots = (poly!(sc, box; color = C_BTN, strokecolor = C_DIM, strokewidth = 1),
             poly!(sc, now; color = C_ACT_DIM, strokewidth = 0), poly!(sc, hover; color = C_BTN_A, strokewidth = 0),
             text!(sc, heads; fontsize = 12, font = :bold, color = C_TEXT2, align = (:left, :center)),
             text!(sc, kits; fontsize = 14, color = C_TEXT, align = (:left, :center)),
             text!(sc, loads; fontsize = 14, color = C_TEXT2, align = (:left, :center)))
    foreach(((i, p),) -> translate!(p, 0, 0, i), enumerate(plots))
    cells = Ref(first(kit_layout(groups[], 0)))

    function close!()
        open[] = false
        area[] = Rect2i(0, 0, 0, 0)
    end
    function show!()
        bb = btn.layoutobservables.computedbbox[]; W, H = size(fig.scene)
        under = bb.origin[2] - 2
        cells[], hs, w, h = kit_layout(groups[], min(0.6H, under - 4))
        x = clamp(bb.origin[1], 0, max(W - w - 4, 0)); y = max(under - h, 0)
        at(c) = Point2f(c[4].origin[1] + 8, c[4].origin[2] + PICK_ROW / 2)
        k = findfirst(c -> c[2] == shown[] && !c[3], cells[])
        box[] = Rect2f(1, 1, w - 2, h - 2); hover[] = none
        now[] = k === nothing ? none : cells[][k][4]
        heads[] = hs
        kits[] = [(c[1], at(c)) for c in cells[] if !c[3]]; loads[] = [(c[1], at(c)) for c in cells[] if c[3]]
        area[] = Rect2i(round(Int, x), round(Int, y), round(Int, w), round(Int, h))
        open[] = true
    end
    e = events(fig)
    inside() = (p = e.mouseposition[]; a = area[]; all(a.origin .<= p .< a.origin .+ a.widths))
    under_mouse() = (p = Point2f(e.mouseposition[] .- area[].origin); findfirst(c -> p in c[4], cells[]))

    on(_ -> open[] ? close!() : show!(), btn.clicks)
    # While the panel is open it takes the mouse: a click beside it only closes it
    on(sc, e.mousebutton; priority = 70) do ev
        open[] && ev.action == Mouse.press || return Consume(false)
        i = inside() ? under_mouse() : nothing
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
    on(_ -> Consume(open[] && inside()), sc, e.scroll; priority = 70)
    on(sc, e.keyboardbutton; priority = 70) do ev
        open[] && ev.key == Keyboard.escape && ev.action == Keyboard.press || return Consume(false)
        close!()
        return Consume(true)
    end
    on(_ -> open[] && close!(), sc, fig.scene.viewport)    # window resized
    update!(names, downloads) = (close!(); groups[] = kit_groups(names, downloads); nothing)
    return (; pick, shown, open, show!, close!, update!)
end

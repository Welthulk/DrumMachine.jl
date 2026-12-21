# Kit window: every downloadable kit in one row with its state, a progress bar and a button that
# downloads and builds it (or builds it again). The builds run in src/kitbuild.jl; this window
# only starts them and shows `KIT_PROGRESS`, so it also follows builds started from the kit menu
# or by `auto_kits`.

"Seconds a second click on *Neu bauen* is accepted (rebuilding downloads the archive again)."   # i18n-ok
const KIT_REBUILD_CONFIRM = 4.0

"Longest message shown in a row of the kit window; the rest is cut (the full text is below the list)."
const KIT_MSG_LEN = 74

"""
    kit_row_state(kit, have, now, confirm_until) -> (frac, running, failed, text, button)

What one row of the kit window shows. `kit`: entry of `DOWNLOADABLE_KITS`, `have`: names of the
installed kits, `confirm_until`: time until which a second click rebuilds an installed kit.
`frac` is the fill of the progress bar (0…1), `text` the state, `button` the button label.
"""
function kit_row_state(kit, have, now::Real = time(), confirm_until::Real = 0.0)
    name, size, _, _, kits = kit
    installed = all(in(have), kits)
    p = kit_progress(name)
    parts = kits == [name] ? "" : "  ·  " * join(kits, ", ")
    idle = (installed ? L("installiert") : L("nicht installiert")) * parts
    start = installed ? L("Neu bauen") : L("Laden und bauen")
    if p !== nothing && p.state === :running
        return (p.frac, true, false, isempty(p.msg) ? L("startet …") : p.msg, L("läuft …"))
    end
    button = installed && now < confirm_until ? L("Sicher? {1}", size) : start
    p !== nothing && p.state === :failed && return (p.frac, false, true, p.msg, button)
    return (installed ? 1.0 : 0.0, false, false, idle, button)
end

"Text cut to `n` characters with an ellipsis."
short_text(s::AbstractString, n::Integer = KIT_MSG_LEN) = length(s) <= n ? String(s) : first(s, n - 1) * "…"

"""
    kits_figure(start!) -> (fig, tick!)

Figure of the kit window. `start!(name)` starts the build of the downloadable kit `name` in the
background; `tick!()` refreshes states and progress bars.
"""
function kits_figure(start!::Function)
    kits = DOWNLOADABLE_KITS
    n = length(kits)
    fig = hold_layout!(Figure(size = (1260, 150 + 38n), backgroundcolor = C_BG, fontsize = 14, figure_padding = 18))
    Label(fig[1, 1], L("Kits laden und bauen"), font = :bold, fontsize = 20, color = C_TEXT, halign = :left,
          tellwidth = false)
    panel!(fig[2, 1])
    g = fig[2, 1] = GridLayout(alignmode = Outside(16))
    for (c, h) in enumerate(("Kit", L("Größe"), L("Fortschritt"), L("Stand")))
        Label(g[1, c], h, color = C_TEXT2, fontsize = 13, halign = c == 2 ? :right : :left)
    end
    have = Ref(Set(e.name for e in kit_entries()))
    scanned = Ref(time())
    confirm = zeros(n)                                    # per row: second click accepted until then
    fracs = [Observable(0.0) for _ in 1:n]
    cols = [Observable(C_DIM) for _ in 1:n]
    texts = Label[]; btns = Button[]
    for (i, k) in enumerate(kits)
        name, size = k[1], k[2]
        Label(g[i+1, 1], name, font = :bold, color = C_TEXT, halign = :left)
        Label(g[i+1, 2], size, color = C_TEXT2, halign = :right)
        bar = Box(g[i+1, 3], color = C_INPUT, strokecolor = C_LINE, strokewidth = 1, cornerradius = 3,
                  width = 200, height = 12)
        fill = lift(bar.layoutobservables.computedbbox, fracs[i]) do bb, f
            Rect2f(bb.origin[1] + 1, bb.origin[2] + 1, max(0, (bb.widths[1] - 2) * f), max(0, bb.widths[2] - 2))
        end
        translate!(poly!(fig.scene, fill; color = cols[i], strokewidth = 0), 0, 0, 1)
        push!(texts, Label(g[i+1, 4], "", color = C_TEXT2, halign = :left, width = 560, justification = :left))
        push!(btns, Button(g[i+1, 5], label = L("Laden und bauen"), width = 170, height = 28))
        on(btns[i].clicks) do _
            kit_building(name) && return
            if all(in(have[]), k[5]) && time() >= confirm[i]   # installed: ask for a second click
                confirm[i] = time() + KIT_REBUILD_CONFIRM
                tick!()
                return
            end
            confirm[i] = 0.0
            kit_progress!(name; state = :running, frac = 0.0, msg = "")   # shown at once, the task starts a moment later
            start!(name)
            tick!()
        end
    end
    colgap!(g, 18); rowgap!(g, 8)
    detail = Label(fig[3, 1], "", color = C_MUTE, halign = :left, justification = :left, word_wrap = true,
                   tellwidth = false, fontsize = 13)
    Label(fig[4, 1], L("Fertige Kits stehen im Kit-Menü. Kits: {1}   ·   Downloads: {2}",
                       home_path(user_kit_dir()), home_path(cache_dir())),
          color = C_TEXT2, fontsize = 13, halign = :left, tellwidth = false)
    rowgap!(fig.layout, 10)

    states = fill(:none, n)
    function tick!()
        now = time()
        cur = [(p = kit_progress(k[1])) === nothing ? :none : p.state for k in kits]
        if cur != states || now - scanned[] > 3              # a build ended, or kits changed on disk
            have[] = Set(e.name for e in kit_entries())
            scanned[] = now
            states .= cur
        end
        err = ""
        for (i, k) in enumerate(kits)
            frac, running, failed, text, button = kit_row_state(k, have[], now, confirm[i])
            set_if_changed!(fracs[i], frac)
            set_if_changed!(cols[i], running ? C_ACTIVE : failed ? C_MUTE : C_DIM)
            set_if_changed!(texts[i].text, short_text(text))
            set_if_changed!(texts[i].color, running ? C_TEXT : failed ? C_MUTE : C_TEXT2)
            set_if_changed!(btns[i].label, button)
            failed && length(text) > KIT_MSG_LEN && (err = text)
        end
        set_if_changed!(detail.text, err)
        return nothing
    end
    tick!()
    release_layout!(fig)
    return fig, tick!
end

"""
    show_kits(start!) -> screen

Opens the kit window; it refreshes itself until it is closed. `start!(name)` starts a build.
"""
function show_kits(start!::Function)
    fig, tick! = with_theme(() -> kits_figure(start!), DM_THEME)
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Kits")), fig)
    set_icon!(screen)
    @async while isopen(screen)
        try tick!() catch e; @error "kit window" exception = e; break end
        sleep(0.1)
    end
    return screen
end

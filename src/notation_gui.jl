# Notation window: the song as drum notation (see notation.jl), the whole song on one scrolling
# sheet with a cursor that follows the playback.

"Changes whenever the score of `song` would look different (checked a few times per second)."
function score_signature(song::Song)
    h = hash((song.name, song.bpm, song.swing, song.steps_per_beat, song.chain, LANG[], song.style, is_taiko(song) ? (rim_syllables(), shime_syllables(), sync_syllables()) : nothing))
    for p in song.patterns
        h = hash(p.steps, hash(p.bpm, hash(p.grid, hash(p.orn, hash(p.cond, hash(p.calls, hash(p.arms, h)))))))
    end
    return h
end

"""
    score_plots!(ax, sp) -> show!

Puts the plots of a score into `ax` (1 data unit = 1 pixel, `sp` = observable staff space):
one plot per kind of element. `show!(sheet)` hands them the elements of a [`Sheet`](@ref).
"""
function score_plots!(ax, sp::Observable{Float32})
    lines = Dict{Symbol,Observable{Vector{Point2f}}}()
    function seglayer(name; kw...)
        obs = Observable(Point2f[])
        lines[name] = obs
        linesegments!(ax, obs; kw...)
    end
    seglayer(:staff; color = Makie.to_color("#646b77"), linewidth = 1)
    seglayer(:barlines; color = C_TEXT2, linewidth = 1)
    seglayer(:stems; color = C_TEXT, linewidth = 1.2)
    seglayer(:beams; color = C_TEXT, linewidth = @lift(0.5f0 * $sp))
    seglayer(:flags; color = C_TEXT, linewidth = @lift(0.26f0 * $sp))
    seglayer(:xheads; color = C_TEXT, linewidth = @lift(0.15f0 * $sp))
    seglayer(:xbold; color = C_TEXT, linewidth = @lift(0.27f0 * $sp))
    seglayer(:strokes; color = C_TEXT, linewidth = @lift(0.19f0 * $sp), linecap = :round)
    points = Dict{Symbol,Observable{Vector{Point2f}}}()
    function ptlayer(name; kw...)
        obs = Observable(Point2f[])
        points[name] = obs
        scatter!(ax, obs; markerspace = :data, kw...)
    end
    ptlayer(:heads; marker = :circle, color = C_TEXT, rotation = 0.38f0, markersize = @lift(Vec2f(1.3f0 * $sp, 0.9f0 * $sp)))
    ptlayer(:graces; marker = :circle, color = C_TEXT, rotation = 0.38f0, markersize = @lift(Vec2f(0.8f0 * $sp, 0.55f0 * $sp)))
    ptlayer(:dots; marker = :circle, color = C_TEXT, markersize = @lift(0.36f0 * $sp))
    ptlayer(:rings; marker = :circle, color = :transparent, strokecolor = C_TEXT, strokewidth = 1.3, markersize = @lift(1.4f0 * $sp))
    ptlayer(:diamonds; marker = :diamond, color = :transparent, strokecolor = C_TEXT, strokewidth = 1.5, markersize = @lift(1.25f0 * $sp))
    ptlayer(:arms; marker = :circle, color = C_MUTE, markersize = @lift(2.2f0 * $sp))
    texts = Dict{Symbol,Observable{Vector{Tuple{String,Point2f}}}}()
    function textlayer(name, size; kw...)
        obs = Observable(Tuple{String,Point2f}[])
        texts[name] = obs
        text!(ax, obs; fontsize = @lift(Float32(size * $sp)), kw...)
    end
    textlayer(:title, 1.8; color = C_TEXT, font = :bold, align = (:left, :baseline))
    textlayer(:info, 1.25; color = C_TEXT2, align = (:left, :baseline))
    textlayer(:barno, 1.15; color = C_TEXT2, align = (:left, :baseline))
    textlayer(:pat, 1.0; color = C_DIM, align = (:left, :baseline))
    textlayer(:timesig, 2.3; color = C_TEXT, font = :bold, align = (:center, :center))
    textlayer(:tuplet, 1.15; color = C_TEXT, font = :italic, align = (:center, :center))
    textlayer(:cond, 0.95; color = C_TEXT2, align = (:center, :center))
    textlayer(:paren, 1.7; color = C_TEXT, align = (:center, :center))
    textlayer(:buzz, 1.5; color = C_TEXT, font = :bold, align = (:center, :center))
    textlayer(:staffname, 1.1; color = C_TEXT2, align = (:left, :baseline))
    textlayer(:syll, 1.05; color = C_TEXT, align = (:center, :center))
    textlayer(:arm, 1.1; color = :white, font = :bold, align = (:center, :center))
    textlayer(:call, 1.05; color = C_LEVEL[3], font = :italic, align = (:center, :center))
    function show!(sh::Sheet)
        for (name, obs) in lines
            obs[] = getfield(sh, name)
        end
        for (name, obs) in points
            obs[] = getfield(sh, name)
        end
        for (name, obs) in texts
            obs[] = [(str, pos) for (pos, str) in get(sh.texts, name, Tuple{Point2f,String}[])]
        end
        return sh
    end
    return show!
end

"The area of bar `b` on the sheet (highlight of the playing and of the selected bar)."
bar_rect(b::BarBox, sp) = Rect2f(b.x0, b.ybot + 0.4f0 * sp, b.x1 - b.x0, b.ytop - b.ybot - 0.4f0 * sp)

"The area of step `st` (0-based) of bar `b`: the cursor."
function step_rect(b::BarBox, st::Int, sp)
    s = clamp(st + 1, 1, length(b.stepx) - 1)
    return Rect2f(b.stepx[s] - 0.1f0 * sp, b.cbot, b.stepx[s+1] - b.stepx[s], b.ctop - b.cbot)
end

"""
Scroll position (pixels from the top) that puts the row of bar `b` at the top of a view `viewh`
pixels high, with a bit of the row before as far as the row itself still fits.
"""
function row_scroll(b::BarBox, viewh::Real)
    rowh = b.ytop - b.ybot
    return -b.ytop - clamp(Float32(viewh) - rowh, 0.0f0, 0.6f0 * rowh)
end

"""
    bar_step(bars, x, y) -> (k, step)

The bar at a point of the sheet and the step (0-based) there; left of the first note it is step 0.
`(0, -1)` where no bar is.
"""
function bar_step(bars::Vector{BarBox}, x::Real, y::Real)
    k = findfirst(b -> b.x0 <= x < b.x1 && b.ybot <= y <= b.ytop, bars)
    k === nothing && return 0, -1
    st = searchsortedlast(bars[k].stepx, x)
    return k, clamp(st, 1, length(bars[k].stepx) - 1) - 1
end

"""
    call_step(b, p, spb, x, own = first.(p.calls)) -> Int

The step (1-based) of pattern `p` in bar `b` where a click at `x` sets a call: a call that is
already there (`own` = steps of the calls on the line clicked), else the nearest half beat.
"""
function call_step(b::BarBox, p::Pattern, spb::Int, x::Real, own = first.(p.calls))
    unit = iseven(spb) ? spb ÷ 2 : 1
    near(steps) = argmin(s -> abs(b.stepx[s] - x), steps)
    s = near(1:unit:p.steps)
    there = [c for c in own if c <= p.steps && abs(c - s) < unit]
    return isempty(there) ? s : near(there)
end

"""
    notation_figure(eng, session) -> (fig, tick!, close!)

Builds the notation window for the song of `eng` (without displaying it). `tick!()` sets the
score again after a change of the song or of the window width, moves the cursor and scrolls
along.

A click on a bar selects it: the main window shows its pattern, and Play in song mode starts
there (while the song plays it jumps there right away). A click on the selected bar or Esc
takes the selection back. A double click, or Enter with a bar selected, goes to the step
sequencer: the main window comes to the front with the pattern of the bar (`session.edit_bar`).
In a taiko score a right click on the line of a drum opens a small menu with the words its player
can call out (see [`edited_calls`](@ref)); the main window puts the calls into the pattern
(`session.calls_at`), so that its undo covers it.
The window has its own Play button (it plays the song, so it switches
the main window to song mode), a tempo slider in percent for practising (`eng.speed`, the song
keeps its tempo), a menu that sets the song as drum notation or as a taiko score (`song.style`)
and a menu that sets the accents of hi-hat and ride in all patterns (`cymbal_accents!`, done by
the main window so that its undo covers it). The button *Video*
writes the sheet with the running cursor and the sound of the song as an .mp4 into the export
folder (see [`notation_video`](@ref)), the button *MusicXML* the notes for notation programs
(see [`export_musicxml`](@ref)), the button *Drucken* a PDF for printing
(see [`export_notation_pdf`](@ref)).
The third return value is called when the window closes.
"""
function notation_figure(eng::Engine, session)
    cfg = load_settings()
    size0 = get(cfg, "notation_size", 10)
    size0 = size0 isa Real ? clamp(round(Int, size0), 7, 16) : 10
    fig = Figure(size = (1500, 950), backgroundcolor = C_BG, fontsize = 14, figure_padding = 14)
    HINT = L("Klick: Takt wählen (Start für Play im Song-Modus) · Doppelklick: Pattern im Raster bearbeiten · Leertaste: Play/Stop · Mausrad: blättern")
    hint() = is_taiko(eng.song) ? HINT * " · " * L("Rechtsklick: Ruf setzen") : HINT
    status = Observable(hint())

    top = fig[1, 1] = GridLayout(tellwidth = false, halign = :left)
    Label(top[1, 1], L("NOTEN"), font = :bold, fontsize = 22, color = C_TEXT)
    STYLE_NAMES = [L("Schlagzeug"), "Taiko"]
    style_menu = Menu(top[1, 2], options = STYLE_NAMES, default = STYLE_NAMES[is_taiko(eng.song) ? 2 : 1], width = 108)
    playbtn = Button(top[1, 3], label = "▶  Play", width = 86, height = 34, buttoncolor = C_ACTIVE, labelcolor = C_BG,
                     buttoncolor_hover = C_LEVEL_H[2], labelcolor_hover = C_BG, labelcolor_active = C_BG, font = :bold)
    Label(top[1, 4], L("Tempo"), color = C_TEXT2, padding = (8, 0, 0, 0))
    speed_sl = Slider(top[1, 5], range = 50:5:150, startvalue = clamp(round(Int, 100 * eng.speed / 5) * 5, 50, 150), width = 90)
    speed_text() = string(round(Int, 100 * eng.speed), " %  ·  ", round(Int, eng.song.bpm * eng.speed), " BPM")
    speed_lb = Label(top[1, 6], speed_text(), color = C_TEXT, width = 120, halign = :left)
    timekeepers() = is_taiko(eng.song) ? "Shime/Kane" : "Hi-Hat/Ride"      # what the accent menu sets
    acc_lb = Label(top[1, 7], timekeepers(), color = C_TEXT2)
    ACCENT_MODES = (:down, :up, :none)
    acc_opts = [L("Downbeat betont"), L("Upbeat betont"), L("gleich laut")]
    acc_menu = Menu(top[1, 8], options = acc_opts, default = nothing, prompt = L("eigene Betonung"), width = 150)
    Label(top[1, 9], L("Größe"), color = C_TEXT2, padding = (8, 0, 0, 0))
    size_sl = Slider(top[1, 10], range = 7:1:16, startvalue = size0, width = 70)
    Label(top[1, 11], L("Mitlaufen"), color = C_TEXT2)
    follow = Toggle(top[1, 12], active = true)
    vidbtn = Button(top[1, 13], label = "Video", width = 62, height = 30)
    xmlbtn = Button(top[1, 14], label = "MusicXML", width = 88, height = 30)
    printbtn = Button(top[1, 15], label = L("Drucken"), width = 72, height = 30)
    colgap!(top, 9)                                        # the bar fits into a window 1360 pixels wide
    Label(fig[3, 1], status, color = C_TEXT2, fontsize = 13, halign = :left, tellwidth = false)
    # taiko: does the left hand sound a little different? (only shown for taiko songs)
    konbox = fig[3, 1] = GridLayout(tellwidth = false, halign = :right)
    kon_lb = Label(konbox[1, 1], L("Kon klingt etwas anders"), color = C_TEXT2, fontsize = 13)
    kon_tg = Toggle(konbox[1, 2], active = eng.kon)
    show_kon!(on) = foreach(b -> set_if_changed!(b.blockscene.visible, on), (kon_lb, kon_tg))
    show_kon!(is_taiko(eng.song))

    ax = Axis(fig[2, 1], backgroundcolor = C_PANEL)
    hidedecorations!(ax); hidespines!(ax)
    for k in (:rectanglezoom, :dragpan, :scrollzoom, :limitreset)
        try deregister_interaction!(ax, k) catch end
    end
    rowgap!(fig.layout, 8)

    sp = Observable(Float32(size0))
    cur_sheet = Ref(Sheet(Float32(size0), 100.0f0))
    playbar = Observable(Rect2f(0, 0, 0, 0))               # the bar that plays
    selbar = Observable(Rect2f(0, 0, 0, 0))                # the selected bar
    cursor = Observable(Rect2f(0, 0, 0, 0))                # the step that plays
    poly!(ax, playbar; color = (C_ACTIVE, 0.09), strokewidth = 0)
    poly!(ax, selbar; color = (C_HEAD, 0.35), strokecolor = C_HEAD, strokewidth = 1)
    poly!(ax, cursor; color = (C_ACTIVE, 0.5), strokewidth = 0)

    show_score! = score_plots!(ax, sp)

    scroll = Ref(0.0f0); target = Ref(0.0f0)               # top of the visible part, in pixels from the top
    view_size() = (vp = ax.scene.viewport[]; (Float32(vp.widths[1]), Float32(vp.widths[2])))
    maxscroll() = max(0.0f0, cur_sheet[].height[] - view_size()[2])
    function show_view!()
        w, h = view_size()
        limits!(ax, 0, max(w, 1), -scroll[] - max(h, 1), -scroll[])
    end
    selected = Ref(0)                                      # chain position of the selected bar, 0 = none
    function show_selection!()
        bars = cur_sheet[].bars
        k = selected[]
        selbar[] = 1 <= k <= length(bars) ? bar_rect(bars[k], sp[]) : Rect2f(0, 0, 0, 0)
    end
    function select!(k)
        bars = cur_sheet[].bars
        selected[] = 1 <= k <= length(bars) ? k : 0
        session.from_bar[] = max(selected[], 1)
        show_selection!()
        if selected[] == 0
            status[] = hint()
        else
            session.goto_pat[] = bars[k].pat
            status[] = L("Takt {1} gewählt (Pattern {2}): Play im Song-Modus startet hier, Enter öffnet das Pattern im Raster. Esc hebt die Wahl auf.", k, bars[k].pat)
        end
    end

    # to the step sequencer: the main window takes the request in its tick and comes to the front
    function edit!(k, step = -1)
        bars = cur_sheet[].bars
        1 <= k <= length(bars) || return
        (session.rec[] || session.cal[]) && return (status[] = L("Erst die Aufnahme beenden, dann das Pattern bearbeiten."))
        select!(k)
        session.edit_bar[] = (k, bars[k].pat, step)
        status[] = L("Takt {1}: Pattern {2} ist im Hauptfenster zum Bearbeiten offen.", k, bars[k].pat)
    end

    # Right click in a taiko score: the words the players call out, at the place clicked (pixels of the sheet)
    popup = Ref{Any}(nothing)                              # (bar, step, staff, words, box), the last word is "" = none
    POP_ROW = 24.0f0
    pop_step = Observable(Rect2f(0, 0, 0, 0)); pop_box = Observable(Rect2f(0, 0, 0, 0)); pop_hover = Observable(Rect2f(0, 0, 0, 0))
    pop_text = Observable(Tuple{String,Point2f}[]); pop_now = Observable(Tuple{String,Point2f}[])   # the word that is set in orange
    pop_plots = (poly!(ax, pop_step; color = (C_LEVEL[3], 0.35), strokewidth = 0),
                 poly!(ax, pop_box; color = C_BTN, strokecolor = C_DIM, strokewidth = 1),
                 poly!(ax, pop_hover; color = C_BTN_A, strokewidth = 0),
                 text!(ax, pop_text; fontsize = 14, color = C_TEXT, align = (:left, :center)),
                 text!(ax, pop_now; fontsize = 14, color = C_ACTIVE, font = :bold, align = (:left, :center)))
    foreach(((i, pl),) -> translate!(pl, 0, 0, 50 + i), enumerate(pop_plots))
    function close_popup!()
        popup[] === nothing && return
        popup[] = nothing
        pop_step[] = pop_box[] = pop_hover[] = Rect2f(0, 0, 0, 0)
        pop_text[] = pop_now[] = Tuple{String,Point2f}[]
    end
    "Row of the open menu at a point of the sheet, 0 = none."
    function popup_row(pos)
        words, box = popup[][4:5]
        o = box.origin; w = box.widths
        (o[1] <= pos[1] <= o[1] + w[1] && o[2] <= pos[2] <= o[2] + w[2]) || return 0
        i = ceil(Int, (o[2] + w[2] - pos[2]) / POP_ROW) - 1          # the first row is the title
        return i in eachindex(words) ? i : 0
    end
    function open_popup!(k, pos)
        (session.rec[] || session.cal[]) && return (status[] = L("Erst die Aufnahme beenden, dann das Pattern bearbeiten."))
        close_popup!()
        b = cur_sheet[].bars[k]; p = eng.song.patterns[b.pat]; spb = eng.song.steps_per_beat
        staves = score_staves(eng.song)
        line = argmin(j -> abs(b.staffy[j] - pos[2]), eachindex(staves))
        here = [c for c in p.calls if call_staff(p, staves, c) == line]
        step = call_step(b, p, spb, pos[1] - 0.65f0 * sp[], first.(here))        # the heads stand a little right of the step
        now = [c[3] for c in here if c[1] == step]
        words = [call_words(eng.song); ""]
        vw, vh = view_size()
        w = 170.0f0; h = POP_ROW * (length(words) + 1)
        x = clamp(Float32(pos[1]), 0, max(vw - w, 0)); ytop = max(Float32(pos[2]), min(h - scroll[] - vh, -scroll[]))
        popup[] = (k, step, line, words, Rect2f(x, ytop - h, w, h))
        pop_step[] = (r = step_rect(b, step - 1, sp[]); Rect2f(r.origin[1], b.staffy[line] - 2.5f0 * sp[], max(r.widths[1], 1.6f0 * sp[]), 7.5f0 * sp[]))
        pop_box[] = last(popup[])
        at(i) = Point2f(x + 12, ytop - (i + 0.5f0) * POP_ROW)
        beat, sub = fldmod1(step, spb)
        rows = [(isempty(word) ? L("kein Ruf") : word, at(i), isempty(word) ? isempty(now) : word in now) for (i, word) in enumerate(words)]
        place = string(beat, sub == 1 ? "" : iseven(spb) && sub == spb ÷ 2 + 1 ? "+" : ".$sub")
        pop_text[] = [(L("{1}, Schlag {2}", staves[line].name, place), at(0)); [(r[1], r[2]) for r in rows if !r[3]]]
        pop_now[] = [(r[1], r[2]) for r in rows if r[3]]
        status[] = L("Takt {1}, {2}: Ruf wählen, nochmal wählen nimmt ihn weg. Klack geht zusammen mit einem Ruf. Esc schließt das Menü.", k, staves[line].name)
    end
    function choose_call!(i)
        k, step, line, words, _ = popup[]
        close_popup!()
        bars = cur_sheet[].bars
        k <= length(bars) || return
        pat = bars[k].pat; word = words[i]
        p = eng.song.patterns[pat]; staves = score_staves(eng.song)
        calls = edited_calls(p, staves, line, step, word)
        calls == p.calls && return (status[] = hint())
        gone = length(calls) < length(p.calls)
        session.calls_at[] = (k, pat, calls, gone ? "" : word, staff_track(staves[line]))
        others = count(==(pat), eng.song.chain) - 1
        status[] = (gone ? L("Takt {1}, {2}: Ruf entfernt.", k, staves[line].name) : L("Takt {1}, {2}: „{3}“ gesetzt.", k, staves[line].name, word)) *
                   (others > 0 ? "  " * L("Pattern {1} spielt in {2} Takten, das gilt für alle.", pat, others + 1) : "") *
                   "  " * L("Strg+Z im Hauptfenster nimmt es zurück.")
    end

    function relayout!(width)
        close_popup!()
        sh = sheet(eng.song; width, sp = sp[])
        cur_sheet[] = show_score!(sh)
        selected[] > length(sh.bars) && select!(0)
        show_selection!()
        scroll[] = clamp(scroll[], 0, maxscroll()); target[] = scroll[]
        show_view!()
    end

    on(events(fig).scroll) do (_, dy)
        close_popup!()
        target[] = clamp(target[] - 70 * Float32(dy), 0, maxscroll())
        scroll[] = target[]
        show_view!()
    end
    on(events(fig).mouseposition) do _
        popup[] === nothing && return
        i = popup_row(mouseposition(ax.scene)); b = last(popup[])
        r = i == 0 ? Rect2f(0, 0, 0, 0) : Rect2f(b.origin[1] + 1, b.origin[2] + b.widths[2] - (i + 1) * POP_ROW, b.widths[1] - 2, POP_ROW)
        r == pop_hover[] || (pop_hover[] = r)
    end
    lastclick = Ref((0, 0.0))                              # bar and time, for the double click
    on(events(fig).mousebutton) do ev
        (ev.action == Mouse.press && is_mouseinside(ax.scene)) || return
        pos = mouseposition(ax.scene)
        if ev.button == Mouse.right
            k, _ = bar_step(cur_sheet[].bars, pos[1], pos[2])
            k > 0 && is_taiko(eng.song) ? open_popup!(k, pos) : close_popup!()
            return
        end
        ev.button == Mouse.left || return
        if popup[] !== nothing                             # choose a word; a click beside the menu closes it
            i = popup_row(pos)
            i > 0 ? choose_call!(i) : (close_popup!(); status[] = hint())
            return
        end
        k, step = bar_step(cur_sheet[].bars, pos[1], pos[2])
        k == 0 && return
        double = lastclick[][1] == k && time() - lastclick[][2] < 0.4
        lastclick[] = double ? (0, 0.0) : (k, time())
        double && return edit!(k, step)
        if k == selected[]
            select!(0)
            return
        end
        select!(k)
        if eng.playing && eng.songmode                     # jump there, without a count-in
            lock(eng.lock) do
                start_seq!(eng, song_seq(copy(eng.song.chain), 0, k)...)
            end
        end
    end
    # Play from this window plays the song: the main window goes to song mode first
    function play_stop!()
        f = session.toggle_play[]
        f === nothing && return
        if !eng.playing
            g = session.song_mode[]
            g === nothing || g()
        end
        f()
    end
    on(_ -> play_stop!(), playbtn.clicks)
    on(speed_sl.value) do v
        lock(() -> (eng.speed = v / 100), eng.lock)
        speed_lb.text[] = speed_text()
    end
    syncing = Ref(false)                                   # the menu is being set to the state of the song
    on(acc_menu.selection) do sel
        (syncing[] || sel === nothing) && return
        k = findfirst(==(sel), acc_opts)
        k === nothing || (session.cymbals[] = ACCENT_MODES[k])
    end
    # drum notation or taiko score: a property of the song, set by the main window (it renames its tracks)
    on(style_menu.selection) do sel
        (syncing[] || sel === nothing) && return
        want = sel == "Taiko" ? "taiko" : "drums"
        want == eng.song.style || (session.style[] = want)
    end
    on(kon_tg.active) do v
        is_taiko(eng.song) || return                       # hidden for drum songs
        lock(() -> (eng.kon = v), eng.lock)
        save_setting!("taiko_kon", v)
        status[] = v ? L("Kon (linke Hand) klingt eine Nuance leiser und tiefer als Don.") : L("Don und Kon klingen gleich.")
    end
    function show_accents!()
        show_kon!(is_taiko(eng.song))
        k = is_taiko(eng.song) ? 2 : 1
        if style_menu.i_selected[] != k
            syncing[] = true
            style_menu.i_selected[] = k
            syncing[] = false
        end
        startswith(status[], HINT) && set_if_changed!(status, hint())
        acc_lb.text[] == timekeepers() || (acc_lb.text[] = timekeepers())
        k = something(findfirst(==(cymbal_accent_mode(eng.song)), ACCENT_MODES), 0)
        acc_menu.i_selected[] == k && return
        syncing[] = true
        acc_menu.i_selected[] = k                          # 0: accents set by hand, the prompt shows
        syncing[] = false
    end
    on(events(fig).keyboardbutton) do ev
        ev.action == Keyboard.press || return
        _, h = view_size()
        if ev.key == Keyboard.space
            play_stop!()
        elseif ev.key == Keyboard.escape
            popup[] === nothing ? select!(0) : (close_popup!(); status[] = hint())
        elseif ev.key in (Keyboard.enter, Keyboard.kp_enter)
            edit!(selected[])
        elseif ev.key in (Keyboard.page_down, Keyboard.page_up, Keyboard.home, Keyboard._end)
            target[] = ev.key == Keyboard.home ? 0.0f0 : ev.key == Keyboard._end ? maxscroll() :
                       clamp(target[] + (ev.key == Keyboard.page_down ? 0.85f0 : -0.85f0) * h, 0, maxscroll())
            scroll[] = target[]
            show_view!()
        end
    end

    laid = Ref{Any}(nothing)                               # what the score was last set for
    shown = Ref{Any}(nothing)                              # what the cursor was last drawn for
    song_seen = Ref{Any}(eng.song)
    sig = Ref(score_signature(eng.song))
    n = Ref(0)
    function tick!()
        n[] += 1
        if eng.song !== song_seen[]                        # another song was loaded: no bar selected
            song_seen[] = eng.song
            select!(0)
            scroll[] = 0; target[] = 0
            sig[] = score_signature(eng.song)
        elseif n[] % 8 == 0
            sig[] = score_signature(eng.song)
            session.cymbals[] === :keep && show_accents!()   # also when a choice changed nothing (no hi-hat, no ride)
        end
        w, h = view_size()
        key = (round(Int, w), sp[], sig[])
        if key != laid[] && w > 100
            laid[] = key
            relayout!(w)
            set_if_changed!(speed_lb.text, speed_text())
            shown[] = nothing
        end
        set_if_changed!(playbtn.label, eng.playing ? "■  Stop" : "▶  Play")
        round(Int, 100 * eng.speed) == speed_sl.value[] || set_close_to!(speed_sl, 100 * eng.speed)   # reset by a recording
        if abs(target[] - scroll[]) > 0.5                  # scroll along smoothly
            scroll[] += 0.18f0 * (target[] - scroll[])
            show_view!()
        end
        st = eng.playing ? eng.shown_step[] : -1
        cur = (st, eng.shown_seqpos[], eng.shown_pat[], eng.songmode, round(Int, h))
        cur == shown[] && return
        shown[] = cur
        bars = cur_sheet[].bars
        k = 0
        if st >= 0 && !isempty(bars)
            # song mode: the bar of the chain; pattern mode: the first bar with the pattern
            k = eng.songmode ? seq_bar(eng.seq, cur[2], length(bars)) :
                something(findfirst(b -> b.pat == cur[3], bars), 0)
        end
        if !(1 <= k <= length(bars))
            playbar[] = Rect2f(0, 0, 0, 0); cursor[] = Rect2f(0, 0, 0, 0)
            return
        end
        b = bars[k]
        playbar[] = bar_rect(b, sp[])
        cursor[] = step_rect(b, st, sp[])
        if follow.active[]                                 # keep the row that plays in the upper part
            want = clamp(row_scroll(b, view_size()[2]), 0, maxscroll())
            rowtop = -b.ytop
            visible = rowtop >= target[] && rowtop + (b.ytop - b.ybot) <= target[] + h
            (!visible || rowtop - target[] > 0.55f0 * h) && (target[] = want)
        end
        return
    end

    on(size_sl.value) do v
        sp[] = Float32(v)
    end
    # Printing: the sheet as a PDF in the export folder, opened in the PDF viewer, which prints it.
    # The notes get the size of the window (its staff space in pixels, halved, in points).
    on(printbtn.clicks) do _
        s = eng.song
        try
            paper = lowercase(string(get(load_settings(), "notation_paper", "a4"))) == "letter" ? :letter : :a4
            path = export_notation_pdf(joinpath(export_dir(), safe_song_name(s.name) * ".pdf"), s; paper, sp = sp[] / 2)
            status[] = open_file(path) ? L("Noten als PDF geschrieben und geöffnet: {1} – von dort drucken.", path) :
                       L("Noten als PDF geschrieben: {1}", path)
        catch e
            status[] = L("Export fehlgeschlagen: {1}", sprint(showerror, e))
        end
    end
    on(xmlbtn.clicks) do _
        s = eng.song
        try
            path = export_musicxml(joinpath(export_dir(), safe_song_name(s.name) * ".musicxml"), s)
            status[] = L("MusicXML geschrieben: {1}  ({2} Takte)", path, length(s.chain))
        catch e
            status[] = L("Export fehlgeschlagen: {1}", sprint(showerror, e))
        end
    end
    # Video of the sheet with the sound of the song, next to the WAV exports. The pictures are
    # drawn in a hidden window of their own; the task yields after each, so the windows stay alive.
    filming = Ref(false)
    on(vidbtn.clicks) do _
        filming[] && return
        has_ffmpeg() || return (status[] = L("ffmpeg ist auf dieser Plattform nicht verfügbar."))
        s = copy(eng.song)
        path = joinpath(export_dir(), safe_song_name(s.name) * ".mp4")
        filming[] = true
        status[] = L("Video: der Ton wird gerendert …")
        @async try
            sleep(0.05)
            secs = @elapsed notation_video(path, s, eng.kit; sp = sp[],
                                           progress = f -> (status[] = L("Video: {1} % (das Fenster bleibt bedienbar)", round(Int, 100 * f))))
            status[] = L("Video geschrieben: {1}  ({2} s)", path, round(Int, secs))
        catch e
            @error "notation video failed" exception = (e, catch_backtrace())
            status[] = L("Video fehlgeschlagen: {1}", sprint(showerror, e))
        finally
            filming[] = false
        end
    end
    function close!()
        lock(() -> (eng.speed = 1.0), eng.lock)            # the practice tempo ends with the window
        save_setting!("notation_size", Int(size_sl.value[]))
    end
    return fig, tick!, close!
end

"Opens the notation window for the song of `eng`. Returns the window."
function show_notation(eng::Engine, session)
    fig, tick!, close! = with_theme(() -> notation_figure(eng, session), DM_THEME)
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Noten")), fig)
    set_icon!(screen)
    @async begin
        warned = false
        while isopen(screen)
            try
                tick!()
            catch err
                warned || @error "notation window: tick failed" exception = (err, catch_backtrace())
                warned = true
            end
            sleep(1 / 60)
        end
        session.from_bar[] = 1                             # no hidden start bar once the window is gone
        close!()
    end
    return screen
end

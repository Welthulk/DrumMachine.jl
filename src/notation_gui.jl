# Notation window: the song as drum notation (see notation.jl), the whole song on one scrolling
# sheet with a cursor that follows the playback.

"Changes whenever the score of `song` would look different (checked a few times per second)."
function score_signature(song::Song)
    h = hash((song.name, song.bpm, song.swing, song.steps_per_beat, song.chain, LANG[]))
    for p in song.patterns
        h = hash(p.steps, hash(p.bpm, hash(p.grid, hash(p.orn, hash(p.cond, h)))))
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
    return Rect2f(b.stepx[s] - 0.1f0 * sp, b.ytop - 12.1f0 * sp, b.stepx[s+1] - b.stepx[s], 8.7f0 * sp)
end

"Scroll position (pixels from the top) that puts the row of bar `b` at the top, with a bit of the row before."
row_scroll(b::BarBox) = -b.ytop - 0.6f0 * (b.ytop - b.ybot)

"""
    notation_figure(eng, session) -> (fig, tick!, close!)

Builds the notation window for the song of `eng` (without displaying it). `tick!()` sets the
score again after a change of the song or of the window width, moves the cursor and scrolls
along.

A click on a bar selects it: the main window shows its pattern, and Play in song mode starts
there (while the song plays it jumps there right away). A click on the selected bar or Esc
takes the selection back. The window has its own Play button (it plays the song, so it switches
the main window to song mode), a tempo slider in percent for practising (`eng.speed`, the song
keeps its tempo) and a menu that sets the accents of hi-hat and ride in all patterns
(`cymbal_accents!`, done by the main window so that its undo covers it). The button *Video*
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
    HINT = L("Klick: Takt wählen (Pattern im Raster, Start für Play im Song-Modus) · Leertaste: Play/Stop · Mausrad: blättern")
    status = Observable(HINT)

    top = fig[1, 1] = GridLayout(tellwidth = false, halign = :left)
    Label(top[1, 1], L("NOTEN"), font = :bold, fontsize = 22, color = C_TEXT)
    playbtn = Button(top[1, 2], label = "▶  Play", width = 100, height = 34, buttoncolor = C_ACTIVE, labelcolor = C_BG,
                     buttoncolor_hover = C_LEVEL_H[2], labelcolor_hover = C_BG, labelcolor_active = C_BG, font = :bold)
    Label(top[1, 3], L("Tempo"), color = C_TEXT2, padding = (8, 0, 0, 0))
    speed_sl = Slider(top[1, 4], range = 50:5:150, startvalue = clamp(round(Int, 100 * eng.speed / 5) * 5, 50, 150), width = 110)
    speed_text() = string(round(Int, 100 * eng.speed), " %  ·  ", round(Int, eng.song.bpm * eng.speed), " BPM")
    speed_lb = Label(top[1, 5], speed_text(), color = C_TEXT, width = 120, halign = :left)
    Label(top[1, 6], "Hi-Hat/Ride", color = C_TEXT2)
    ACCENT_MODES = (:down, :up, :none)
    acc_opts = [L("Downbeat betont"), L("Upbeat betont"), L("gleich laut")]
    acc_menu = Menu(top[1, 7], options = acc_opts, default = nothing, prompt = L("eigene Betonung"), width = 165)
    Label(top[1, 8], L("Größe"), color = C_TEXT2, padding = (8, 0, 0, 0))
    size_sl = Slider(top[1, 9], range = 7:1:16, startvalue = size0, width = 90)
    Label(top[1, 10], L("Mitlaufen"), color = C_TEXT2)
    follow = Toggle(top[1, 11], active = true)
    vidbtn = Button(top[1, 12], label = "Video", width = 70, height = 30)
    xmlbtn = Button(top[1, 13], label = "MusicXML", width = 96, height = 30)
    printbtn = Button(top[1, 14], label = L("Drucken"), width = 84, height = 30)
    colgap!(top, 12)
    Label(fig[3, 1], status, color = C_TEXT2, fontsize = 13, halign = :left, tellwidth = false)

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
            status[] = HINT
        else
            session.goto_pat[] = bars[k].pat
            status[] = L("Takt {1} gewählt (Pattern {2}): Play im Song-Modus startet hier. Esc hebt die Wahl auf.", k, bars[k].pat)
        end
    end

    function relayout!(width)
        sh = sheet(eng.song; width, sp = sp[])
        cur_sheet[] = show_score!(sh)
        selected[] > length(sh.bars) && select!(0)
        show_selection!()
        scroll[] = clamp(scroll[], 0, maxscroll()); target[] = scroll[]
        show_view!()
    end

    on(events(fig).scroll) do (_, dy)
        target[] = clamp(target[] - 70 * Float32(dy), 0, maxscroll())
        scroll[] = target[]
        show_view!()
    end
    on(events(fig).mousebutton) do ev
        (ev.button == Mouse.left && ev.action == Mouse.press && is_mouseinside(ax.scene)) || return
        pos = mouseposition(ax.scene)
        k = findfirst(b -> b.x0 <= pos[1] < b.x1 && b.ybot <= pos[2] <= b.ytop, cur_sheet[].bars)
        k === nothing && return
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
    function show_accents!()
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
            select!(0)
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
            want = clamp(row_scroll(b), 0, maxscroll())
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

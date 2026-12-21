# Audio window: choose the sound card output (setting `audio_device`) and read the devices anew,
# for example after plugging in headphones or a mixer.

"""
    audio_figure(names, current; choose!, rescan!) -> (fig, refresh!)

Figure of the audio window. `names`: outputs (see `audio_outputs`), `current`: the chosen one
(`""` = system default). `choose!(name)` and `rescan!()` return a status text;
`refresh!(names, current, text)` shows a new device list.
"""
function audio_figure(names::Vector{String}, current::AbstractString; choose! = _ -> "", rescan! = () -> "")
    std = L("Standard (System)")
    opts(ns, cur) = (o = vcat([std], ns); isempty(cur) || cur in o || push!(o, cur); o)
    fig = hold_layout!(Figure(size = (640, 330), backgroundcolor = C_BG, fontsize = 14, figure_padding = 18))
    Label(fig[1, 1], L("Audio-Ausgang"), font = :bold, fontsize = 20, color = C_TEXT, halign = :left, tellwidth = false)
    panel!(fig[2, 1])
    g = fig[2, 1] = GridLayout(alignmode = Outside(16))
    menu = Menu(g[1, 1], options = opts(names, current), default = isempty(current) ? std : current,
                width = 420, direction = :down)
    rs = Button(g[1, 2], label = L("Neu suchen"), width = 130)
    info = Label(g[2, 1:2], "", color = C_TEXT2, halign = :left, justification = :left, tellwidth = false)
    Label(fig[3, 1], L("Kopfhörer oder Mischpult eingesteckt? „Neu suchen“ liest die Geräte neu ein, „Standard“ folgt dann dem Standardgerät des Systems. Ein MIDI-Ausgang wie „Microsoft GS Wavetable Synth“ ist ein Klangerzeuger von Windows: er klingt immer über das Standardgerät von Windows, nicht über diesen Ausgang."),
          color = C_TEXT2, fontsize = 13, halign = :left, justification = :left, word_wrap = true, tellwidth = false)
    rowgap!(fig.layout, 10)
    sync = Ref(false)
    function refresh!(ns, cur, text)
        sync[] = true
        try
            o = opts(ns, cur)
            o == menu.options[] || (menu.options[] = o)
            k = something(findfirst(==(isempty(cur) ? std : cur), o), 1)
            menu.i_selected[] == k || (menu.i_selected[] = k)
        finally
            sync[] = false
        end
        info.text[] = text
    end
    on(menu.selection) do sel
        (sel === nothing || sync[]) && return
        info.text[] = choose!(sel == std ? "" : String(sel))
    end
    on(_ -> (info.text[] = rescan!()), rs.clicks)
    release_layout!(fig)
    return fig, refresh!
end

"Status line of the audio window: the open output and its latency, or that none is open."
function audio_state(eng::Engine)
    eng.running || return L("Kein Audio-Ausgang offen.")
    dev = isempty(AUDIO_OPEN[]) ? L("Standard (System)") : AUDIO_OPEN[]
    return L("Offen: {1}  ·  Latenz {2} ms", dev, round(Int, 1000eng.clock.latency))
end

"""
    show_audio(eng) -> screen

Opens the audio window for the engine of the main window. Choosing an output saves it as
`audio_device` and opens it at once; *Neu suchen* lets PortAudio read the devices anew.
"""
function show_audio(eng::Engine)
    refresh = Ref{Any}(nothing)
    function apply!(rescan)
        try
            restart_audio!(eng; rescan)
            msg = audio_state(eng)
            want = audio_device_setting()
            isempty(want) || want == AUDIO_OPEN[] || (msg = L("Audio-Ausgang „{1}“ nicht gefunden, nehme den Standard.", want) * "  ·  " * msg)
            return msg
        catch e
            return L("Audio lässt sich nicht starten: {1}", sprint(showerror, e))
        end
    end
    choose!(name) = (save_setting!("audio_device", name); logev("audio device chosen"; device = isempty(name) ? "default" : name); apply!(false))
    rescan!() = (msg = apply!(true); @async refresh[](audio_outputs(), audio_device_setting(), msg); msg)
    fig, refresh! = with_theme(() -> audio_figure(audio_outputs(), audio_device_setting(); choose!, rescan!), DM_THEME)
    refresh[] = refresh!
    refresh!(audio_outputs(), audio_device_setting(), audio_state(eng))
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Audio")), fig)
    set_icon!(screen)
    return screen
end

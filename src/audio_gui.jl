# Audio window: choose the sound card output (setting `audio_device`), the audio buffer
# (`audio_latency`) and high priority (`prio`), and read the devices anew, for example after
# plugging in headphones or a mixer.

const LATENCY_OPTS = [20, 40, 60, 80, 100, 150, 200, 300, 500]   # audio buffer in ms

"""
    audio_figure(names, current; latency, prio, apis, api, choose!, rescan!, latency!, prio!, api!) -> (fig, refresh!)

Figure of the audio window. `names`: outputs (see `audio_outputs`), `current`: the chosen one
(`""` = system default), `latency`: the audio buffer in seconds, `prio`: high priority on.
`apis`: the sound systems to choose from as `key => label` (Windows, see `WIN_APIS`; empty: no such
menu), `api`: the key chosen. `choose!(name)`, `rescan!()`, `latency!(ms)`, `prio!(on)` and
`api!(key)` return a status text; `refresh!(names, current, text)` shows a new device list.
"""
function audio_figure(names::Vector{String}, current::AbstractString; latency::Real = 0.08, prio::Bool = false,
                      apis::Vector{Pair{String,String}} = Pair{String,String}[], api::AbstractString = "",
                      choose! = _ -> "", rescan! = () -> "", latency! = _ -> "", prio! = _ -> "", api! = _ -> "")
    std = L("Standard (System)")
    opts(ns, cur) = (o = vcat([std], ns); isempty(cur) || cur in o || push!(o, cur); o)
    fig = hold_layout!(Figure(size = (640, 460), backgroundcolor = C_BG, fontsize = 14, figure_padding = 18))
    Label(fig[1, 1], L("Audio-Ausgang"), font = :bold, fontsize = 20, color = C_TEXT, halign = :left, tellwidth = false)
    panel!(fig[2, 1])
    g = fig[2, 1] = GridLayout(alignmode = Outside(16))
    menu = Menu(g[1, 1], options = opts(names, current), default = isempty(current) ? std : current,
                width = 420, direction = :down)
    rs = Button(g[1, 2], label = L("Neu suchen"), width = 130)
    info = Label(g[3, 1:2], "", color = C_TEXT2, halign = :left, justification = :left, tellwidth = false)
    r2 = g[2, 1:2] = GridLayout(halign = :left, tellwidth = false)
    ms = round(Int, 1000latency)
    lat_ms = sort!(unique!(vcat(LATENCY_OPTS, ms)))               # a value typed into the settings file stays
    Label(r2[1, 1], L("Puffer"), halign = :right, color = C_TEXT2)
    lat_menu = Menu(r2[1, 2], options = ["$m ms" for m in lat_ms], default = "$ms ms", width = 100, direction = :down)
    Label(r2[1, 3], L("   Hohe Priorität"), halign = :right, color = C_TEXT2)
    prio_toggle = Toggle(r2[1, 4], active = prio)
    if !isempty(apis)                                             # Windows: which sound system opens the output
        Label(r2[1, 5], L("   Treiber"), halign = :right, color = C_TEXT2)
        k0 = something(findfirst(p -> first(p) == api, apis), 1)
        api_menu = Menu(r2[1, 6], options = last.(apis), default = last(apis[k0]), width = 130, direction = :down)
        api_now = Ref(k0)
        on(api_menu.i_selected) do k
            (k === nothing || k < 1 || k == api_now[]) && return
            api_now[] = k
            info.text[] = api!(first(apis[k]))
        end
    end
    Label(fig[3, 1], L("Knackt es? Größeren Puffer wählen (z. B. 150 ms) und die hohe Priorität einschalten, dazu im Hauptfenster die GC-Pause. Play/Stop und der Klick reagieren um den Puffer später. Beides wird gespeichert und gilt sofort."),
          color = C_TEXT2, fontsize = 13, halign = :left, justification = :left, word_wrap = true, tellwidth = false)
    Label(fig[4, 1], L("Kopfhörer oder Mischpult eingesteckt? „Neu suchen“ liest die Geräte neu ein, „Standard“ folgt dann dem Standardgerät des Systems. Ein MIDI-Ausgang wie „Microsoft GS Wavetable Synth“ ist ein Klangerzeuger von Windows: er klingt immer über das Standardgerät von Windows, nicht über diesen Ausgang."),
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
    lat_now = Ref(ms)
    on(lat_menu.i_selected) do k
        (k === nothing || k < 1 || lat_ms[k] == lat_now[]) && return
        lat_now[] = lat_ms[k]
        info.text[] = latency!(lat_ms[k])
    end
    on(a -> (info.text[] = prio!(a)), prio_toggle.active)
    release_layout!(fig)
    return fig, refresh!
end

"Status line of the audio window: the open output and its latency, or that none is open."
function audio_state(eng::Engine)
    eng.running || return L("Kein Audio-Ausgang offen.")
    dev = isempty(AUDIO_OPEN[]) ? L("Standard (System)") : AUDIO_OPEN[]
    isempty(AUDIO_API[]) || (dev *= " [" * AUDIO_API[] * "]")
    return L("Offen: {1}  ·  Latenz {2} ms", dev, round(Int, 1000eng.clock.latency))
end

"""
    show_audio(eng) -> screen

Opens the audio window for the engine of the main window. Choosing an output saves it as
`audio_device` and opens it at once; *Neu suchen* lets PortAudio read the devices anew. The buffer
(`audio_latency`) and the high priority (`prio`) are saved and applied at once as well; for these
two a playing song goes on after the short gap.
"""
function show_audio(eng::Engine)
    refresh = Ref{Any}(nothing)
    function apply!(rescan; keep = false)
        try
            restart_audio!(eng; rescan, keep)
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
    latency!(ms) = (save_setting!("audio_latency", ms / 1000); logev("audio buffer chosen"; ms); apply!(false; keep = true))
    function prio!(on)
        save_setting!("prio", on)
        on || delete!(ENV, "DRUMMACHINE_RT")              # switched off here: a start with --prio no longer decides
        ok = process_prio!(on)
        logev("priority chosen"; on, process = ok)
        # the audio thread takes its realtime priority when it starts (Linux); elsewhere nothing to reopen
        return prio_text(on, ok) * "\n" * (eng.running && eng.rt[] != rt_priority() ? apply!(false; keep = true) : audio_state(eng))
    end
    # Windows: the sound system to try first; the device list belongs to it, so it is read again
    function api!(key)
        save_setting!("audio_api", key); logev("audio api chosen"; api = key)
        msg = apply!(false; keep = true)
        # an output only the old driver has (MME's "Sound Mapper"): the default was taken and stays chosen
        eng.running && isempty(AUDIO_OPEN[]) && !isempty(audio_device_setting()) && save_setting!("audio_device", "")
        k = findfirst(p -> first(p) == key, WIN_APIS)             # the chosen one could not open it: the next one was taken
        k === nothing || AUDIO_API[] == last(WIN_APIS[k]) ||
            (msg = L("{1} kann diesen Ausgang nicht öffnen (Grund im Log), der andere Treiber wurde genommen.", last(WIN_APIS[k])) * "\n" * msg)
        @async refresh[](audio_outputs(), audio_device_setting(), msg)
        return msg
    end
    fig, refresh! = with_theme(DM_THEME) do
        audio_figure(audio_outputs(), audio_device_setting(); latency = audio_latency(), prio = prio_setting(),
                     apis = api_choices(), api = audio_api_setting(), choose!, rescan!, latency!, prio!, api!)
    end
    refresh[] = refresh!
    refresh!(audio_outputs(), audio_device_setting(), audio_state(eng))
    screen = display(GLMakie.Screen(; title = L("DrumMachine – Audio")), fig)
    set_icon!(screen)
    return screen
end

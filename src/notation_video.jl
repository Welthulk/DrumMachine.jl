# Video of the notation: the sheet of notation_gui.jl with the cursor running along, and the
# rendered song as sound (H.264 and AAC in an .mp4, through ffmpeg from FFMPEG_jll).

"""
    step_times(song, kit; countin = song.countin, repeats = song.repeats) -> (t, seqpos, step, total)

When each step of an export of `song` starts: `t[i]` in seconds from the beginning of the file
(see [`render_song`](@ref) without loop), `seqpos[i]` its bar in the sequence (the count-in bars
come first) and `step[i]` the step in the bar (0-based). `total` is the end of the last step.
The engine itself is asked, so swing, tempo changes and a pickup are in.
"""
function step_times(song::Song, kit::Kit; countin::Int = song.countin, repeats::Int = song.repeats)
    eng = Engine(copy(song), kit)
    start_offline!(eng; countin, repeats)
    a = offline_start(eng)                                 # first sample of the file
    t = Float64[]; seqpos = Int[]; step = Int[]
    while !eng.finished
        push!(t, (eng.next_step_at - a) / SR); push!(seqpos, eng.seqpos); push!(step, eng.step)
        do_step!(eng)
    end
    return t, seqpos, step, (eng.next_step_at - a) / SR
end

"""
    notation_video(path, song, kit; size = (1280, 720), fps = 30, sp = 12, bitrate = 192,
                   progress = nothing, kw...) -> path

Writes the notation of `song` as a video (.mp4: H.264 with AAC sound, plays on phones and in
messengers): the sheet as in the notation window, the cursor on the step that sounds, the sheet
scrolling along row by row. The sound is the export of the song (count-in, repeats, click as
set in the song; other keywords as for [`render_song`](@ref)), never a loop.

`size` in pixels (even numbers), `sp` the staff space in pixels (size of the notes), `bitrate`
of the sound in kbit/s. `progress(f)` is called with the share done, 0 to 1. Needs a display
(GLMakie renders the pictures in a hidden window) and ffmpeg.
"""
function notation_video(path::AbstractString, song::Song, kit::Kit; size::Tuple{Integer,Integer} = (1280, 720),
                        fps::Integer = 30, sp::Real = 12, bitrate::Integer = 192, progress = nothing,
                        countin::Int = song.countin, repeats::Int = song.repeats, kw...)
    has_ffmpeg() || error(L("ffmpeg ist auf dieser Plattform nicht verfügbar."))
    w, h = 2 .* cld.(Int.(size), 2)                        # H.264 with 4:2:0 needs even sides
    song = copy(song)
    y = render_song(song, kit; countin, repeats, kw..., loop = false)
    t, seqpos, step, total = step_times(song, kit; countin, repeats)
    nbars = length(song.chain)
    spf = Float32(sp)

    fig, ax, show_score!, playbar, cursor, count, foot = with_theme(DM_THEME) do
        fig = Figure(size = (w, h), backgroundcolor = C_BG, fontsize = 14, figure_padding = (10, 10, 6, 10))
        ax = Axis(fig[1, 1], backgroundcolor = C_PANEL)
        hidedecorations!(ax); hidespines!(ax)
        playbar = Observable(Rect2f(0, 0, 0, 0)); cursor = Observable(Rect2f(0, 0, 0, 0))
        poly!(ax, playbar; color = (C_ACTIVE, 0.09), strokewidth = 0)
        poly!(ax, cursor; color = (C_ACTIVE, 0.5), strokewidth = 0)
        show_score! = score_plots!(ax, Observable(spf))
        count = Observable((" ", Point2f(0, 0)))            # beat of the count-in, large, top right
        text!(ax, @lift([$count]); fontsize = 4.0f0 * spf, color = C_ACTIVE, font = :bold, align = (:right, :top))
        foot = Observable(" ")
        Label(fig[2, 1], song.name, color = C_TEXT2, fontsize = 15, halign = :left, tellwidth = false)
        Label(fig[2, 1], foot, color = C_TEXT2, fontsize = 15, halign = :right, tellwidth = false)
        rowgap!(fig.layout, 4)
        fig, ax, show_score!, playbar, cursor, count, foot
    end

    mkpath(dirname(abspath(path)))
    vid = tempname() * ".mp4"; wav = tempname() * ".wav"
    try
        io = Makie.VideoStream(fig; format = "mp4", framerate = fps, compression = 20, profile = "high",
                               pixel_format = "yuv420p", visible = false, px_per_unit = 1)
        vp = ax.scene.viewport[]
        vw, vh = Float32(vp.widths[1]), Float32(vp.widths[2])
        sh = show_score!(sheet(song; width = vw, sp = spf))
        maxscroll = max(0.0f0, sh.height[] - vh)
        scroll = 0.0f0; target = 0.0f0
        limits!(ax, 0, vw, -vh, 0)
        len = Base.size(y, 1) / SR
        n = ceil(Int, len * fps)
        ease = 1 - exp(-1 / (0.15f0 * fps))                 # the sheet follows with a time constant of 0.15 s
        shown = (-1, -1)
        for f in 0:n-1
            now = f / fps
            i = now < total ? searchsortedlast(t, now) : 0   # 0: pickup before step 1, or the decay
            cur = i == 0 ? (0, 0) : (seqpos[i], step[i])
            if cur != shown
                shown = cur
                k = cur[1] - countin                        # bar of the song, <= 0 in the count-in
                if i == 0 || k <= 0 || isempty(sh.bars)
                    playbar[] = Rect2f(0, 0, 0, 0); cursor[] = Rect2f(0, 0, 0, 0)
                    beat = i == 0 ? " " : string(cur[2] ÷ song.steps_per_beat + 1)
                    count[] = (beat, Point2f(vw - 2 * spf, -scroll - 0.4f0 * spf))
                    set_if_changed!(foot, i == 0 ? " " : L("Einzähler"))
                else
                    b = sh.bars[mod1(k, nbars)]
                    playbar[] = bar_rect(b, spf); cursor[] = step_rect(b, cur[2], spf)
                    count[][1] == " " || (count[] = (" ", count[][2]))
                    target = clamp(row_scroll(b, vh), 0.0f0, maxscroll)
                    set_if_changed!(foot, string(L("Takt {1}", mod1(k, nbars)), " / ", nbars, "   ·   ",
                                                 fmt_time(now), " / ", fmt_time(len)))
                end
            end
            if abs(target - scroll) > 0.5f0
                scroll += ease * (target - scroll)
                limits!(ax, 0, vw, -scroll - vh, -scroll)
            end
            Makie.recordframe!(io)
            progress === nothing || f % fps != 0 || progress(0.95 * f / n)
            yield()                                         # an open window stays alive meanwhile
        end
        save(vid, io)
        save_wave(wav, Wave(y, SR; bits = 32); bits = 32)   # float: no extra quantization step
        cmd = `$(FFMPEG_jll.ffmpeg()) -y -hide_banner -loglevel error -i $vid -i $wav -c:v copy -c:a aac -b:a $(bitrate)k -movflags +faststart $(String(path))`
        err = IOBuffer()
        p = Base.run(pipeline(ignorestatus(cmd); stdout = devnull, stderr = err))
        success(p) || error(L("ffmpeg-Fehler: {1}", strip(String(take!(err)))))
        progress === nothing || progress(1.0)
        logev("video exported"; path, song = song.name, kit = kit.name, seconds = round(len; digits = 1), frames = n, width = w, height = h)
    finally
        rm(vid; force = true); rm(wav; force = true)
    end
    return path
end

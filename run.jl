# Start:  julia -t auto --project=. run.jl            (main window)
#         julia -t auto --project=. run.jl --player   (only the setup player, for the stage)
#         ... run.jl --splash                         (with a small window while loading: the desktop icon)
# The program runs only once: a second start shows a notice and ends.
include(joinpath(@__DIR__, "src", "startup.jl"))        # DrumStart, before the package is loaded

if !DrumStart.claim_instance()
    DrumStart.notice(DrumStart.running_text())
    exit(0)
end

# Loading takes a few seconds; a minute or two after an update (also with the sysimage, which has
# the packages only), as DrumMachine is compiled again once: a dot every second shows that it is working.
# On stdout, so the start scripts' stderr filter (ALSA messages) is not involved; without a console
# nothing is printed. With --splash a small window says the same until the first window is there.
const LOADING = (done = Ref(false), lock = ReentrantLock(), splash = Ref{Any}(nothing))
loading_print(s) = try (print(stdout, s); flush(stdout)) catch end
let id = Base.identify_package("DrumMachine")
    inimage = id !== nothing && Base.root_module_exists(id)          # loaded with the sysimage
    fresh = id !== nothing && !inimage && isdefined(Base, :isprecompiled) && !Base.isprecompiled(id)
    msg = fresh ? DrumStart.text("DrumMachine wurde geändert und wird einmal neu übersetzt\n(ein bis zwei Minuten)",
                                 "DrumMachine was changed and is compiled again once\n(one to two minutes)") :
                  DrumStart.text("DrumMachine lädt", "DrumMachine is loading")
    loading_print(replace(msg, "\n" => " ") * " ")
    "--splash" in ARGS && (LOADING.splash[] = DrumStart.splash(msg * " …"))
end
atexit(() -> DrumStart.close_splash(LOADING.splash[]))
Threads.@spawn while !LOADING.done[]
    sleep(1)
    lock(() -> LOADING.done[] || loading_print("."), LOADING.lock)
end
try
    using DrumMachine
finally
    lock(() -> (LOADING.done[] = true; loading_print("\n")), LOADING.lock)
end
@async begin                                         # the first window is on screen: loading is over
    wait(DrumMachine.WINDOW_SHOWN)
    DrumStart.close_splash(LOADING.splash[])
end
"--player" in ARGS ? DrumMachine.player() : DrumMachine.run()

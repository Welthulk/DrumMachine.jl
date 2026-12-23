# Builds build/drummachine.so: GLMakie, PortAudio, WAV and DrumMachine itself compiled -> much
# faster startup.
#   julia tools/build_sysimage.jl        (takes 5 to 30 minutes, then ./start_drum.sh)
# Rebuild after package or Julia updates and after every change of DrumMachine (update, own
# change): Julia takes a package in the image from the image and does not read its source again.
# The start scripts detect all of this through build/manifest.key (tools/image_key.jl).
# --splash (start from the desktop icon): a small window says that the image is being built, and
# no other DrumMachine can be started meanwhile; exit code 2 if one is running already.
# Progress: PackageCompiler reports none, so the step (1 preparing, 2 trial run, 3 compiling) and the
# time are shown, in the window and at each step in the terminal, with the time the last build took
# on this computer (build/build.time) as the measure for the bar.
using Pkg, Logging
root = normpath(joinpath(@__DIR__, ".."))
include("image_key.jl")
include(joinpath(root, "src", "startup.jl"))
if "--splash" in ARGS
    if !DrumStart.claim_instance()
        DrumStart.notice(DrumStart.running_text())
        exit(2)
    end
end

mkpath(joinpath(root, "build"))
timefile = joinpath(root, "build", "build.time")     # seconds the last build took
before = try parse(Float64, strip(read(timefile, String))) catch; 0.0 end
started = time(); stage = Ref(1)
progress() = DrumStart.build_progress(stage[], time() - started, before)
building = nothing
if "--splash" in ARGS
    building = DrumStart.splash(last(progress()); percent = before > 0)      # closes with this process
    atexit(() -> DrumStart.close_splash(building))
end
show_progress() = DrumStart.splash_status!(building, progress()...)
function step!(n)                                    # a line in the terminal at each step
    stage[] = n
    println(join(split(last(progress()), '\n')[1:2], " "))
    show_progress()
end
ticker = Timer(_ -> show_progress(), 5; interval = 5)   # runs while the build waits for its processes

"Passes the log on and takes the steps of the build from PackageCompiler's messages."
struct StepLogger{L<:AbstractLogger} <: AbstractLogger
    inner::L
end
Logging.min_enabled_level(l::StepLogger) = Logging.min_enabled_level(l.inner)
Logging.shouldlog(l::StepLogger, args...) = Logging.shouldlog(l.inner, args...)
Logging.catch_exceptions(l::StepLogger) = Logging.catch_exceptions(l.inner)
function Logging.handle_message(l::StepLogger, level, message, args...; kwargs...)
    msg = string(message)
    startswith(msg, "PackageCompiler: Executing") && step!(2)
    msg == "PackageCompiler: Done" && step!(3)
    return Logging.handle_message(l.inner, level, message, args...; kwargs...)
end

step!(1)

key = image_key(root)                                # state the image is built from
keyfile = joinpath(root, "build", "manifest.key")

Pkg.activate(; temp = true)
Pkg.add("PackageCompiler")
using PackageCompiler

rm(keyfile; force = true)                            # no key while the image is being replaced
with_logger(StepLogger(current_logger())) do
    create_sysimage([:GLMakie, :PortAudio, :WAV, :DrumMachine];
                    project = root,
                    sysimage_path = joinpath(root, "build", "drummachine.so"),
                    precompile_execution_file = joinpath(@__DIR__, "precompile_workload.jl"))
end
close(ticker)
write(keyfile, key)
took = time() - started
write(timefile, string(round(took; digits = 1)))
println("Fertig nach $(max(1, round(Int, took / 60))) min: build/drummachine.so – Start mit ./start_drum.sh (Windows: start_drum.bat)")

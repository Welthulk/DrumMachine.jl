# Builds build/drummachine.so: GLMakie, PortAudio, WAV and DrumMachine itself compiled -> much
# faster startup.
#   julia tools/build_sysimage.jl        (takes a few minutes, then ./start_drum.sh)
# Rebuild after package or Julia updates and after every change of DrumMachine (update, own
# change): Julia takes a package in the image from the image and does not read its source again.
# The start scripts detect all of this through build/manifest.key (tools/image_key.jl).
# --splash (start from the desktop icon): a small window says that the image is being built, and
# no other DrumMachine can be started meanwhile; exit code 2 if one is running already.
using Pkg
root = normpath(joinpath(@__DIR__, ".."))
include("image_key.jl")
include(joinpath(root, "src", "startup.jl"))
if "--splash" in ARGS
    if !DrumStart.claim_instance()
        DrumStart.notice(DrumStart.running_text())
        exit(2)
    end
    building = DrumStart.splash(DrumStart.building_text())      # closes with this process
    atexit(() -> DrumStart.close_splash(building))
end

key = image_key(root)                                # state the image is built from
keyfile = joinpath(root, "build", "manifest.key")

Pkg.activate(; temp = true)
Pkg.add("PackageCompiler")
using PackageCompiler

mkpath(joinpath(root, "build"))
rm(keyfile; force = true)                            # no key while the image is being replaced
create_sysimage([:GLMakie, :PortAudio, :WAV, :DrumMachine];
                project = root,
                sysimage_path = joinpath(root, "build", "drummachine.so"),
                precompile_execution_file = joinpath(@__DIR__, "precompile_workload.jl"))
write(keyfile, key)
println("Fertig: build/drummachine.so – Start mit ./start_drum.sh (Windows: start_drum.bat)")

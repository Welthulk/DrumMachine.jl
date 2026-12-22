# Key of the sysimage build/drummachine.so: the exact Julia build and the package versions.
# Used by tools/build_sysimage.jl (writes build/manifest.key) and by start_drum.bat:
#   julia --project=. --startup-file=no tools/image_key.jl   exit code 0 = image current, 1 = missing or stale
# start_drum.sh compares with the same filter in awk.

"""
Key of the image: the exact Julia build, then Manifest.toml without DrumMachine's own entry and
without `project_hash` (only changes to other packages make the image stale).
"""
function image_key(manifest)
    io = IOBuffer()
    println(io, VERSION, "+", Base.GIT_VERSION_INFO.commit)
    skip = false
    for line in eachline(manifest)
        if startswith(line, "[[deps.DrumMachine]]")
            skip = true
            continue
        end
        startswith(line, "[") && (skip = false)
        skip || startswith(line, "project_hash") || println(io, line)
    end
    String(take!(io))
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = normpath(joinpath(@__DIR__, ".."))
    keyfile = joinpath(root, "build", "manifest.key")
    current = isfile(joinpath(root, "build", "drummachine.so")) && isfile(keyfile) &&
              replace(read(keyfile, String), "\r\n" => "\n") == image_key(joinpath(root, "Manifest.toml"))
    exit(current ? 0 : 1)
end

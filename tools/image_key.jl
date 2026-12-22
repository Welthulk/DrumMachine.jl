# Key of the sysimage build/drummachine.so: the exact Julia build, the package versions and
# DrumMachine's own source, which is in the image as well.
# Used by tools/build_sysimage.jl (writes build/manifest.key) and by the start scripts:
#   julia --project=. --startup-file=no tools/image_key.jl
# Exit code: 0 = image current, 1 = missing or stale (Julia or packages changed),
#            2 = only DrumMachine itself changed since the build (update or own change).
using SHA

"""
Packages part of the key: the exact Julia build, then Manifest.toml without DrumMachine's own entry
and without `project_hash`.
"""
function packages_key(manifest)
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

"""
Source part of the key: the folder (paths are compiled in), then Project.toml (the version) and
every file below src/ with its SHA-256. A package in the image is not read from its source again,
so any change here makes the image stale.
"""
function source_key(root)
    src = joinpath(root, "src")
    files = [replace(relpath(joinpath(dir, f), root), '\\' => '/') for (dir, _, fs) in walkdir(src) for f in fs]
    io = IOBuffer()
    println(io, normpath(root))
    for f in sort!(push!(files, "Project.toml"))
        println(io, bytes2hex(open(sha256, joinpath(root, f))), "  ", f)
    end
    String(take!(io))
end

"Line between the two parts of the key."
const SOURCE_MARK = "# DrumMachine\n"

image_key(root) = packages_key(joinpath(root, "Manifest.toml")) * SOURCE_MARK * source_key(root)

"State of the image built with key `built` now that the key is `now`: 0 current, 1 stale, 2 only the source changed."
function image_state(built::AbstractString, now::AbstractString)
    built = replace(built, "\r\n" => "\n")
    built == now && return 0
    part(k) = first(split(k, SOURCE_MARK; limit = 2))
    return occursin(SOURCE_MARK, built) && part(built) == part(now) ? 2 : 1
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = normpath(joinpath(@__DIR__, ".."))
    keyfile = joinpath(root, "build", "manifest.key")
    (isfile(joinpath(root, "build", "drummachine.so")) && isfile(keyfile)) || exit(1)
    exit(image_state(read(keyfile, String), image_key(root)))
end

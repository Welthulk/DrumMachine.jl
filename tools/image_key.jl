# Key of the sysimage build/drummachine.so: the exact Julia build and the package versions. The
# image has the packages only, so it stays current when DrumMachine itself changes (update). An
# image built with --full contains DrumMachine as well; its key also has DrumMachine's own source.
# Used by tools/build_sysimage.jl (writes build/manifest.key) and by the start scripts:
#   julia --project=. --startup-file=no tools/image_key.jl
# Exit code: 0 = image current, 1 = missing or stale (Julia or packages changed),
#            2 = only DrumMachine itself changed since the build (update or own change) and the
#                image contains it (built with --full, or by the versions 1.8.0 to 1.8.3).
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

"Source part of the key of an image without DrumMachine: its source does not matter."
const PACKAGES_ONLY = "not in the image\n"

"Key of the image for the state of `root`; `full`: the image contains DrumMachine itself."
image_key(root; full::Bool = true) =
    packages_key(joinpath(root, "Manifest.toml")) * SOURCE_MARK * (full ? source_key(root) : PACKAGES_ONLY)

"State of the image built with key `built` now that the key is `now`: 0 current, 1 stale, 2 only the source changed."
function image_state(built::AbstractString, now::AbstractString)
    built = replace(built, "\r\n" => "\n")
    built == now && return 0
    part(k) = first(split(k, SOURCE_MARK; limit = 2))
    (occursin(SOURCE_MARK, built) && part(built) == part(now)) || return 1
    return endswith(built, SOURCE_MARK * PACKAGES_ONLY) ? 0 : 2
end

if abspath(PROGRAM_FILE) == @__FILE__
    root = normpath(joinpath(@__DIR__, ".."))
    keyfile = joinpath(root, "build", "manifest.key")
    (isfile(joinpath(root, "build", "drummachine.so")) && isfile(keyfile)) || exit(1)
    exit(image_state(read(keyfile, String), image_key(root)))
end

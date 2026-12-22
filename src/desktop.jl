# Info window helpers: update the installed package or the git checkout, and put a start icon on the desktop
# (Linux: .desktop file, Windows: shortcut .lnk). The pure parts (texts of the files) are separate
# from writing them, so they can be tested on any system.

"""
    install_kind() -> Symbol

How DrumMachine is installed: `:registry` (added with `Pkg.add`, below `~/.julia/packages`), or
`:checkout` (a git checkout or `Pkg.develop`, updated with git).
"""
function install_kind()
    dir = pkgdir(@__MODULE__)
    dir === nothing && return :checkout
    any(d -> startswith(normpath(dir), normpath(joinpath(d, "packages")) * Base.Filesystem.path_separator), DEPOT_PATH) &&
        return :registry
    return :checkout
end

"Folder of the active Julia environment (the one DrumMachine was started with)."
project_dir() = dirname(something(Base.active_project(), joinpath(first(DEPOT_PATH), "environments", "v$(VERSION.major).$(VERSION.minor)", "Project.toml")))

"The Julia program of this process (without the sysimage of the running process)."
julia_exe() = joinpath(Sys.BINDIR, Base.julia_exename())

"""
    update_package() -> String

Updates DrumMachine and returns a message for the info window. An installed package: `Pkg.update`
in the active environment, in a separate Julia process (it also precompiles, so the next start is
fast). A git checkout: `git pull` (see `update_checkout`).
"""
function update_package()
    install_kind() === :checkout && return update_checkout(something(pkgdir(@__MODULE__), ""))
    code = """
        using Pkg
        Pkg.update("DrumMachine")
        v = [d.version for d in values(Pkg.dependencies()) if d.name == "DrumMachine"]
        print("\\nDM-VERSION ", isempty(v) ? "?" : string(only(v)))
        """
    out = IOBuffer()
    cmd = `$(julia_exe()) --startup-file=no --project=$(project_dir()) -e $code`
    ok = success(pipeline(cmd; stdout = out, stderr = out))
    text = String(take!(out))
    logev("update"; ok, before = string(pkgversion(@__MODULE__)))
    ok || return L("Update fehlgeschlagen: {1}", last(split(strip(text), '\n')))
    m = match(r"DM-VERSION (\S+)", text)
    new = m === nothing ? "?" : m[1]
    return new == string(pkgversion(@__MODULE__)) ? L("DrumMachine ist aktuell ({1}).", new) :
           L("Update auf {1} geladen, gilt ab dem nächsten Start.", new)
end

"""
    update_checkout(dir; git = Sys.which("git")) -> String

Updates the git checkout in `dir` with `git pull --ff-only` and returns a message: up to date, the
new version (from Project.toml) with the commit, or git's error (e.g. local changes in a file the
update touches; nothing is overwritten or merged). Without git, or if `dir` is no checkout, the
message says to use `git pull`. git never asks for a password here; it fails instead.
"""
function update_checkout(dir::AbstractString; git = Sys.which("git"))
    manual = L("Entwicklungsstand aus git ({1}): aktualisieren mit „git pull“.", home_path(dir))
    (git === nothing || !isdir(dir)) && return manual
    function run_git(args...)
        out = IOBuffer()
        cmd = addenv(`$git -C $dir $args`, "GIT_TERMINAL_PROMPT" => "0")
        ok = success(pipeline(cmd; stdout = out, stderr = out))
        return ok, strip(String(take!(out)))
    end
    ok, before = run_git("rev-parse", "--short", "HEAD")
    ok || return manual                                    # no git repository
    ok, text = run_git("pull", "--ff-only")
    after = last(run_git("rev-parse", "--short", "HEAD"))
    logev("update"; ok, kind = "git", before, after)
    if !ok
        lines = split(text, '\n')
        k = findfirst(l -> startswith(l, "error:") || startswith(l, "fatal:"), lines)
        return L("Update fehlgeschlagen: {1}", strip(lines[something(k, lastindex(lines))]))
    end
    version = try
        string(TOML.parsefile(joinpath(dir, "Project.toml"))["version"])
    catch
        "?"
    end
    stand = version * " (" * after * ")"
    return after == before ? L("DrumMachine ist aktuell ({1}).", stand) :
           L("Update auf {1} geladen, gilt ab dem nächsten Start.", stand)
end

"""
The `julia` the icon starts: the launcher found in `PATH` (with juliaup it stays valid after a Julia
update), else the Julia of this process.
"""
julia_launcher() = something(Sys.which(Sys.iswindows() ? "julia.exe" : "julia"), julia_exe())

"""
Julia code of the icon: runs the package's `run.jl`, wherever the package is at that time (an
installed package moves to another folder with every update). Written without double quotes, which
shortcuts and .desktop files would have to escape.
"""
const LAUNCH_CODE = "include(joinpath(dirname(dirname(Base.find_package(string(:DrumMachine)))), string(:run, '.', :jl)))"

"""
Arguments for julia that start the main window in the active environment through `run.jl`, which
lets the program run only once and, with `--splash`, shows a small window while it loads.
"""
launch_args() = ["-t", "auto", "--project=" * project_dir(), "-e", LAUNCH_CODE, "--", "--splash"]

"""
Start script of a git checkout that is its own environment (`start_drum.sh`, on Windows
`start_drum.bat`), or `nothing`. It starts with the sysimage and, with `--icon`, asks in a window
whether to build it when it is missing or stale.
"""
function start_script(dir = pkgdir(@__MODULE__), project::AbstractString = project_dir())
    (dir === nothing || install_kind() !== :checkout) && return nothing
    normpath(joinpath(project, "")) == normpath(joinpath(dir, "")) || return nothing
    f = joinpath(dir, Sys.iswindows() ? "start_drum.bat" : "start_drum.sh")
    return isfile(f) ? f : nothing
end

"Program and arguments the icon starts: the start script of a checkout, else julia with `launch_args`."
function launch_command()
    s = start_script()
    return s === nothing ? (julia_launcher(), launch_args()) : (s, ["--icon"])
end

"Quotes one argument for the `Exec` key of a .desktop file (freedesktop rules)."
desktop_quote(a::AbstractString) =
    occursin(r"[\s\"'\\$`;&|<>()*?#~=%]", a) ? "\"" * replace(a, r"([\"`$\\])" => s"\\\1") * "\"" : String(a)

"Text of the .desktop file that starts DrumMachine (Linux)."
function desktop_entry(julia::AbstractString, args::Vector{String}, icon::AbstractString)
    exec = join(desktop_quote.(vcat([julia], args)), ' ')
    exec = replace(exec, "%" => "%%")
    return """
        [Desktop Entry]
        Type=Application
        Name=DrumMachine
        Comment=$(L("Step-Sequencer zum Schlagzeug-Üben"))
        Exec=$exec
        Icon=$icon
        Terminal=false
        Categories=AudioVideo;Audio;Music;
        StartupWMClass=DrumMachine.jl
        """
end

"An .ico file holding one PNG (Windows Vista and later read PNG inside ICO)."
function ico_bytes(png::Vector{UInt8}, size::Integer)
    io = IOBuffer()
    write(io, UInt16(0), UInt16(1), UInt16(1))                     # reserved, type icon, 1 image
    b = UInt8(size >= 256 ? 0 : size)                               # 0 means 256
    write(io, b, b, UInt8(0), UInt8(0), UInt16(1), UInt16(32), UInt32(length(png)), UInt32(22))
    write(io, png)
    return take!(io)
end

"PowerShell text that writes the shortcuts `lnks` (Windows)."
function shortcut_script(lnks::Vector{String}, julia::AbstractString, args::Vector{String}, icon::AbstractString, workdir::AbstractString)
    q(s) = "'" * replace(s, "'" => "''") * "'"
    winarg(a) = occursin(r"[\s\"]", a) ? "\"" * replace(a, "\"" => "\\\"") * "\"" : a
    io = IOBuffer()
    println(io, "\$sh = New-Object -ComObject WScript.Shell")
    for l in lnks
        println(io, "\$s = \$sh.CreateShortcut(", q(l), ")")
        println(io, "\$s.TargetPath = ", q(julia))
        println(io, "\$s.Arguments = ", q(join(winarg.(args), ' ')))
        println(io, "\$s.IconLocation = ", q(icon))
        println(io, "\$s.WorkingDirectory = ", q(workdir))
        println(io, "\$s.WindowStyle = 7")                     # the console window starts minimized
        println(io, "\$s.Description = 'DrumMachine'")
        println(io, "\$s.Save()")
    end
    return String(take!(io))
end

"Desktop folder of the user on Linux (`xdg-user-dir DESKTOP`, else ~/Desktop), or `nothing`."
function linux_desktop_dir()
    d = try
        strip(read(`xdg-user-dir DESKTOP`, String))
    catch
        ""
    end
    isempty(d) && (d = joinpath(homedir(), "Desktop"))
    return isdir(d) && d != homedir() ? d : nothing
end

"""
    create_desktop_icon() -> String

Puts a start icon for DrumMachine on the desktop and in the program menu (Linux: .desktop file in
`~/.local/share/applications` and on the desktop; Windows: shortcut on the desktop and in the start
menu). The icon starts the program in the environment of this process (see `launch_command`).
Returns a message.
"""
function create_desktop_icon()
    julia, args = launch_command()
    png = joinpath(ICON_DIR, "drummachine_256.png")
    try
        if Sys.iswindows()
            ico = joinpath(data_dir(), "drummachine.ico")
            mkpath(dirname(ico)); write(ico, ico_bytes(read(png), 256))
            ps1 = joinpath(mktempdir(), "shortcut.ps1")
            folders = readlines(`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop'); [Environment]::GetFolderPath('Programs')"`)
            lnks = [joinpath(strip(f), "DrumMachine.lnk") for f in folders if !isempty(strip(f))]
            write(ps1, shortcut_script(lnks, julia, args, ico, project_dir()))
            Base.run(`powershell -NoProfile -ExecutionPolicy Bypass -File $ps1`)
            logev("desktop icon"; files = lnks)
            return L("Verknüpfung angelegt: {1}", join(lnks, ", "))
        elseif Sys.islinux() || Sys.isbsd()
            text = desktop_entry(julia, args, png)
            apps = joinpath(get(ENV, "XDG_DATA_HOME", joinpath(homedir(), ".local", "share")), "applications")
            files = [joinpath(apps, "drummachine-jl.desktop")]
            dd = linux_desktop_dir()
            dd === nothing || push!(files, joinpath(dd, "drummachine-jl.desktop"))
            for f in files
                mkpath(dirname(f)); write(f, text); chmod(f, 0o755)
            end
            if dd !== nothing && Sys.which("gio") !== nothing       # GNOME: allow starting it
                try Base.run(pipeline(`gio set $(files[end]) metadata::trusted true`; stderr = devnull)) catch end
            end
            logev("desktop icon"; files)
            return L("Desktop-Symbol angelegt: {1}", join(home_path.(files), ", "))
        else
            return L("Desktop-Symbol gibt es nur unter Linux und Windows.")
        end
    catch e
        @warn "desktop icon" exception = e
        return L("Desktop-Symbol ließ sich nicht anlegen: {1}", sprint(showerror, e))
    end
end

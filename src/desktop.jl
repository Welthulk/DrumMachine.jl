# Info window helpers: update the installed package, and put a start icon on the desktop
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

Updates DrumMachine in the active environment with `Pkg.update` in a separate Julia process
(it also precompiles, so the next start is fast) and returns a message for the info window. A git
checkout is not touched; the message says to use `git pull`.
"""
function update_package()
    install_kind() === :checkout &&
        return L("Entwicklungsstand aus git ({1}): aktualisieren mit „git pull“.", home_path(pkgdir(@__MODULE__)))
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
The `julia` the icon starts: the launcher found in `PATH` (with juliaup it stays valid after a Julia
update), else the Julia of this process.
"""
julia_launcher() = something(Sys.which(Sys.iswindows() ? "julia.exe" : "julia"), julia_exe())

"Arguments for julia that start the main window in the active environment."
launch_args() = ["-t", "auto", "--project=" * project_dir(), "-e", "using DrumMachine; DrumMachine.run()"]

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
menu). The icon starts Julia with the environment of this process. Returns a message.
"""
function create_desktop_icon()
    julia, args = julia_launcher(), launch_args()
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

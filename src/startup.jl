# Start helpers: only one running program, a notice window, and a small window while the program
# loads (start from the desktop icon). Only Base, no packages: run.jl includes this file before it
# loads DrumMachine, which takes seconds to minutes, so a second start is answered at once. The
# package includes it as well (DrumMachine.DrumStart) for starts that do not come through run.jl.
# Run as a program by the start scripts in icon mode (no terminal to ask in):
#   julia src/startup.jl --ask-image missing|stale|changed
# asks in a window whether to build the sysimage. Exit code 0 = yes, 1 = no, 2 = another
# DrumMachine is running (a notice was shown).
module DrumStart

"Language of the texts here: the choice stored by the program, else the system locale (as src/i18n.jl)."
function lang(env = ENV)
    try
        p = joinpath(get(env, "XDG_CONFIG_HOME", joinpath(homedir(), ".config")), "DrumMachine", "settings.toml")
        m = isfile(p) ? match(r"^language\s*=\s*\"(de|en)\""m, read(p, String)) : nothing
        m === nothing || return Symbol(m[1])
    catch
    end
    for var in ("LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE")
        v = get(env, var, "")
        isempty(v) || return startswith(lowercase(v), "de") ? :de : :en
    end
    return :en
end

"`de` or `en`, by `lang()`."
text(de::AbstractString, en::AbstractString) = lang() === :de ? de : en

"Lock file of the running program on Linux and macOS (holds its process id)."
lockfile() = joinpath(get(ENV, "XDG_RUNTIME_DIR", tempdir()), "drummachine-jl.pid")

"Process `pid` is running and is a Julia (Linux; elsewhere: is running)."
function julia_alive(pid::Integer)
    Sys.iswindows() && return false
    ccall(:kill, Cint, (Cint, Cint), pid, 0) == 0 || return false
    comm = "/proc/$pid/comm"                 # name of the program; the id may belong to another one by now
    return !isfile(comm) || startswith(read(comm, String), "julia")
end

const MUTEX = Ref{Ptr{Cvoid}}(C_NULL)        # Windows: held until the process ends
const MUTEX_NAME = "Local\\DrumMachine.jl"   # of the user's session
"Environment variable with the id of the process that holds the claim (set by `claim_instance`)."
const CLAIM_VAR = "DRUMMACHINE_INSTANCE"

"""
Another DrumMachine is running or starting. Windows: its named mutex exists. Elsewhere: `file`
holds the id of a live Julia process other than this one.
"""
function held_by_other(file::AbstractString = lockfile())
    @static if Sys.iswindows()
        h = ccall((:OpenMutexW, "kernel32"), Ptr{Cvoid}, (UInt32, Int32, Cwstring), 0x00100000, 0, MUTEX_NAME)   # SYNCHRONIZE
        h == C_NULL && return false
        ccall((:CloseHandle, "kernel32"), Int32, (Ptr{Cvoid},), h)
        return true
    else
        pid = try
            parse(Int, strip(read(file, String)))
        catch
            0
        end
        return pid > 0 && pid != getpid() && julia_alive(pid)
    end
end

"""
    claim_instance(file = lockfile()) -> Bool

`true` if no other DrumMachine is running or starting; this process then counts as the running one
(also `true` when it was claimed before in this process: run.jl claims, then the package asks
again). `false` otherwise. Windows: a named mutex of the session, which is gone with the process.
Elsewhere: `file` with the process id, removed at the end and valid only while that process is
alive, so a crash leaves nothing behind that blocks the next start.
"""
function claim_instance(file::AbstractString = lockfile())
    get(ENV, CLAIM_VAR, "") == string(getpid()) && return true
    held_by_other(file) && return false
    @static if Sys.iswindows()
        MUTEX[] = ccall((:CreateMutexW, "kernel32"), Ptr{Cvoid}, (Ptr{Cvoid}, Int32, Cwstring), C_NULL, 0, MUTEX_NAME)
    else
        try
            mkpath(dirname(file)); write(file, string(getpid()))
            atexit(() -> release_instance(file))
        catch
        end
    end
    ENV[CLAIM_VAR] = string(getpid())
    return true
end

"Gives the claim back (Windows does it by itself at the end of the process)."
function release_instance(file::AbstractString = lockfile())
    get(ENV, CLAIM_VAR, "") == string(getpid()) && delete!(ENV, CLAIM_VAR)
    Sys.iswindows() && return
    try
        strip(read(file, String)) == string(getpid()) && rm(file; force = true)
    catch
    end
    return
end

"""
    notice(msg; title = "DrumMachine")

Shows `msg` in a small window with OK and waits for it (Windows: message box; elsewhere zenity or
kdialog, if installed). Also printed, for a start from the terminal.
"""
function notice(msg::AbstractString; title::AbstractString = "DrumMachine")
    try println(msg) catch end
    try
        @static if Sys.iswindows()
            # MB_OK | MB_ICONINFORMATION | MB_SETFOREGROUND | MB_TOPMOST
            ccall((:MessageBoxW, "user32"), Int32, (Ptr{Cvoid}, Cwstring, Cwstring, UInt32), C_NULL, msg, title, 0x00050040)
        elseif Sys.which("zenity") !== nothing
            success(pipeline(`zenity --info --title=$title --text=$msg`; stderr = devnull))
        elseif Sys.which("kdialog") !== nothing
            success(pipeline(`kdialog --title $title --msgbox $msg`; stderr = devnull))
        end
    catch
    end
    return
end

"""
    ask(msg; title = "DrumMachine") -> Bool

Asks `msg` in a small window with Yes and No (Windows: message box; elsewhere zenity or kdialog).
`false` also when no window can be shown.
"""
function ask(msg::AbstractString; title::AbstractString = "DrumMachine")
    try
        @static if Sys.iswindows()
            # MB_YESNO | MB_ICONQUESTION | MB_SETFOREGROUND | MB_TOPMOST; IDYES = 6
            return ccall((:MessageBoxW, "user32"), Int32, (Ptr{Cvoid}, Cwstring, Cwstring, UInt32), C_NULL, msg, title, 0x00050024) == 6
        elseif Sys.which("zenity") !== nothing
            return success(pipeline(`zenity --question --no-wrap --title=$title --text=$msg`; stderr = devnull))
        elseif Sys.which("kdialog") !== nothing
            return success(pipeline(`kdialog --title $title --yesno $msg`; stderr = devnull))
        end
    catch
    end
    return false
end

"Text of the notice for a second start."
running_text() = text("DrumMachine läuft bereits oder wird gerade gestartet.",
                      "DrumMachine is already running or is just being started.")

"Question of the icon start about the sysimage; `kind`: \"missing\", \"changed\" (DrumMachine itself) or \"stale\"."
function image_question(kind::AbstractString)
    why = kind == "missing" ? text("Es gibt noch kein Sysimage. Mit ihm startet DrumMachine deutlich schneller.",
                                   "There is no sysimage yet. With it DrumMachine starts much faster.") :
          kind == "changed" ? text("Das Sysimage ist veraltet: DrumMachine wurde seit dem Bau geändert (Update).",
                                   "The sysimage is stale: DrumMachine was changed since it was built (update).") :
                              text("Das Sysimage ist veraltet: Julia oder Pakete wurden seit dem Bau geändert.",
                                   "The sysimage is stale: Julia or packages were changed since it was built.")
    return why * "\n\n" * text("Jetzt bauen? Das dauert einige Minuten, danach startet DrumMachine.\nBei Nein startet DrumMachine sofort, ohne Sysimage (langsamer).",
                               "Build it now? This takes a few minutes, then DrumMachine starts.\nWith No, DrumMachine starts at once, without the sysimage (slower).")
end

"Text of the window shown while the sysimage is built."
building_text() = text("Das Sysimage wird gebaut (einige Minuten) …\nDanach startet DrumMachine.",
                       "The sysimage is being built (a few minutes) …\nThen DrumMachine starts.")

"Program mode (see the top of this file). Returns the exit code."
function main(args)
    (length(args) == 2 && args[1] == "--ask-image") || return 1
    if !claim_instance()                     # held while the question is open
        notice(running_text())
        return 2
    end
    return ask(image_question(args[2])) ? 0 : 1
end

"PowerShell text of the loading window (Windows): `msg`, a running bar; closes when process `pid` is gone."
function splash_script(msg::AbstractString, title::AbstractString, pid::Integer)
    q(s) = "'" * replace(s, "'" => "''") * "'"
    text = join(q.(split(msg, '\n')), " + [Environment]::NewLine + ")
    return """
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        [System.Windows.Forms.Application]::EnableVisualStyles()
        \$f = New-Object System.Windows.Forms.Form
        \$f.Text = $(q(title))
        \$f.FormBorderStyle = 'FixedDialog'
        \$f.MaximizeBox = \$false
        \$f.MinimizeBox = \$false
        \$f.ShowInTaskbar = \$false
        \$f.StartPosition = 'CenterScreen'
        \$f.TopMost = \$true
        \$f.ClientSize = New-Object System.Drawing.Size(480, 120)
        \$f.BackColor = [System.Drawing.Color]::FromArgb(28, 28, 28)
        \$f.ForeColor = [System.Drawing.Color]::White
        \$l = New-Object System.Windows.Forms.Label
        \$l.Text = $text
        \$l.Font = New-Object System.Drawing.Font('Segoe UI', 11)
        \$l.TextAlign = 'MiddleCenter'
        \$l.Dock = 'Fill'
        \$p = New-Object System.Windows.Forms.ProgressBar
        \$p.Style = 'Marquee'
        \$p.MarqueeAnimationSpeed = 30
        \$p.Dock = 'Bottom'
        \$p.Height = 12
        \$f.Controls.Add(\$l)
        \$f.Controls.Add(\$p)
        \$t = New-Object System.Windows.Forms.Timer
        \$t.Interval = 1000
        \$t.Add_Tick({ if (-not (Get-Process -Id $pid -ErrorAction SilentlyContinue)) { \$f.Close() } })
        \$t.Start()
        [System.Windows.Forms.Application]::Run(\$f)
        """
end

"""
    splash(msg; title = "DrumMachine") -> process or nothing

Opens a small window with `msg` and a running bar in a process of its own (Windows: PowerShell;
elsewhere zenity, if installed), so it is drawn while Julia is busy loading. `close_splash` closes
it; it also closes by itself when this process ends. `nothing` if no window could be opened.
"""
function splash(msg::AbstractString; title::AbstractString = "DrumMachine")
    try
        @static if Sys.iswindows()
            ps1 = joinpath(mktempdir(), "loading.ps1")
            write(ps1, "﻿" * splash_script(msg, title, getpid()))       # the mark makes PowerShell read UTF-8
            cmd = `powershell -NoProfile -ExecutionPolicy Bypass -File $ps1`
            return run(pipeline(cmd; stdin = devnull, stdout = devnull, stderr = devnull); wait = false)
        else
            Sys.which("zenity") === nothing && return nothing
            # the pipe to its input stays open as long as this process lives: zenity closes at its end
            return open(pipeline(`zenity --progress --pulsate --no-cancel --auto-close --title=$title --text=$msg`; stderr = devnull), "w")
        end
    catch
        return nothing
    end
end

"Closes the window opened by `splash`."
function close_splash(p)
    p === nothing && return
    try
        kill(p)
    catch
    end
    return
end

end # module

if abspath(PROGRAM_FILE) == @__FILE__
    exit(DrumStart.main(ARGS))
end

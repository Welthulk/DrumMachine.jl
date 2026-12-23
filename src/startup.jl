# Start helpers: only one running program, a notice window, and a small window while the program
# loads (start from the desktop icon). Only Base, no packages: run.jl includes this file before it
# loads DrumMachine, which takes seconds to minutes, so a second start is answered at once. The
# package includes it as well (DrumMachine.DrumStart) for starts that do not come through run.jl.
# Run as a program by the start scripts in icon mode (no terminal to ask in):
#   julia src/startup.jl --ask-image missing|stale|changed
# asks in a window whether to build the sysimage. Exit code 0 = yes, 1 = no, 2 = another
# DrumMachine is running (a notice was shown). A "no" is remembered (build/no-image): the icon then
# starts without the question until the image is built with the start script's --build.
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
          kind == "changed" ? text("Das Sysimage ist veraltet: DrumMachine wurde seit dem Bau geändert (Update).\nDas neue Sysimage bleibt nach Updates von DrumMachine gültig.",
                                   "The sysimage is stale: DrumMachine was changed since it was built (update).\nThe new sysimage stays valid after updates of DrumMachine.") :
                              text("Das Sysimage ist veraltet: Julia oder Pakete wurden seit dem Bau geändert.",
                                   "The sysimage is stale: Julia or packages were changed since it was built.")
    return why * "\n\n" * text("Jetzt bauen? Das dauert je nach Rechner 5 bis über 30 Minuten, danach startet DrumMachine.\nBei Nein startet DrumMachine sofort, ohne Sysimage (der Start dauert einige Sekunden länger),\nund fragt nicht wieder. Später bauen: Startskript mit --build.",
                               "Build it now? This takes 5 to more than 30 minutes, depending on the computer, then DrumMachine starts.\nWith No, DrumMachine starts at once, without the sysimage (the start takes a few seconds longer),\nand does not ask again. Build it later: start script with --build.")
end

"""
    build_progress(step, elapsed, last) -> (percent, text)

What the window shows while the sysimage is built: `step` 1 to 3 (preparing, trial run of the
program, compiling), `elapsed` seconds since the start, `last` seconds the build took the last time
on this computer (0 = not known). `percent` is the share of that time, at most 99, or -1 without
it; the build itself reports no progress.
"""
function build_progress(step::Integer, elapsed::Real, last::Real)
    name = step <= 1 ? text("Vorbereiten", "preparing") :
           step == 2 ? text("Probelauf des Programms", "trial run of the program") :
                       text("Übersetzen, der längste Teil", "compiling, the longest part")
    m = floor(Int, elapsed / 60); l = max(1, round(Int, last / 60))
    since = last <= 0 ? text("Läuft seit $m min. Je nach Rechner dauert das 5 bis über 30 Minuten.",
                            "Running for $m min. This takes 5 to more than 30 minutes, depending on the computer.") :
           elapsed > last ? text("Läuft seit $m min, länger als beim letzten Mal ($l min).",
                                 "Running for $m min, longer than the last time ($l min).") :
                            text("Läuft seit $m min, beim letzten Mal waren es $l min.",
                                 "Running for $m min, the last time it took $l min.")
    percent = last > 0 ? clamp(round(Int, 100 * elapsed / last), 0, 99) : -1
    return percent, text("Das Sysimage wird gebaut: Schritt $step von 3, $name.",
                         "The sysimage is being built: step $step of 3, $name.") * "\n" * since * "\n" *
                    text("Danach startet DrumMachine.", "Then DrumMachine starts.")
end

"Program mode (see the top of this file). Returns the exit code."
function main(args)
    (length(args) == 2 && args[1] == "--ask-image") || return 1
    if !claim_instance()                     # held while the question is open
        notice(running_text())
        return 2
    end
    declined = joinpath(dirname(@__DIR__), "build", "no-image")
    isfile(declined) && return 1             # asked before and declined: no question at every start
    yes = ask(image_question(args[2]))
    try
        yes || (mkpath(dirname(declined)); write(declined, ""))    # tools/build_sysimage.jl removes it
    catch
    end
    return yes ? 0 : 1
end

"""
PowerShell text of the loading window (Windows): `msg`, a running bar; closes when process `pid` is
gone. Once a second it reads the file `status`, if there is one (see `splash_status!`): the first
line is the percentage of the bar (below 0: running bar), the other lines are the new text.
"""
function splash_script(msg::AbstractString, title::AbstractString, pid::Integer; status::AbstractString = "")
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
        \$f.ClientSize = New-Object System.Drawing.Size(480, $(max(120, 66 + 24 * (count('\n', msg) + 1))))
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
        \$s = $(q(status))
        \$t.Add_Tick({
            if (-not (Get-Process -Id $pid -ErrorAction SilentlyContinue)) { \$f.Close(); return }
            if (\$s -and (Test-Path -LiteralPath \$s)) {
                try {
                    \$x = [System.IO.File]::ReadAllLines(\$s, [System.Text.Encoding]::UTF8)
                    if (\$x.Length -ge 2) {
                        \$n = -1
                        if ([int]::TryParse(\$x[0], [ref]\$n) -and \$n -ge 0) {
                            \$p.Style = 'Continuous'
                            \$p.Value = [Math]::Min(\$n, 100)
                        } else {
                            \$p.Style = 'Marquee'
                        }
                        \$l.Text = (\$x[1..(\$x.Length - 1)] -join [Environment]::NewLine)
                    }
                } catch { }
            }
        })
        \$t.Start()
        [System.Windows.Forms.Application]::Run(\$f)
        """
end

"Windows: the file the window of `splash` reads its text and bar from (see `splash_status!`)."
const SPLASH_STATUS = Ref("")

"""
    splash(msg; title = "DrumMachine", percent = false) -> process or nothing

Opens a small window with `msg` and a running bar in a process of its own (Windows: PowerShell;
elsewhere zenity, if installed), so it is drawn while Julia is busy loading. `close_splash` closes
it; it also closes by itself when this process ends. `nothing` if no window could be opened.
`splash_status!` changes text and bar later; with `percent` the bar starts as one that fills.
"""
function splash(msg::AbstractString; title::AbstractString = "DrumMachine", percent::Bool = false)
    try
        @static if Sys.iswindows()
            dir = mktempdir()
            ps1 = joinpath(dir, "loading.ps1")
            SPLASH_STATUS[] = joinpath(dir, "status.txt")
            write(ps1, "﻿" * splash_script(msg, title, getpid(); status = SPLASH_STATUS[]))   # the mark makes PowerShell read UTF-8
            cmd = `powershell -NoProfile -ExecutionPolicy Bypass -File $ps1`
            return run(pipeline(cmd; stdin = devnull, stdout = devnull, stderr = devnull); wait = false)
        else
            Sys.which("zenity") === nothing && return nothing
            # the pipe to its input stays open as long as this process lives: zenity closes at its end
            bar = percent ? "--percentage=0" : "--pulsate"
            return open(pipeline(`zenity --progress $bar --no-cancel --auto-close --title=$title --text=$msg`; stderr = devnull), "w")
        end
    catch
        return nothing
    end
end

"""
    splash_status!(p, percent, msg)

New text `msg` and bar for the window `p` opened by `splash`: `percent` 0 to 99, below 0 leaves the
bar running. Windows: written to the file the window reads once a second; zenity: sent to its input.
"""
function splash_status!(p, percent::Integer, msg::AbstractString)
    p === nothing && return
    try
        @static if Sys.iswindows()
            isempty(SPLASH_STATUS[]) || write(SPLASH_STATUS[], string(percent, "\n", msg))
        else
            println(p, "# ", replace(msg, "\n" => "\\n"))
            percent >= 0 && println(p, min(percent, 99))     # 100 would close the window (--auto-close)
            flush(p)
        end
    catch                                                     # window closed by the user: nothing to update
    end
    return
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

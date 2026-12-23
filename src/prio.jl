# High priority from within the program: the setting `prio` (window "Audio …") does what
# `start_drum.sh --prio` and `start_drum.bat --prio` do at the start. Linux: nice for all threads
# and a realtime audio thread (see rt_priority), as far as the user's limits allow. Windows:
# priority class "high" for the process and "time critical" for the audio thread.

"`prio = true` in the settings file: high priority at every start."
prio_setting() = get(load_settings(), "prio", false) === true

const RLIMIT_NICE, RLIMIT_RTPRIO = Cint(13), Cint(14)            # Linux

"Soft limit `resource` of this process (Linux), `typemax(Int)` = unlimited; 0 on other systems."
function rlimit(resource::Integer)
    Sys.islinux() || return 0
    lim = Ref{NTuple{2,Culong}}((0, 0))                           # struct rlimit { rlim_cur, rlim_max }
    ccall(:getrlimit, Cint, (Cint, Ptr{NTuple{2,Culong}}), resource, lim) == 0 || return 0
    return Int(min(lim[][1], Culong(typemax(Int))))
end

"How far below 0 the user may set nice (RLIMIT_NICE), at most 15; 0 = not at all."
nice_allowed() = clamp(rlimit(RLIMIT_NICE) - 20, 0, 15)

"Realtime priority the user may give a thread: Linux RLIMIT_RTPRIO, at most 70; Windows 15 (\"time critical\", needs no rights); 0 = none."
rt_allowed() = Sys.iswindows() ? 15 : min(rlimit(RLIMIT_RTPRIO), 70)

"""
    process_prio!(on) -> Bool

High (`true`) or normal (`false`) priority for the running program. Linux: nice as low as the user
may set it, for every thread (nice is per thread there). Windows: priority class "high" or
"normal". `false` if the system does not allow it or has no such setting (macOS).
"""
function process_prio!(on::Bool)
    @static if Sys.iswindows()
        h = ccall((:GetCurrentProcess, "kernel32"), stdcall, Ptr{Cvoid}, ())
        return ccall((:SetPriorityClass, "kernel32"), stdcall, Cint, (Ptr{Cvoid}, UInt32), h,
                     on ? 0x00000080 : 0x00000020) != 0          # HIGH_PRIORITY_CLASS : NORMAL_PRIORITY_CLASS
    elseif Sys.islinux()
        n = on ? nice_allowed() : 0
        on && n == 0 && return false
        ok = false
        for t in readdir("/proc/self/task")
            tid = tryparse(Cuint, t)
            tid === nothing || (ok |= ccall(:setpriority, Cint, (Cint, Cuint, Cint), 0, tid, -n) == 0)
        end
        return ok
    else
        return false
    end
end

"Applies the setting `prio` at the start of the program; `true` if the priority was raised."
function apply_prio_setting!()
    prio_setting() || return false
    ok = process_prio!(true)
    logev("high priority from the settings"; process = ok, nice = nice_allowed(), rt = rt_allowed())
    return ok
end

"""
    prio_text(on, ok; linux, nice, rt) -> String

Status text after switching the high priority: what is in effect, or which rights are missing
(then three lines, the last one the commands that set them up).
`ok`: result of `process_prio!`; `nice` and `rt`: what the user may use on Linux.
"""
function prio_text(on::Bool, ok::Bool; linux::Bool = Sys.islinux(), nice::Integer = nice_allowed(),
                   rt::Integer = rt_allowed())
    on || return L("Normale Priorität.")
    if linux
        nice > 0 && rt > 0 && return L("Hohe Priorität: nice −{1}, Audio-Thread in Echtzeit ({2}).", nice, rt)
        setup = "\n" * L("Einmalig einrichten, dann neu anmelden:") * "\nsudo groupadd -f pipewire && sudo usermod -aG pipewire \$USER"
        nice > 0 || rt > 0 ||
            return L("Hohe Priorität nicht möglich: dem Benutzer fehlen die Rechte.") * setup
        return L("Hohe Priorität nur zum Teil (nice −{1}, Echtzeit {2}), es fehlen Rechte.", nice, rt) * setup
    end
    return ok ? L("Hohe Priorität für das Programm.") : L("Hohe Priorität lässt sich auf diesem System nicht setzen.")
end

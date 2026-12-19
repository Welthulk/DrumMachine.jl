# ALSA prints a line to stderr for every device configuration it cannot open while PortAudio
# scans the devices (rear, center_lfe, dmix, jack plugin, /dev/dsp …). Harmless, but it floods the
# terminal. PortAudio.jl hides these lines at start, but not during precompilation (Suppressor is
# off while generating output), so they appeared after every code change. A silent error handler
# in libasound (the alsa_jll library PortAudio and PortMidi use) drops them everywhere.
import alsa_jll

"ALSA error handler that ignores the message (the C side is variadic; the extra arguments are not read)."
alsa_silent(file::Cstring, line::Cint, func::Cstring, err::Cint, fmt::Cstring) = nothing

"""
    quiet_alsa!() -> Bool

Installs `alsa_silent` as libasound's error handler, so ALSA writes nothing to stderr.
`DRUMMACHINE_ALSA_DEBUG=1` keeps ALSA's messages (to diagnose an audio device). Only on Linux;
`false` if libasound is not available.
"""
function quiet_alsa!()
    @static if Sys.islinux()                    # no libasound elsewhere: the call is not even compiled
        alsa_jll.is_available() || return false
        get(ENV, "DRUMMACHINE_ALSA_DEBUG", "") in ("1", "true") && return false
        h = @cfunction(alsa_silent, Cvoid, (Cstring, Cint, Cstring, Cint, Cstring))
        ccall((:snd_lib_error_set_handler, alsa_jll.libasound), Cint, (Ptr{Cvoid},), h)
        return true
    else
        return false
    end
end

quiet_alsa!()              # during precompilation: before PortAudio scans the devices
__init__() = quiet_alsa!() # at every start: later scans (opening a stream, MIDI devices)

#!/usr/bin/env bash
# Starts the DrumMachine GUI from the project directory, no matter where the script is called from.
#   ./start_drum.sh            start (with build/drummachine.so, if present; asks to build it if not)
#   ./start_drum.sh --build    build sysimage for faster startup (takes 5 to more than 30 minutes), then start
#   ./start_drum.sh --no-image start without sysimage (no questions; e.g. to rule out a stale image)
#   ./start_drum.sh --player   only the setup player (for the stage), always with --prio
#   ./start_drum.sh --prio     high priority: nice up to -15, realtime audio thread (if allowed)
#   ./start_drum.sh --icon     start from the desktop icon: questions and notices in windows
#   ./start_drum.sh --help     list the options; options can be combined
cd "$(dirname "$(readlink -f "$0")")" || exit 1

img=build/drummachine.so
julia_cmd=(julia -t auto --project=.)
# stderr is filtered below (a pipe): keep Julia's colours in the terminal
[ -t 2 ] && julia_cmd+=(--color=yes)

# ALSA prints a line for every audio device configuration it cannot open while PortAudio scans
# the devices. The program silences ALSA itself, but not with the sysimage: PortAudio is in the
# image and scans at Julia's start, before DrumMachine's code runs. So drop these lines here. DRUMMACHINE_ALSA_DEBUG=1 shows them (to diagnose a sound card).
quiet_alsa() {
    if [ "${DRUMMACHINE_ALSA_DEBUG:-}" = 1 ]; then
        "$@"
    else
        # the filter ignores Ctrl+C, so Julia's messages on exit still get through
        "$@" 2> >(trap '' INT; exec grep --line-buffered -v '^ALSA lib ' >&2)
    fi
}

# State of the image, from tools/image_key.jl (compares with build/manifest.key, written by
# tools/build_sysimage.jl): 0 = current, 1 = missing or stale (Julia or packages changed; a sysimage
# only loads in the Julia that built it), 2 = only DrumMachine itself changed since the build and
# the image contains it (built with --full or by the versions 1.8.0 to 1.8.3); a new build has the
# packages only and stays current after updates.
state=
image_state() {
    "${julia_cmd[@]}" --startup-file=no tools/image_key.jl
    state=$?
}

build_image() {
    state=
    echo "Baue Sysimage $img (dauert 5 bis über 30 Minuten) …"
    local opt=(); [ "$gui" = 1 ] && opt=(--splash)      # icon: a window says that it is being built
    quiet_alsa "${julia_cmd[@]}" tools/build_sysimage.jl "${opt[@]}"
    case $? in
        0) echo "Sysimage fertig." ;;
        2) [ "$gui" = 1 ] && exit 0 ;;&                  # another DrumMachine is running (notice shown)
        *) echo "Sysimage konnte nicht gebaut werden – Start ohne Image."; return 1 ;;
    esac
}

# ask yes/no; default: no. $1: question for the terminal (only if it is interactive), $2: what is
# wrong with the image (missing | stale | changed) for the window of the icon start
ask() {
    if [ "$gui" = 1 ]; then
        "${julia_cmd[@]}" --startup-file=no src/startup.jl --ask-image "$2"
        local r=$?
        [ "$r" = 2 ] && exit 0                           # another DrumMachine is running (notice shown)
        return "$r"
    fi
    [ -t 0 ] || return 1
    read -r -p "$1 [j/N] " a
    case "$a" in [jJyY]*) return 0 ;; *) return 1 ;; esac
}

usage() {
    cat <<'HELP'
Aufruf: ./start_drum.sh [Optionen]

  (ohne)        Start mit Sysimage build/drummachine.so, falls vorhanden und aktuell;
                fehlt es oder ist es veraltet, wird gefragt, ob es gebaut werden soll
  --build       Sysimage neu bauen (5 bis über 30 Minuten), danach starten
  --no-image    ohne Sysimage starten, keine Rückfragen (langsamerer Start)
  --player      nur den Setup-Player starten (für die Bühne), immer mit --prio
  --icon        Start über das Desktop-Symbol: Fragen und Hinweise als Fenster
  --prio        hohe Priorität: Programm mit nice bis -15, Audio-Thread in Echtzeit
                (braucht einmalig: sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER,
                dann neu anmelden; ohne die Rechte Start mit normaler Priorität)
  -h, --help    diese Hilfe

Optionen lassen sich kombinieren, z. B. ./start_drum.sh --no-image --player
HELP
}

build=0; noimage=0; prio=0; gui=0; args=()
for a in "$@"; do
    case "$a" in
        -h|--help) usage; exit 0 ;;
        --build) build=1 ;;
        --no-image) noimage=1 ;;
        --prio) prio=1 ;;
        --icon) gui=1; args+=(--splash) ;;       # run.jl: a small window while loading
        --player) prio=1; args+=("$a") ;;       # the player always runs with realtime priority
        *) args+=("$a") ;;                       # other options, passed on to run.jl
    esac
done

# --prio: use what the system allows (RLIMIT_NICE, RLIMIT_RTPRIO); never needs root at start
launch=()
if [ "$prio" = 1 ]; then
    e=$(ulimit -e); r=$(ulimit -r)
    nice_ok=0; rt_ok=0
    if [ "$e" = unlimited ] || [ "$e" -gt 20 ]; then
        n=$([ "$e" = unlimited ] && echo 15 || echo $(( e - 20 )))
        [ "$n" -gt 15 ] && n=15
        launch=(nice -n "-$n"); nice_ok=1
        echo "Hohe Priorität: nice -$n"
    fi
    if [ "$r" = unlimited ] || [ "$r" -gt 0 ]; then
        rp=$([ "$r" = unlimited ] && echo 70 || echo "$r")
        [ "$rp" -gt 70 ] && rp=70
        export DRUMMACHINE_RT="$rp"; rt_ok=1
        echo "Echtzeit-Priorität für den Audio-Thread: $rp"
    fi
    if [ "$rt_ok" = 0 ]; then              # also with nice: the audio thread needs rtprio
        if [ "$nice_ok" = 0 ]; then
            echo "Hohe Priorität nicht möglich: dem Benutzer fehlen die Rechte (nice/rtprio = 0)."
        else
            echo "Keine Echtzeit-Priorität für den Audio-Thread: dem Benutzer fehlen die Rechte (rtprio = 0)."
        fi
        if getent group pipewire > /dev/null || grep -qs '^@pipewire.*rtprio' /etc/security/limits.d/*; then
            echo "Einmalig einrichten:  sudo groupadd -f pipewire && sudo usermod -aG pipewire $USER"
            echo "und danach ab- und wieder anmelden."
        else
            echo "Einmalig einrichten: Gruppe mit rtprio/nice in /etc/security/limits.d anlegen (z. B. audio)."
        fi
        echo "Audio-Thread mit normaler Priorität."
    fi
fi

run() {
    quiet_alsa exec "${launch[@]}" "${julia_cmd[@]}" "$@" run.jl "${args[@]}"
}

if [ "$noimage" = 1 ]; then
    echo "Start ohne Sysimage (--no-image)."
    run
fi

if [ "$build" = 1 ]; then
    build_image
elif [ ! -f "$img" ]; then
    echo "Kein Sysimage gefunden ($img). Ohne Image dauert jeder Start deutlich länger."
    ask "Jetzt einmalig bauen (5 bis über 30 Minuten)?" missing && build_image
else
    image_state
    if [ "$state" != 0 ]; then
        if [ "$state" = 2 ]; then
            echo "Sysimage gefunden, aber DrumMachine wurde seit dem Bau geändert (Update oder eigene Änderung)."
        else
            echo "Sysimage gefunden, aber veraltet: Julia oder Pakete wurden geändert, oder es stammt von einer Version vor 1.8.0."
        fi
        if ask "Neu bauen (5 bis über 30 Minuten)?" "$([ "$state" = 2 ] && echo changed || echo stale)"; then
            build_image
        else
            echo "Start ohne Image (neu bauen mit ./start_drum.sh --build)."
            run
        fi
    fi
fi

[ -n "$state" ] || image_state                  # after a build: check what was built
if [ "$state" = 0 ]; then
    echo "Sysimage gefunden: $img ($(date -r "$img" '+%d.%m.%Y %H:%M'))"
    run --sysimage="$img"
fi
echo "Start ohne Sysimage."
run

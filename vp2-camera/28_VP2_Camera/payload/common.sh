# common.sh - what the scripts of mod 28 share. Not a program: the others read it in.
# NACU_ROOT, NACU_TMP: a folder that stands for / and one for /tmp, only for tests on a PC (empty on the NAC), as in the author's scripts.
# Every program that is started costs time while the NAC starts, and the camera waits for us: so many files in one call, and the shell itself where it can.
R=${NACU_ROOT:-}; T=${NACU_TMP:-/tmp}
ID=28-vp2-camera
D=$R/opt/nac-unchained/features/$ID; ST=$D/state
RUN=$R/run/nacu28                                # in memory, gone with every restart: what this start has switched on
CONF=$R/etc/better_camera.conf                   # the libraries look for their settings only here. Ours is a link to $RUN/better_camera.conf
SYSD=$R/etc/systemd/system; WANTS=$SYSD/oip-cpi-mandatory.target.wants
UNITS="nacu28-camera.service nacu28-guard.service"
Q=mnt/mmc_ovip/media/datastore/ui/HMIApplications/Vehicle/DriveHMILib/qml/DriveHMILib           # where the camera pages lie
PAGES="DRIVE_0158SkinLogic.qml DRIVE_0166SkinLogic.qml DRIVE_0167SkinLogic.qml DRIVE_3644SkinLogic.qml DRIVE_3783SkinLogic.qml"
# the NAC's program (its unit), our library in it, the NAC's rule for a crash of it
PROGRAMS="ovip-parking-aid:libbetter_camera.so:6 ovip-sys-veh-drive-app:libbetter_camera_drive.so:3 ovip-sys-hmi-uifwkappprocess:libbetter_camera_hmi.so:3"

part() { unit=${1%%:*} rule=${1##*:} lib=${1#*:}; lib=${lib%:*}; }                              # one of PROGRAMS
is_there() { [ -e "$1" ] || [ -L "$1" ]; }       # a link that leads nowhere counts too
names_in() { names=; while read -r s n; do [ -z "$n" ] || names="$names $n"; done <"$1"; }      # LIST ("sum  name" lines)
wrong_sums() {                                   # DIR LIST: which files of LIST, seen from DIR, do not have their sum
    [ -s "$2" ] || { echo "the list ${2##*/}"; return; }
    names_in "$2"
    # shellcheck disable=SC2086
    ( cd "$1" 2>/dev/null && md5sum $names </dev/null 2>/dev/null ) |
        awk '!l { sub(/^\*/, "", $2); have[$2] = $1; next } NF == 2 { n++; if (have[$2] != $1) printf "%s ", $2 } END { if (!n) printf "an empty list " }' - l=1 "$2"
}
# Two firmwares, each with its own lists and its own page DRIVE_0158: V is what their names end with, nothing for 44.07.33.32
FIRMWARES="44.07.33.32 or 44.06.44.22" V=
which_firmware() {                               # DIR: V for the lists in DIR that fit ALL programs of this NAC, so a mix of two firmwares is none. If none fits: w = what is wrong
    w=
    for V in '' -44.06.44.22; do
        off_by=$(wrong_sums "$R/" "$1/programs$V.md5")
        [ -n "$off_by" ] || { w=; return 0; }
        [ -n "$w" ] && [ ${#off_by} -ge ${#w} ] || w=$off_by          # of the firmware that is nearest
    done
    V=; return 1
}
page() { if [ -f "$D/pages$V/$1" ]; then echo "$D/pages$V/$1"; else echo "$D/pages/$1"; fi; }           # NAME: our page for this firmware
known_programs() {                               # the ones the libraries were made for (V: which firmware)? By size and date, and only when those changed by their sums
    [ -s "$D/programs.md5" ] || return 1
    names_in "$D/programs.md5"
    # shellcheck disable=SC2086
    ( cd "$R/" && ls -l $names 2>&1 ) >"$T/nacu28.seen"
    for V in '' -44.06.44.22; do cmp -s "$T/nacu28.seen" "$D/programs$V.seen" && return 0; done
    which_firmware "$D" || return 1
    rm -f "${D:?}"/programs*.seen; cp "$T/nacu28.seen" "$D/programs$V.seen" 2>/dev/null
    return 0
}
laid() { awk -v q="/$Q/" 'index($5, q) == 1 { print substr($5, length(q)+1) }' "$R/proc/self/mountinfo" 2>/dev/null; }          # over which camera pages is another file laid?
ask() {                                          # PROPERTY UNIT...: its value for each unit, one line each, in this order
    what=$1; shift
    systemctl show --no-pager -p "$what" "$@" 2>/dev/null | sed -n "s/^$what=//p"
}
pid_of() {                                       # UNIT: its main process while it runs
    po=$(ask MainPID "$1.service")
    case $po in ''|0|*[!0-9]*) ;; *) [ ! -d "$R/proc/$po" ] || echo "$po" ;; esac
}
foreign() {                                      # what is left of better_camera's own installer, or any other settings file at that place
    for fo in "$SYSD"/ovip-*.service.d/10-better-camera.conf "$R"/usr/lib/ovip/Vehicle/libbetter_camera*.so; do [ ! -e "$fo" ] || printf '%s ' "${fo#"$R"}"; done
    ! is_there "$CONF" || [ "$(readlink "$CONF" 2>/dev/null)" = "$RUN/better_camera.conf" ] || printf '%s ' "${CONF#"$R"}"
}
mod_08() { m8=$R/opt/nac-unchained/features/08-rear-camera; [ -d "$m8" ] && [ ! -e "$m8/DISABLED" ] && [ ! -e "$m8/state/tripped" ]; }      # is it on?
words() { awk -F'"' '/^WORDS="[^"]*"/ { w = $2 } END { print w }' "$D/config" 2>/dev/null; }    # the last line WORDS="..."
between() { case $1 in ''|-|*[!0-9-]*|?*-*) return 1 ;; esac; [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }          # VALUE FROM TO
wrong_word() {                                   # WORDS: the first one that is wrong. The ranges are those of better_camera's guide
    case $1 in '') echo "there is no line WORDS=\"...\""; return ;; *[!a-z0-9_=.\ -]*) echo "only a-z 0-9 _ = . - and spaces"; return ;; esac
    for w in $1; do
        v=${w#*=}
        case $w in
            fullscreen=[012]|rcas_taps=[23]|double_click_camera=[01]|split=[01]|light_360=[01]|trace=[01]) ;;
            shader=stock|shader=sharp|shader=bicubic|shader=fast|shader=easu|range=off|range=limited) ;;
            deinterlace=stock|deinterlace=off|deinterlace=low|deinterlace=medium|deinterlace=high) ;;
            rcas=*|denoise=*) between "$v" 0 100 || { echo "$w"; return; } ;;
            contrast=*|vibrance=*) between "$v" -50 100 || { echo "$w"; return; } ;;
            black=*) between "$v" 0 30 || { echo "$w"; return; } ;;
            double_click_ms=*) between "$v" 150 2000 || { echo "$w"; return; } ;;
            *) echo "$w"; return ;;
        esac
    done
}

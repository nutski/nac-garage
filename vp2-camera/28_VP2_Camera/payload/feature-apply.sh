#!/bin/sh
# feature-apply.sh [--status] - mod 28 (version 1.1, 31.12: + 44.06.44.22): what it has in /etc is as it should be, or it is gone (switched off, switched off by its guard, other
# programs than the libraries were made for). Run by install.sh and uninstall.sh, and by nac-unchained.service at every start.
#   in /etc: two units and their links in oip-cpi-mandatory.target.wants, the link better_camera.conf, and through the shared list of the
#   framework (preload-sync.sh) one library in each of three programs. The list names them in /run/nacu28: only camera-boot.sh leads them from
#   there to our libraries, at every start anew. Until then they lead into the folder "none", to files that are no libraries: the NAC's loader
#   leaves those out, and the program starts as the NAC made it.
# Switched off by hand (the file DISABLED, as Garage's switch writes it): what the guard has noted is forgotten, so off and on again is a new try. Not when
# Garage's recovery has switched it off (the word "recovery" in DISABLED): what comes back after that comes back as it was.
# --status only reports. The lines with !! are what is wrong. Exit code 0: everything asked for is done.
. "$(dirname "$0")/common.sh" || exit 1
changed=0 bad=0
say() { echo "$ID: $*"; }
fail() { echo "$ID: !! $*"; bad=1; }
rw() { [ $changed = 1 ] || mount -o remount,rw / 2>/dev/null; changed=1; }
put() {                                          # FROM TO: whole or not at all
    cmp -s "$1" "$2" && return
    rw; if cp "$1" "$2.nacu28-new" && chmod 644 "$2.nacu28-new" && mv -f "$2.nacu28-new" "$2"; then say "installed $2"; else rm -f "${2:?}.nacu28-new"; fail "cannot write $2"; fi
}
link() {                                         # TO NAME
    [ "$(readlink "$2" 2>/dev/null)" = "$1" ] && return
    ! is_there "$2" || { fail "$2 is there, and it is not ours"; return; }
    rw; if ln -s "$1" "$2"; then say "linked $2"; else fail "cannot make the link $2"; fi
}
gone() { is_there "$1" || return; rw; rm -f "${1:?}"; if is_there "$1"; then fail "cannot remove $1"; else say "removed $1"; fi; }

off=
if [ -e "$D/DISABLED" ]; then
    off="switched off" by=; read -r by rest <"$D/DISABLED"
    [ "$1" = --status ] || [ "$by" = recovery ] || rm -f "${ST:?}/tripped" "${ST:?}/pending" "${ST:?}/forced" "${ST:?}/on" "${ST:?}/crashed"
elif [ -e "$ST/tripped" ]; then off="switched off by its guard ($(cat "$ST/tripped"))"
fi

if [ "$1" = --status ]; then
    say "state: ${off:-on}"
    W=$(words); w=$(wrong_word "$W"); say "  settings: $W"
    [ -z "$w" ] || say "  $([ -n "$off" ] || echo "!! ")wrong in $D/config: $w. The camera stays the NAC's own until it is put right"
    if [ -f "$RUN/applied" ]; then
        say "  this start: on ($(cat "$RUN/applied"))"
        b=$(ask InactiveExitTimestampMonotonic nacu28-camera.service) e=$(ask ActiveEnterTimestampMonotonic nacu28-camera.service)
        case ${b:-x}${e:-x} in *[!0-9]*) ;; *) say "  the camera program had to wait $(((e-b)/1000)) ms for this mod, until $((e/1000)) ms after the start" ;; esac
        for x in $PROGRAMS; do
            part "$x"; p=$(pid_of "$unit")
            if [ -z "$p" ]; then say "  $unit: does not run"
            elif grep -q "/$lib" "$R/proc/$p/maps" 2>/dev/null; then say "  $unit: has $lib"
            else say "  !! $unit: runs without $lib"; fi
        done
    else say "  this start: the NAC's own camera"; fi
    say "  starts in a row that were not confirmed as good: $(cat "$ST/pending" 2>/dev/null || echo 0) of 3, restarts in a row by the knob while it was on: $(cat "$ST/forced" 2>/dev/null || echo 0) of 2"
    [ ! -s "$ST/starts.log" ] || tail -n 5 "$ST/starts.log" | sed "s/^/$ID:     /"
    exit 0
fi

if [ -z "$off" ]; then                           # can it work here at all?
    f=$(foreign)
    if [ ! -d "$WANTS" ]; then why="$WANTS is not on this NAC"
    elif [ -n "$(wrong_sums "$D" "$D/payload.md5")" ]; then why="its own files are not as built: run install.sh again"
    elif ! known_programs; then why="the NAC's programs are not those of firmware $FIRMWARES (an update?)"
    elif [ -n "$f" ]; then why="better_camera was installed with its own installer: $f"
    elif mod_08; then why="mod 08 is on: only one of the two can draw the camera"
    else why=; fi
    [ -z "$why" ] || { fail "$why. The camera stays the NAC's own"; off="cannot work here"; }
fi
if [ -z "$off" ]; then
    for u in $UNITS; do put "$D/$u" "$SYSD/$u"; link "../$u" "$WANTS/$u"; done
    link "$RUN/better_camera.conf" "$CONF"
    mkdir -p "$RUN" "$D/preload" && chmod 755 "$RUN" || fail "cannot make $RUN or $D/preload"
    ln -s "$D"/none/*.so "$RUN/" 2>/dev/null       # a name that is there already stays: then camera-boot.sh was here before
    for x in $PROGRAMS; do
        part "$x"; is=; [ ! -s "$D/preload/$unit.service" ] || read -r is <"$D/preload/$unit.service"
        [ "$is" = "/run/nacu28/$lib" ] || echo "/run/nacu28/$lib" >"$D/preload/$unit.service" || fail "cannot write in $D/preload"
    done
    w=$(wrong_word "$(words)"); [ -z "$w" ] || fail "wrong in $D/config: $w. The camera stays the NAC's own until it is put right"
else
    for u in $UNITS; do ! is_there "$SYSD/$u" || systemctl stop "$u" 2>/dev/null; gone "$WANTS/$u"; gone "$SYSD/$u"; done
    [ "$(readlink "$CONF" 2>/dev/null)" != "$RUN/better_camera.conf" ] || gone "$CONF"
    rm -rf "${D:?}/preload"; [ ! -e "$D/preload" ] || fail "cannot remove $D/preload"
fi
sync=$R/opt/nac-unchained/preload-sync.sh
if [ -f "$sync" ]; then sh "$sync" || fail "the shared list of libraries could not be written"
elif [ -z "$off" ]; then fail "$sync is missing: run install.sh again"; fi
[ $changed = 0 ] || { sync; systemctl daemon-reload 2>/dev/null; }
exit $bad

#!/bin/sh
# change.sh - the part of mods.py that runs on the NAC. It lies in /var/temp/NAC_UNCHAINED/_change, beside the release it belongs to.
#   remove NN ...       the author's own uninstall-all.sh for these, then: is anything left in features/?
#   check NN ...        after the restart: the author's check-clean.sh of each (they only read)
#   install NN ...      the author's own install.sh of each, one after the other; then the settings and marks from before (restore/).
#                       Mods of this release that are there and complete stay as they are: only what is missing is installed, and
#                       what "over" names (our own mods in another version, or switched off by their own guard: a new try)
#   status              the mods' own status lines that complain; changes nothing
# It never restarts the NAC. NACU_ROOT, NACU_TMP: a folder that stands for / (tests on a PC), as in the author's scripts.
R=${NACU_ROOT:-}; T=${NACU_TMP:-/tmp}
C=$(cd "$(dirname "$0")" && pwd); P=${C%/*}; N=$R/opt/nac-unchained; F=$N/features
FW=44.07.33.32                                  # if the release cannot say it itself; the installers compare it with the NAC's files
what=$1; shift
boot() { cat "$R/proc/sys/kernel/random/boot_id" 2>/dev/null; }      # another one after each start
there() { for x in "$F"/[0-9][0-9]-*; do [ -d "$x" ] && echo "${x##*/}"; done | tr '\n' ' '; }
holds() { case " $1 " in *" $2 "*) return 0 ;; esac; return 1; }
place() { for x in "$F/$1"-*; do [ -d "$x" ] && { echo "$x"; return 0; }; done; return 1; }
sizes() {                                       # DIR: the sizes of the maps that mod 06's installer has just read from this NAC, in the settings that take its place
    for s in SIZE_FULL SIZE_WINDOW SIZE_POPUP; do
        l=$(sed -n "/^$s=[0-9]*,[0-9]* *# auto: /p" "$1/config" 2>/dev/null | head -n 1)
        [ -z "$l" ] || sed -i "s|^$s=auto *\$|$l|" "$1/config.new" || return 1
    done
    return 0
}
restarted() {                                   # since the removal
    [ ! -s "$C/removed" ] || [ "$(cat "$C/removed")" != "$(boot)" ] || { echo "The NAC was not restarted since the mods were removed. Restart it first."; exit 3; }
}
clean() {                                       # NN ...
    bad=0
    for n in "$@"; do
        s=; for x in "$P/$n"_*/check-clean.sh "$P/_newest/$n"_*/check-clean.sh; do [ ! -f "$x" ] || s=$x; done      # the newest one, if the package brings it
        [ -n "$s" ] || { echo "$n: SOMETHING IS LEFT? There is no check for it here"; bad=1; continue; }
        out=$(sh "$s" </dev/null 2>&1); code=$?
        left=$(echo "$out" | grep '^ *LEFT ')                    # some of these scripts end with 0 in any case: their lines count too
        if [ -n "$left" ]; then bad=1; echo "$n: SOMETHING IS LEFT"; echo "$left"
        elif [ $code != 0 ] || ! echo "$out" | grep -q '^ *OK '; then bad=1; echo "$n: SOMETHING IS LEFT? The check did not finish ($code):"; echo "$out" | tail -n 6
        else echo "$n: nothing left"; fi
    done
    return $bad
}

case $what in
remove)
    boot >"$C/removed"; rm -f "$C/installed"
    sh "$P/uninstall-all.sh" "$@" </dev/null; code=$?
    sync; left=$(there)
    [ -z "$left" ] || { echo "STILL THERE: $left"; exit 1; }
    [ $code = 0 ] || { echo "The author's script reports a failure ($code)"; exit 1; }
    echo "REMOVED: $*" ;;
check) restarted; clean "$@" ;;
install)
    mine=$(cat "$C/installing" 2>/dev/null); release=$(cat "$C/release"); over=$(cat "$C/over" 2>/dev/null); new= fresh=
    whole=$(cat "$C/installed" 2>/dev/null)              # "RELEASE NN NN ...": what the last installation completed
    [ "${whole%% *}" = "$release" ] || whole=
    for n in "$@"; do                                     # a second try repeats what the first one had begun
        if holds "$mine" "$n" || ! holds "$whole" "$n" || ! place "$n" >/dev/null; then new="$new $n" fresh="$fresh $n"
        elif holds "$over" "$n"; then new="$new $n"; fi
    done
    if [ -z "$mine" ]; then
        left=$(there); [ -z "$left" ] || [ -n "$whole" ] || { echo "There are mods on this NAC: $left. Remove them first."; exit 4; }
        [ -n "$new" ] || { echo "INSTALLED: $*"; echo "The NAC had them complete already. Nothing was done."; exit 0; }
        restarted
        [ -z "$fresh" ] || clean $fresh >"$C/clean.log" 2>&1 || { cat "$C/clean.log"; echo "The NAC is not as Peugeot made it at these places. Nothing was installed."; exit 5; }
    fi
    echo "$new" >"$C/installing"; bad=
    if [ -f "$P/_framework/fw-detect.sh" ]; then
        v=$(. "$P/_framework/fw-detect.sh" >/dev/null 2>&1; fw_detect >/dev/null 2>&1; echo "$FW_VERSION")
        case $v in 44.*) FW=$v ;; esac
    fi
    export NACU_FW_OK=$FW
    for n in $new; do
        base=; [ "$n" != 06 ] || [ -z "$(cat "$C/base")" ] || base=base=$(cat "$C/base")
        for s in "$P/$n"_*/install.sh; do
            [ -f "$s" ] || { echo "!! $n is not in this release"; bad="$bad $n"; continue; }
            echo "===== $n"
            sh "$s" $base --no-reboot </dev/null || bad="$bad $n"
        done
        d=$(place "$n") || { echo "!! $n: its installer has ended, but it is not there"; bad="$bad $n"; continue; }
        again=
        if [ -f "$C/restore/$n.config" ]; then          # whole or not at all
            cp "$C/restore/$n.config" "$d/config.new" && cmp -s "$C/restore/$n.config" "$d/config.new" && { [ $n != 06 ] || sizes "$d"; } && mv -f "$d/config.new" "$d/config" && again=1 ||
                { rm -f "$d/config.new"; echo "!! $n: your settings could not be written"; bad="$bad $n"; }
        fi
        if [ -e "$C/restore/$n.off" ]; then true >"$d/DISABLED" && [ -e "$d/DISABLED" ] && again=1 || { echo "!! $n: could not be switched off as before"; bad="$bad $n"; }; fi
        [ -z "$again" ] || {
            echo "$n: with its settings"; sh "$d/feature-apply.sh"; code=$?
            if [ $n$code = 062 ]; then echo "!! 06 works, but one of its settings is not used: see the lines above"      # (an answer that only mod 06 has)
            elif [ $code != 0 ]; then bad="$bad $n"; fi
        }
    done
    if [ -f "$N/preload-sync.sh" ]; then sh "$N/preload-sync.sh" || bad="$bad list"; fi
    sync
    [ -z "$bad" ] || { echo "NOT COMPLETE:$bad"; exit 1; }
    echo "$release $*" >"$C/installed"; rm -f "$C/installing" "$C/removed"; sync
    echo "INSTALLED: $*" ;;
*) sed -n '2,8p' "$0"; exit 2 ;;
esac

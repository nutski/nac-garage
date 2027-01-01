#!/bin/sh
# rescue.sh - the recovery. If the NAC does not start properly several times in a row, everything of ours is switched off: first Garage,
# then all mods of nac_unchained too. It lies in a folder of its own, /opt/garage-rescue: neither an update nor "off" of Garage touches it.
#
#   judge     first thing at every start, before the mods and Garage: how did the last run end? Counts it, and acts if it was too often
#   watch     beside it: notes when this run turned out good, and that it was shut down properly
#   mode [off|watch|on]    off = as if it were not there; watch = counts and writes down what it would do; on = does it
#   status | acted | reset     acted: what it did, in one sentence, if it did anything; reset: forgets count, plan and report
#   test N    the next N starts look to it as if they had failed. Nothing is broken for that
#
# It only sets marks in /opt: Garage's own "off", and the file DISABLED in the folder of each mod, which makes the mod's own script take
# its changes back. It never writes to the system partition, never restarts the NAC, never switches anything on again.
# What it cannot read never counts as a failed start. The plan comes before the count and before the deed, and becomes the report.
# A black screen counts when somebody restarts the NAC with the knob. Not when the car is just switched off: while it is only unlocked, the
# NAC runs with a dark screen on purpose, and its interface counts as up only once the display is on.
R=${GARAGE_ROOT:-}                              # tests: a folder that stands for /
K=$R/opt/garage-rescue                          # mode last-run todo report test noted log
G=$R/opt/garage; F=$R/opt/nac-unchained/features
OK=$R/run/garage-rescue.ok                      # "this start is counted": with the mode "on" garage.sh does not start without it
TEST=$R/run/garage-rescue.test                  # this start is one of "test N"
UP=$R/tmp/uifwk.internalapp.runup_complete      # written by the NAC itself when its interface is up
NAC=$R/var/lib/systemd/system_status.txt        # a line "RECOVER: unit:rule" each time the NAC's own recovery had to act
PROC=${GARAGE_PROC:-/proc}
FIRST=2 ALL=3 TORN=5 GOOD=60 QUIET=1800         # failed runs in a row: Garage off, everything off; torn runs in a row; seconds
# not the program that shows the phone: it can also crash because of the phone, and then the NAC works all the same
UNITS='RECOVER: (wayland|ovip-sys-hmi-uifwkmasterprocess|ovip-sys-hmi-uifwkappprocess|ovip-sys-conn-internet-app|ovip-sys-veh-polysensorial-app|ovip-sys-veh-drive-app|ovip-parking-aid)'
umask 022

flush() { fsync "$@" 2>/dev/null || sync; }     # only these files, not everything the NAC has still to write
put() {                                         # FILE TEXT: written beside it, read again, then moved over it
    printf '%s\n' "$2" 2>/dev/null >"$1.new" && flush "$1.new" && [ "$(cat "$1.new" 2>/dev/null)" = "$2" ] && mv -f "$1.new" "$1" && { flush "${1%/*}" || flush "${1%/*}" || true; } && return 0      # once it is moved it counts: never "nothing was changed" after that
    rm -f "$1.new" 2>/dev/null; return 1
}
say() { echo "$*"; { tail -n 99 "$K/log" 2>/dev/null; echo "$(date '+%Y-%m-%d %H:%M') $*"; } 2>/dev/null >"$K/log.new" && mv -f "$K/log.new" "$K/log"; }
whole() { case $1 in ''|*[!0-9]*|??????*) return 1 ;; esac; }
uptime_s() { read -r up rest <"$PROC/uptime"; up=${up%%.*}; }
recovers() { now=$(grep -cE "$UNITS" "$NAC" 2>/dev/null); [ -e "$NAC" ] || now=0; whole "$now" || now=; }      # -> now; empty = cannot be read

garage_on() { [ -e "$G/run/garage.sh" ] && { [ ! -e "$G/state/off" ] || [ -e "$G/state/once" ]; }; }
mods_on() {                                     # -> mods, with commas. Without any other program: a list that fails must never look like "nothing is on"
    mods=
    for d in "$F"/*/; do [ ! -f "${d}feature-apply.sh" ] || [ -e "${d}DISABLED" ] || { d=${d%/}; mods=$mods${mods:+,}${d##*/}; }; done
}

stepped() {                                     # -> aside: the mods that have switched themselves off (their own guard has noted why in state/tripped), with commas; "-" = none
    aside=
    for x in "$F"/*/state/tripped; do [ ! -e "$x" ] || { x=${x%/state/tripped}; aside=$aside${aside:+,}${x##*/}; }; done
    aside=${aside:--}
}
new_aside() {                                   # one of them that was still at work when the last run began? Then the culprit is found, and that run says nothing against the others
    [ "$aside" != - ] && [ -n "$was" ] || return 1
    ifs=$IFS; IFS=,; set -- $aside; IFS=$ifs
    for x in "$@"; do case ",$was," in *",$x,"*) ;; *) return 0 ;; esac; done
    return 1
}

# ---- how did the last run end? ----
last() {                                        # the last run -> failed, torn (both in a row), verdict
    failed=0 torn=0 state= lines= end= was= rest= reason=
    # why the NAC starts now: 1 to 8 the car woke it up, so it had been switched off as usual; 10, 11, 12 it began again by itself; 13 the knob was held
    r=$(sed -n 's/.*run_rsn=\([0-9]*\).*/\1/p' "$PROC/cmdline" 2>/dev/null); [ -z "$r" ] || reason=" (start reason $r)"
    [ -s "${K:?}/last-run" ] && read -r failed torn state lines end was rest <"${K:?}/last-run"
    whole "$failed" && whole "$torn" && whole "$lines" || { failed=0 torn=0 state= end= verdict="no record of the last run"; return; }
    early="ended before its interface was up"
    if [ "$state" = quiet ]; then failed=0 torn=0 verdict="good"
    elif [ -n "$now" ] && [ $now -gt $lines ]; then
        if new_aside; then verdict="a mod has switched itself off ($aside): does not count"
        else failed=$((failed+1)) verdict="the NAC's own recovery had to act"; fi
    elif [ "$state" = failed ]; then failed=$((failed+1)) verdict="it was to count as failed"
    elif [ "$end" = properly ] && [ "$r" != 13 ]; then
        if [ "$state" = began ]; then verdict="short, but shut down properly: does not count"; else failed=0 torn=0 verdict="good"; fi
    else case $r in
        10|11|12) failed=$((failed+1)) verdict="the NAC began again by itself" ;;
        [1-8]) if [ "$state" != began ]; then failed=0 torn=0 verdict="good"            # only the note of its end is missing
            elif [ -e "$K/noted" ]; then failed=$((failed+1)) verdict=$early            # this NAC has noted its end before: this time it could not
            else verdict="short, and this NAC has never noted its end yet: does not count"; fi ;;
        *) if [ "$state" = began ]; then failed=$((failed+1)) verdict=$early; else failed=0 torn=$((torn+1)) verdict="was good, then torn off or restarted with the knob"; fi ;;
        esac
    fi
}
judge() {
    mode=$(cat "$K/mode" 2>/dev/null)
    case $mode in watch|on) ;; *) return 0 ;; esac
    if [ -s "${K:?}/todo" ]; then act; true >"$OK"; return 0; fi        # going on after a power cut, without counting
    mods_on
    if ! garage_on && [ -z "$mods" ]; then      # nothing of ours is on: nothing to count, nothing to write, nothing left to take away
        [ ! -e "${K:?}/last-run" ] || rm -f "${K:?}/last-run"; true >"$OK"; return 0
    fi
    recovers; stepped; last; what=
    [ "$end" != properly ] || [ -e "$K/noted" ] || put "${K:?}/noted" "yes: the end of a run"
    if [ $failed -ge $ALL ] || [ $torn -ge $TORN ]; then what=all
    elif [ $failed -ge $FIRST ] && garage_on; then what=garage mods=; fi
    # the plan first, then the count: cut off in between, the next start does what the plan says and does not count this one twice
    [ -z "$what" ] || put "${K:?}/todo" "$(date '+%Y-%m-%d %H:%M');$what;$failed;$torn;$mods;$verdict" || say "the recovery could not begin (no room, or /opt cannot be written)"
    put "${K:?}/last-run" "$failed $torn began ${now:-99999} open $aside" || { say "this start cannot be counted (no room, or /opt cannot be written)"; return 1; }
    [ "$verdict" = good ] || say "last run$reason: $verdict. Failed in a row: $failed, torn off in a row: $torn"
    [ ! -s "${K:?}/todo" ] || act
    try_out; true >"$OK"
}
try_out() {                                     # "test N": this run will look as if it had failed, and "watch" notes nothing
    n=$(cat "${K:?}/test" 2>/dev/null); whole "$n" && [ "$n" -gt 0 ] || return 0
    true >"$TEST"; note failed
    if [ "$n" = 1 ]; then rm -f "${K:?}/test"; else put "${K:?}/test" $((n-1)); fi
    say "test: this start will count as failed, $((n-1)) more"
}
act() {                                         # what the file "todo" says; every step can be done twice, so a power cut does no harm
    IFS=';' read -r when what failed torn list why rest <"${K:?}/todo"
    [ "$what" = all ] || what=garage list=      # also for a damaged plan: the smaller step; if that is not enough, the next one follows
    if [ "$mode" != on ]; then say "would now switch off: $what ${list:+(mods $list) }- but it only watches"; rm -f "${K:?}/todo"; return 0; fi
    if [ -d "$G/state" ]; then                  # a mod that was changed and not confirmed: as before; the mod's own script does the rest in this start
        open=$(cat "$G/state/changing" "$G/state/pending" "$G/state/asking" 2>/dev/null)         # the newest first, so that the oldest state stays
        [ -z "$open" ] || { mkdir -p "$R/tmp/garage"; put "$G/state/asking" "$open" && rm -f "$G/state/changing" "$G/state/pending"; sh "$G/run/helper.sh" marks asking >/dev/null 2>&1; }
        put "$G/state/off" "recovery: ${failed:-?} failed starts in a row, ${torn:-?} torn off"
        rm -f "$G/state/once" "$G/state/starts" "$G/state/crashes" "$G/state/good"          # "on" asks for a new trial start
    fi
    if [ $what = all ]; then                    # what was just taken back may be on again: it belongs on the list too
        mods_on; ifs=$IFS; IFS=,; more=; for m in $mods; do case ",$list," in *",$m,"*) ;; *) more=$more,$m ;; esac; done; IFS=$ifs
        [ -z "$more" ] || { list=$list$more; list=${list#,}; put "${K:?}/todo" "$when;$what;$failed;$torn;$list;$why"; }
    fi
    ifs=$IFS; IFS=,; set -- $list; IFS=$ifs
    for m in "$@"; do [ ! -d "$F/$m" ] || echo recovery >"$F/$m/DISABLED"; done 2>/dev/null         # the mods only look whether the file is there; the word is for Garage's page
    [ $what != all ] || rm -f "$G/state/changing" "$G/state/pending" "$G/state/asking"              # could not be taken back: never at a later start, when all is off
    [ ! -d "$G/state" ] || sh "$G/run/garage.sh" news "rescue $when;$failed;$torn;$list" >/dev/null 2>&1       # the start page tells it when it is opened again
    sync
    left=; ! garage_on || left=Garage
    [ $what != all ] || { mods_on; left=$left${mods:+ $mods}; }
    [ -z "$left" ] || put "${K:?}/todo" "$when;$what;$failed;$torn;$list;$why;NOT SWITCHED OFF: $left"
    mv -f "${K:?}/todo" "${K:?}/report"; flush "$K"         # the plan itself becomes the report: never a moment without either, and no room needed
    say "RECOVERY: Garage${list:+ and the mods $list} switched off ($why)${left:+. NOT SWITCHED OFF: $left}"
}

# ---- does this run turn out good? ----
note() { read -r failed torn state lines end was rest <"${K:?}/last-run" && put "${K:?}/last-run" "$failed $torn ${1:-$state} $lines ${2:-$end}${was:+ $was}"; }
running() {                                     # the NAC says its interface is up, and the programs have been the same for 20 s
    [ -e "$UP" ] || { since=; return 1; }
    now=; for p in $programs; do set -- $(pidof "$p" 2>/dev/null); [ -n "$1" ] || { since=; return 1; }; now="$now $1"; done
    [ "$now" = "$same" ] && [ -n "$since" ] || { same=$now since=$up; }
    [ $((up-since)) -ge 20 ]
}
watch() {
    case $(cat "$K/mode" 2>/dev/null) in watch|on) ;; *) return 0 ;; esac
    [ -s "${K:?}/last-run" ] && [ ! -e "$TEST" ] || return 0           # nothing of ours is on, or a test
    trap 'note "" properly; exit 0' TERM INT
    programs=$(awk '{print $5}' "$G/pages/pages.txt" 2>/dev/null); programs="UIFwkMasterProcess ${programs:-InternetApplication}"       # the car's own, and those that show our pages
    pipe=; [ -n "$R" ] || { rm -f /tmp/garage-rescue.wait; mkfifo /tmp/garage-rescue.wait 2>/dev/null && exec 3<>/tmp/garage-rescue.wait && pipe=1; }      # waits without starting a program
    run=began since= same=
    while :; do
        uptime_s
        if [ $run = began ]; then ! { [ $up -ge $GOOD ] && running; } || { run=good; note good; }
        elif [ $up -ge $QUIET ] || [ -s "$R/tmp/garage/watch" ]; then note quiet; return 0      # half an hour, or somebody opened Garage: the screen works
        fi
        if [ -n "$pipe" ]; then read -t 5 -r nothing <&3; else sleep "${GARAGE_SLEEP:-5}" & wait $!; fi       # "wait" lets the signal through at once
    done
}

# ---- for the laptop ----
acted() {                                       # with the lines of the mods' own log that say what could not be changed back
    [ -s "${K:?}/report" ] || return 0
    IFS=';' read -r when what failed torn list why left <"${K:?}/report"
    list=$(echo "$list" | tr ',' '\n' | sed 's/-.*//' | tr '\n' ' ' | sed 's/ $//; s/ /, /g')
    if whole "$failed" && [ "$failed" -gt 0 ]; then how="did not start properly $failed times in a row"; else how="was torn off or restarted with the knob ${torn:-several} times in a row"; fi
    case $when in 202[5-9]*|20[3-9]*) when=" on $when" ;; *) when= ;; esac       # the NAC may not have known the date yet
    echo "RECOVERY$when: the NAC $how. Garage${list:+ and the mods $list} $([ -n "$list" ] && echo were || echo was) switched off. Nothing was deleted.${left:+ $left}"
    grep '!!' "$R/tmp/nac-unchained.log" 2>/dev/null | head -n 4 | sed 's/^/   a mod reports: /'
}
status() {
    mode=$(cat "$K/mode" 2>/dev/null)
    case $mode in on) w="on" ;; watch) w="only watches: it counts, and writes down what it would do" ;; *) w="off" ;; esac
    echo "recovery: $w"
    [ -s "${K:?}/last-run" ] && read -r failed torn state lines end rest <"${K:?}/last-run" && echo "   failed starts in a row: $failed, torn off in a row: $torn; this run: $state"
    n=$(cat "${K:?}/test" 2>/dev/null); [ -z "$n" ] || echo "   test: the next $n starts will count as failed"
    tail -n 3 "$K/log" 2>/dev/null | sed 's/^/   /'
}
case $1 in
    judge|watch|status|acted) "$1" ;;
    note) note "$2" "$3" ;;                     # for the tests
    mode)
        case $2 in
            off|watch|on) mkdir -p "$K"; rm -f "${K:?}/last-run" "${K:?}/todo" "${K:?}/test"; put "$K/mode" "$2" || { echo "the NAC can't save anything in /opt"; exit 1; }; say "mode $2" ;;
            *) cat "$K/mode" 2>/dev/null || echo off ;;
        esac ;;
    reset) rm -f "${K:?}/last-run" "${K:?}/todo" "${K:?}/report" "${K:?}/test"; flush "$K"; say "reset" ;;
    test) whole "$2" && [ "$2" -ge 1 ] && [ "$2" -le 9 ] && put "${K:?}/test" "$2" && say "test: the next $2 starts will count as failed" || { echo "test 1 ... 9"; exit 1; } ;;
    *) sed -n '2,14p' "$0"; exit 2 ;;
esac

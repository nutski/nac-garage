#!/bin/sh
# camera-boot.sh boot | guard - mod 28 at every start of the NAC. Nothing it does here outlasts the start, and no file of the NAC is written.
#   boot    (nacu28-camera.service) before the camera program, the drive program and the interface start: checks everything, lays the five
#           wide pages over the NAC's own, writes the settings, and leads the three programs to our libraries. If one check fails, nothing is
#           done, or all of it is taken back: the camera is the NAC's own.
#   guard   (nacu28-guard.service) a start is good when all three programs run 45 s after it and none has crashed.
# The mod switches itself off (state/tripped says why). A new try: install.sh, or off and on again by hand
#   - after 2 crashes in one run, or one crash in each of 2 starts in a row (the NAC restarts after the 4th crash of its camera program, and deletes the saved data of one of the other two)
#   - after 3 starts in a row that were not good
#   - after 2 restarts in a row by the knob, or by the NAC itself, while the mod was on: a frozen NAC notes no crash
# Logs: /tmp/nacu28.log (this start), state/starts.log (a line for each event, the last 30). NACU28_ROUNDS is only for tests on a PC.
. "$(dirname "$0")/common.sh" || exit 0
STARTS=3 CRASHES=2 FORCED=2 GOOD=45
now() { t=0; { read -r t rest <"$R/proc/uptime"; } 2>/dev/null; t=${t%%.*}; }
say() { now; echo "$t $*" >>"$T/nacu28.log" 2>/dev/null; echo "$ID: $*"; }
keep() {                                         # LINE: said, and kept in starts.log
    say "$*"; mkdir -p "$ST" 2>/dev/null
    { tail -n 29 "$ST/starts.log" 2>/dev/null; echo "$(date '+%F %T') at $t s: $*"; } >"$ST/starts.new" 2>/dev/null && mv -f "$ST/starts.new" "$ST/starts.log"
}
own() { rm -f "${ST:?}/on"; keep "$*: the camera is the NAC's own in this start"; exit 0; }
number() { num=; [ ! -s "$1" ] || read -r num <"$1"; case $num in ''|*[!0-9]*) num=0 ;; esac; }          # FILE -> num
flush() { fsync "$@" 2>/dev/null || sync; }       # only these files, not all that the NAC has still to write: the camera waits for us
trip() { mkdir -p "$ST"; echo "$(date '+%F %T'): $1" >"$ST/tripped"; flush "$ST/tripped" "$ST"; }
unconfirmed() { if [ "$1" = 0 ]; then rm -f "${ST:?}/pending"; flush "$ST"; else { echo "$1" >"$ST/pending"; } 2>/dev/null; flush "$ST/pending" "$ST"; fi; }
settings() { printf '%s\n' "$@" >"$RUN/conf.new" && chmod 644 "$RUN/conf.new" && mv -f "$RUN/conf.new" "$RUN/better_camera.conf"; }
lead() { rm -rf "${RUN:?}/new"; mkdir -p "$RUN/new" && ln -s "$D/$1"/*.so "$RUN/new/" && mv -f "$RUN"/new/*.so "$RUN/"; }          # libs|none: what a program gets that starts from now on
take_back() {                                    # programs that start from now on are the NAC's own
    lead none
    for f in $(laid); do umount "$R/$Q/$f" 2>/dev/null || umount -l "$R/$Q/$f"; done       # -l: also while a program has the page open
    settings fullscreen=0 double_click_camera=0 shader=stock rcas=0 contrast=0 vibrance=0 black=0 denoise=0 range=off deinterlace=stock light_360=0 keep_360=0 hires=0
    rm -f "${RUN:?}/applied"
}

US= RS=; for x in $PROGRAMS; do part "$x"; US="$US $unit.service" RS="$RS recovery@$unit:$rule.service"; done

boot() {
    [ ! -e "$D/DISABLED" ] || own "switched off"
    [ ! -e "$ST/tripped" ] || own "switched off by its guard ($(cat "$ST/tripped"))"
    [ ! -e "$RUN/applied" ] || { say "this start has it already"; exit 0; }
    number "$ST/pending"; before=$num
    [ "$before" -lt $STARTS ] || { trip "$before starts in a row were not confirmed as good"; own "!! switched itself off: $before starts in a row were not confirmed as good"; }
    # why does the NAC start? 13: somebody held the knob, 10 to 12: it began again by itself. state/on: the mod was on in the run before
    number "$ST/forced"; forced=0 line=; { read -r line <"$R/proc/cmdline"; } 2>/dev/null
    case " $line " in *" run_rsn=1"[0-3]" "*) [ ! -e "$ST/on" ] || forced=$((num+1)) ;; esac
    [ $forced = "$num" ] || if [ $forced = 0 ]; then rm -f "${ST:?}/forced"; else echo $forced >"$ST/forced"; fi
    [ $forced -lt $FORCED ] || { trip "$forced restarts in a row by the knob or by the NAC itself"; own "!! switched itself off: $forced restarts in a row by the knob or by the NAC itself"; }
    W=$(words); w=$(wrong_word "$W"); [ -z "$w" ] || own "!! wrong in the settings: $w"
    # ---- every check before anything is done
    for p in $(ask MainPID $US); do [ "$p" = 0 ] || own "!! too late, one of the three programs runs already (process $p)"; done
    w=$(wrong_sums "$D" "$D/payload.md5"); [ -z "$w" ] || own "!! not as built: $w"
    known_programs || own "!! the NAC's programs are not those the libraries were made for"
    w=$(laid); [ -z "$w" ] || own "!! something else is laid over the camera pages already:" $w
    w=$(wrong_sums "$R/" "$D/pages$V.md5"); [ -z "$w" ] || own "!! not the NAC's original camera pages: $w"
    w=$(foreign); [ -z "$w" ] || own "!! better_camera is there with its own installer: $w"
    ! mod_08 || own "!! mod 08 is on"
    # ---- from here on this start counts, and a stop in between takes everything back
    line=; [ ! -s "$ST/crashed" ] || read -r line <"$ST/crashed"         # "now": the guard saw a crash in the run before. One more in this run is enough
    case $line in now) { echo before >"$ST/crashed"; } 2>/dev/null; flush "$ST/crashed" ;; before) rm -f "${ST:?}/crashed" ;; esac
    mkdir -p "$ST" 2>/dev/null; [ -e "$ST/on" ] || { true >"$ST/on"; } 2>/dev/null
    unconfirmed $((before+1)); number "$ST/pending"
    [ -e "$ST/on" ] && [ "$num" = $((before+1)) ] || { unconfirmed "$before"; own "!! cannot write in $ST (no room in /opt?): a bad start would not be noticed"; }
    trap 'take_back; unconfirmed "$before"; own "!! stopped halfway"' TERM INT HUP
    back() { take_back; unconfirmed "$before"; own "!! $*"; }
    mkdir -p "$RUN" && chmod 755 "$RUN" || back "cannot make $RUN"
    for f in $PAGES; do mount -o bind "$(page "$f")" "$R/$Q/$f" || back "cannot lay our page over $f"; done
    w=$(wrong_sums "$R/" "$D/laid$V.md5"); [ -z "$w" ] || back "our pages do not show: $w"
    # shellcheck disable=SC2086
    settings "# written at every start of the NAC from WORDS in /opt/nac-unchained/features/$ID/config" $W &&
        cmp -s "$CONF" "$RUN/better_camera.conf" || back "the settings do not reach /etc/better_camera.conf"
    lead libs; w=$(wrong_sums "$RUN" "$D/libs.md5"); [ -z "$w" ] || back "$RUN does not lead to our libraries: $w"
    now; echo "since $t s: $W" >"$RUN/applied" || back "cannot write $RUN/applied"
    trap - TERM INT HUP
    keep "on (starts in a row not confirmed yet: $((before+1)))"
}

guard() {
    [ -f "$RUN/applied" ] || exit 0
    crashes=0 why= noted= good= told= round=0 same=0 was= pid1= pid2= pid3= rec1=0 rec2=0 rec3=0
    while :; do
        round=$((round+1)) gone=; now
        for p in "$pid1" "$pid2" "$pid3"; do [ -d "$R/proc/${p:-no}" ] || gone="$gone ${p:-no}"; done
        if [ "$gone" = "$was" ]; then same=$((same+1)); else same=1 was=$gone; fi
        # One is missing: a look every second, and after three minutes without a change every 10 seconds
        if [ -n "$gone" ] && { [ $same -le 180 ] || [ $((same%10)) = 0 ]; }; then
            # The NAC's recovery has the time when a crash called it (0: never in this start). So every new time is a crash, counted as the NAC counts.
            # Its recovery may start the program again quicker than we look: then the start after that is the NAC's own, still before the 4th crash
            # shellcheck disable=SC2046,SC2086
            set -- $(ask MainPID $US) $(ask InactiveExitTimestampMonotonic $RS); i=0
            if [ $# = 6 ]; then for x in $PROGRAMS; do
                part "$x"; i=$((i+1)) new=$1 r=$4; shift
                case "$new$r" in *[!0-9]*) continue ;; esac
                eval "pid=\$pid$i rec=\$rec$i"
                [ "$r" = 0 ] || [ "$r" = "$rec" ] || { crashes=$((crashes+1)); eval "rec$i=$r"; keep "!! crash $crashes: $unit"; }
                [ "$new" = 0 ] || [ "$new" = "$pid" ] || [ ! -d "$R/proc/$new" ] || { eval "pid$i=$new"; say "$unit runs (process $new)"; }
            done; fi
        fi
        if [ $crashes -ge $CRASHES ]; then why="$crashes crashes in one run"
        elif [ $crashes != 0 ] && [ -z "$noted" ]; then
            noted=1 line=; [ ! -s "$ST/crashed" ] || read -r line <"$ST/crashed"
            if [ "$line" = before ]; then why="a crash in each of 2 starts in a row"; else { echo now >"$ST/crashed"; } 2>/dev/null; flush "$ST/crashed" "$ST"; fi
        fi
        if [ -n "$why" ]; then
            lead none; trip "$why"; take_back
            keep "!! switched itself off after $why"; exit 0
        fi
        if [ -z "$good" ] && [ "$t" -ge $GOOD ]; then
            if [ $crashes != 0 ]; then good=no; keep "!! not confirmed as good: $crashes crash"
            elif [ -z "$gone" ]; then
                good=yes i=0 w=; unconfirmed 0
                for x in $PROGRAMS; do part "$x"; i=$((i+1)); eval "pid=\$pid$i"; grep -q "/$lib" "$R/proc/$pid/maps" 2>/dev/null || w="$w $unit"; done
                if [ -z "$w" ]; then keep "good: all three programs run with our libraries"; else keep "!! good, but without our library:$w"; fi
            elif [ "$t" -ge 180 ] && [ -z "$told" ]; then told=1; keep "!! not confirmed yet: not all three programs run"; fi
        fi
        [ -z "$NACU28_ROUNDS" ] || [ $round -lt "$NACU28_ROUNDS" ] || exit 0
        if [ $crashes = 0 ]; then sleep 1; else usleep 200000; fi       # after one crash: perhaps quicker than the recovery at the next one
    done
}
case $1 in boot|guard) $1 ;; *) echo "camera-boot.sh boot | guard"; exit 2 ;; esac

#!/bin/sh
# garage.sh - Garage on the NAC. It lays its changed pages over the NAC's own ones, only for as long as the NAC runs, watches
# that all stays well, and steps aside if not. No file of Peugeot's is ever changed: "laid over" means mount -o bind, and after
# a restart, after "off" or after a crash the NAC shows its own pages again.
#
#   start      before the two programs start (garage.service); does nothing if any check fails
#   guard      as long as the NAC runs (garage-guard.service): confirms the start, steps aside at the first crash
#   reader     the drive recorder (garaged.service)
#   on | once | off [why]    for good, after a trial start that went well | for the next start only | never (the screen after a restart)
#   try | try-end            everything from memory, nothing kept: gone after a restart of the NAC
#   install DIR | uninstall [all]     DIR: the unpacked version, also an older one; uninstall keeps the drives, "all" does not
#   design list | add DIR | remove NAME       pictures over the whole screen, each in a folder of its own with its own list of checksums
#   status | mods | versions          mods: the state of the mods of nac_unchained and of our own (28, 29), as the pages read it
#
# When it switches itself off (then it takes a new trial start): 3 starts in a row that were not confirmed, a program that crashed in
# 2 starts in a row while Garage's pages were laid over, or a file of its own that is damaged.
# What a page asks for (a price, a switch of a mod) is done by helper.sh, started by the guard: a page can write a file, not start a program.
#
# Beside it works the recovery (rescue.sh, in its own folder): it judges whole starts of the NAC, also those that never got as far as the guard.
#
# For everything that is kept: first the note, then the change, then a look, then the note away. A start that can't be counted is a start
# without Garage. There are three states only: done, as before, or off.
R=${GARAGE_ROOT:-}                              # tests: a folder that stands for /
G=$R/opt/garage                                 # what is kept: bin qml icons pages run units garage.conf installed data state
T=$R/tmp/garage                                 # what is not: values for the pages; applied = "begun", then since when the pages are laid over
S=$G/state                                      # off once starts crashes good previous news log design, and of the mods: changing pending asking before/ tripped
K=$R/opt/garage-rescue                          # the recovery
UI=${GARAGE_UI:-$R/mnt/mmc_ovip/media/datastore/ui/HMIApplications}
PROC=${GARAGE_PROC:-/proc}
RESTART=${GARAGE_RESTART:-systemctl restart}
DEVICE=${GARAGE_DEVICE:-/dev/vuc_spy}           # the car's messages
PAGES=$G/pages/pages.txt                        # one line a page: md5 stock, md5 changed, place, file, program, unit
F=$R/opt/nac-unchained/features                 # the mods of nac_unchained, a folder each; switched off by a file DISABLED in it
MODS="01-aa-autostart 02-wireless-aa 03-fullscreen 04-cluster-nav 05-speed-touch 06-aa-cluster-map 07-debloat 08-rear-camera 09-themes-menus 10-misc-stuff 28-vp2-camera 29-aa-corner"      # those this version of Garage knows
BANDS=$R/tmp/nacu-projection                    # mod 03: 1 = the two climate bands are hidden, 0 = as always. A design (car/qml/Bands.qml) writes it too
NAC=$R/var/lib/systemd/system_status.txt        # a line "RECOVER: unit:rule" each time the NAC's own recovery had to act
umask 022
STARTS=3 CRASHES=2 STOPS=${GARAGE_STOPS:-10} CONFIRM=60 GIVE_UP=${GARAGE_GIVE_UP:-300} QUIET=1800 UNDO=${GARAGE_UNDO:-90}
FOLDERS="run bin qml icons pages units"         # what a new version replaces; run comes first: from then on the new version's rules count
UNFINISHED="the last installation was not finished. Run install again"

sum() { { md5sum <"$1"; } 2>/dev/null | cut -c1-32; }
number() { n=; [ ! -s "$1" ] || read -r n rest <"$1"; case $n in ''|*[!0-9]*) echo 0 ;; *) echo "$n" ;; esac; }      # the first word of a file
uptime_s() { read -r up rest <$PROC/uptime; up=${up%%.*}; }
flush() { fsync "$@" 2>/dev/null || sync; }     # only these files, not everything the NAC has still to write
put() {                                         # FILE TEXT: written beside it, read again, then moved over it
    printf '%s\n' "$2" 2>/dev/null >"$1.new" && flush "$1.new" && [ "$(cat "$1.new" 2>/dev/null)" = "$2" ] && mv -f "$1.new" "$1" && { flush "${1%/*}" || flush "${1%/*}" || true; } && return 0      # once it is moved it counts: never "nothing was changed" after that
    rm -f "$1.new" 2>/dev/null; return 1
}
say() {                                         # to the screen, and into a log of 40 lines. What is said again within six lines is only counted: "... (3 times)"
    echo "$*"
    [ -d "$S" ] || return 0
    tail -n 40 "$S/log" 2>/dev/null | now=$(date '+%Y-%m-%d %H:%M:%S') text=$* awk '
        { line[NR] = $0 }
        END {
            n = 1; gone = 0
            for (i = NR; i > NR - 6 && i > 0 && !gone; i--) {
                old = substr(line[i], 21); times = 1
                if (match(old, / [(][0-9]+ times[)]$/)) { times = substr(old, RSTART + 2) + 0; old = substr(old, 1, RSTART - 1) }
                if (old == ENVIRON["text"]) { n = times + 1; gone = i }
            }
            for (i = (NR > 39 && !gone) ? 2 : 1; i <= NR; i++) if (i != gone) print line[i]
            s = ENVIRON["now"] " " ENVIRON["text"]
            if (n > 1) s = s " (" n " times)"
            print s
        }' >"$S/log.new" && mv "$S/log.new" "$S/log"
}
log() { say "$@" >/dev/null; }                  # for helper.sh
# What the owner wants to see (car/qml/Parts.js has the same rule; tests/parts_test.sh holds both to it). The installer's word is in garage.conf: a part with its own
# line is on where it says "on", every other one is on unless hide= names it. The car's word, show.NAME=WANT:THEN in DATA/settings.txt, counts while garage.conf says THEN.
installer_word() {                              # NAME -> on or off, as garage.conf says
    case $1 in
        sport|papers|designs|break|height|switches|adjust) if tr -d '\r' 2>/dev/null <"$G/garage.conf" | grep -qxF "$1=on"; then echo on; else echo off; fi ;;
        *) l=$(tr -d ' \t\r' 2>/dev/null <"$G/garage.conf" | sed -n 's/^hide=//p' | head -n 1); case ",$l," in *",$1,"*) echo off ;; *) echo on ;; esac ;;
    esac
}
shown() {                                       # NAME: fails if it is not wanted
    w=$(installer_word "$1")
    c=$(tr -d '\r' 2>/dev/null <"$G/data/settings.txt" | sed -n "s/^show\.$1=//p" | head -n 1)
    case $c in on:$w|off:$w) [ "${c%:*}" = on ] ;; *) [ "$w" = on ] ;; esac
}
prune() {                                       # the car's words that garage.conf has overtaken go: from then on the installer counts again
    s=$G/data/settings.txt; [ -s "$s" ] || return 0
    old=$(tr -d '\r' <"$s") || return 0
    new=$(printf '%s\n' "$old" | while IFS= read -r l; do
        case $l in show.*=on:on|show.*=on:off|show.*=off:on|show.*=off:off) n=${l#show.}; n=${n%%=*}; [ "${l##*:}" = "$(installer_word "$n")" ] || continue ;; esac
        printf '%s\n' "$l"
    done)
    [ "$new" = "$old" ] || put "$s" "$new"
}
news() {                                        # LINE: what the start page tells once when it is opened the next time (Mods.js, news)
    lines=$(grep -vxF "$1" "$S/news" 2>/dev/null | tail -n 4)
    put "$S/news" "${lines:+$lines
}$1"
}
programs() { awk '{print $5}' "$PAGES" 2>/dev/null; }
unit_of() { awk -v p="$1" '$5==p {print $6; exit}' "$PAGES" 2>/dev/null; }
pid_of() { set -- $(pidof "$1" 2>/dev/null); echo "$1"; }
recovers() { grep -c 'RECOVER:' "$NAC" 2>/dev/null; }
wait_for_folders() {                            # the pages' place is mounted in the background while the NAC starts
    i=0
    while [ $i -lt 20 ] && { [ ! -e "$PAGES" ] || [ ! -d "$UI" ]; }; do i=$((i+1)); usleep 500000; done
}

damaged() {                                     # -> the first file of Garage that is not as it was installed; fails if all are
    [ -s "$G/installed" ] || { echo "the list of files"; return 0; }
    seen=$(cd "$G" && grep -v ' garage.conf$' installed | md5sum -c 2>/dev/null)
    [ "$(echo "$seen" | grep -c ': OK$')" != "$(grep -vc ' garage.conf$' "$G/installed")" ] || return 1
    first=$(echo "$seen" | grep -v ': OK$' | head -n 1); first=${first%%:*}; echo "${first:-the list of files}"
}
fits() {                                        # is every page on this NAC the one ours was made from? why: what is wrong
    pages=0
    while read -r stock changed place file rest; do
        [ -n "$file" ] || continue
        have=$(sum "$UI/$place")
        [ "$have" = "$stock" ] || [ "$have" = "$changed" ] || { why="Garage doesn't fit: $file on this NAC is not the one it was made for"; return 1; }
        [ "$(sum "$G/pages/$file")" = "$changed" ] || { why="Garage's own $file is damaged"; return 1; }
        pages=$((pages+1))
    done <"$PAGES"
    [ $pages -gt 0 ] || { why="there is no list of pages"; return 1; }
}
lay() {                                         # those that do not lie there yet. "begun" first: if this is cut off, the guard takes away what lies there
    echo begun >"$T/applied" || { why="nothing can be written in /tmp"; return 1; }
    while read -r stock changed place file rest; do
        [ -n "$file" ] && [ "$(sum "$UI/$place")" != "$changed" ] || continue
        mount -o bind "$G/pages/$file" "$UI/$place" && [ "$(sum "$UI/$place")" = "$changed" ] ||
            { uncover; why="$file could not be laid over"; return 1; }
    done <"$PAGES"
    uptime_s; echo "$up" >"$T/applied"
}
cover() { fits && lay; }
bands_back() {                                  # a design had the climate bands hidden and did not give them back: as mod 03 has them, the last line of its log says so
    [ -s "$T/bands" ] || return 0
    n=$(sed -n 's/.* state \([012]\) (.*/\1/p' "$BANDS.log" 2>/dev/null | tail -n 1)
    [ ! -e "$BANDS" ] || echo "${n:-0}" >"$BANDS"
    true >"$T/bands"
}
uncover() {                                     # all pages, or only those of one program
    bands_back
    [ -e "$PAGES" ] && while read -r stock changed place file program rest; do
        [ -z "$1" ] || [ "$1" = "$program" ] || continue
        tries=0
        while [ -n "$file" ] && [ $tries -lt 5 ]; do
            tries=$((tries+1)) have=$(sum "$UI/$place")
            [ -n "$have" ] || continue          # it could not be read (a program failed): that does not mean that our page is gone
            [ "$have" = "$changed" ] || break
            umount "$UI/$place" 2>/dev/null || umount -l "$UI/$place" 2>/dev/null
        done
    done <"$PAGES"
    [ -n "$1" ] || rm -f "$T/applied"
}

for_pages() {                                   # the Applications program runs as stdOVIPuser: number 0 on the 508 (all rights). Should a NAC ever give it a real number, it still can write these
    for f in watch open-massage start-massage request broken bands opening; do
        true >"$T/$f" && { chown stdOVIPuser:stdOVIP "$T/$f" 2>/dev/null || chmod 666 "$T/$f"; }
    done
}
every_mod() {                                   # -> ALL: the known ones, and whatever a newer nac_unchained has added (NN-name; each number once)
    ALL=$MODS
    for m in "$F"/[0-9][0-9]-*; do
        [ -d "$m" ] || continue
        m=${m##*/}; case $m in *[!a-z0-9-]*) continue ;; esac
        case " $ALL " in *" ${m%%-*}-"*) ;; *) ALL="$ALL $m" ;; esac
    done
}
marks() {                                       # "01 on", "02 none" (not installed), "03 off recovery" (by whom), ... without starting any program
    every_mod
    for m in $ALL; do
        w=on by=; [ ! -e "$F/$m/DISABLED" ] || { w=off; read -r by rest <"$F/$m/DISABLED"; }; [ -d "$F/$m" ] || w=none
        [ "$by" = recovery ] || by=
        echo "${m%%-*} $w${by:+ $by}"
    done
}
set_now() {                                     # set|rest NN "KEY":"VALUE",...: what the page "Adjust" can change, and all other settings, as they are in the mods' own files
    grep -q '^adjust=on' "$G/garage.conf" 2>/dev/null || return 0
    every_mod
    for m in $ALL; do [ -f "$F/$m/config" ] && echo "FILE ${m%%-*}" && cat "$F/$m/config"; done | tr -d '\r' | awk '
        function add(k, v) { gsub(/[^A-Za-z0-9.,_-]/, "", v); if (s != "") s = s ","; s = s "\"" k "\":\"" v "\"" }
        function other(k, v) { gsub(/[^A-Za-z0-9 .,_=:\/+-]/, "", v); sub(/ +$/, "", v); if (o != "") o = o ","; o = o "\"" k "\":\"" substr(v, 1, 60) "\"" }
        function end() { if (s != "") print "set", i, s; if (o != "") print "rest", i, o; s = o = "" }
        $1 == "FILE" { end(); i = $2; next }
        /^(SIDEBARS|CARPLAY_FULLSCREEN|FULL_FRAME_RATE|FAST_TOUCH|AA_60FPS|SRC_FULL|FULL_HEIGHT|CROP_FULL|CROP_FULL_ROUTE|SIZE_FULL|CARPLAY_CLUSTER_FPS|CARPLAY_MAIN_FPS|TURNS|CLUSTER_PICTURE|CARPLAY_TURNS|CARPLAY_MAP_DRAG|CARPLAY_TEXT|CARPLAY_COVER|COVER_FRESH|AA_TRACK_TEXT|NAVI_KEY|SWIPE|STYLE|MENU|VIEW|CONTRAST|CAR_KEY)=/ { v = substr($0, index($0, "=") + 1); sub(/[ \t]+#.*$/, "", v); add(substr($0, 1, index($0, "=") - 1), v); next }
        /^(PICTURE|WORDS)="/ { sub(/^[A-Z]*="/, ""); sub(/".*$/, ""); n = split($0, w, " "); for (k = 1; k <= n; k++) {
            p = index(w[k], "="); if (w[k] ~ /^(theme|density|inset_bottom|zoom|zoomy|rcas|fullscreen|contrast|vibrance|black|denoise|double_click_camera)=/) add(substr(w[k], 1, p - 1), substr(w[k], p + 1)); else if (w[k] ~ /^[A-Za-z0-9_]+=/) other(substr(w[k], 1, p - 1), substr(w[k], p + 1)) }
            next }
        /^CONFIG_VERSION=/ { next }
        /^[A-Z][A-Z0-9_]*=/ { v = substr($0, index($0, "=") + 1); sub(/[ \t]+#.*$/, "", v); other(substr($0, 1, index($0, "=") - 1), v) }
        END { end() }'
}
versions() {                                    # "05 3.2, 22.12": out of the remarks at the beginning of each mod's own script
    every_mod
    for m in $ALL; do [ -f "$F/$m/feature-apply.sh" ] && echo "FILE ${m%%-*}" && head -n 60 "$F/$m/feature-apply.sh"; done | awk '
        $1 == "FILE" { i = $2; next }
        i && /^[^#]/ { i = "" }
        i && match($0, /[(]version [0-9.]+, [0-9.]*[0-9]/) { print i, substr($0, RSTART + 9, RLENGTH - 9); i = "" }'
}
cameras() {                                     # -> 1 or 2, nothing when not known: the library the camera program has loaded, as the author of mod 08 looks it up. Only read
    p=$(systemctl show -p MainPID ovip-parking-aid.service 2>/dev/null); p=${p#MainPID=}
    case $p in ''|0|*[!0-9]*) return 0 ;; esac
    if grep -q '/libVP2\.so' "$PROC/$p/maps" 2>/dev/null; then echo 2; elif grep -q '/libVP1\.so' "$PROC/$p/maps" 2>/dev/null; then echo 1; fi
}
mods() {                                        # for the page "Mods": what is asked for (mark), what runs since the start of the NAC (live)
    [ -s "$T/mods.start" ] || marks >"$T/mods.start"
    every_mod
    for m in $ALL; do eval "live${m%%-*}=none" "version${m%%-*}= set${m%%-*}= rest${m%%-*}="; done
    while read -r k i w; do case $k$i in set[0-9][0-9]|rest[0-9][0-9]) eval "$k$i=\$w" ;; esac; done <<END
$(set_now)
END
    while read -r i w rest; do case $i in [0-9][0-9]) eval "live$i=\$w" ;; esac; done <"$T/mods.start"
    while read -r i w; do case $i in [0-9][0-9]) eval "version$i=\$w" ;; esac; done <<END
$(versions)
END
    comma= cams=
    [ ! -d "$F/08-rear-camera" ] && [ ! -d "$F/10-misc-stuff" ] || cams=$(cameras)
    echo '['
    marks | while read -r i w by; do
        eval "live=\$live$i version=\$version$i now=\$set$i rest=\$rest$i" name= extra=
        case $i in 08|10) [ -z "$cams" ] || extra=",\"cameras\":$cams" ;; esac
        case " $MODS " in *" $i-"*) ;; *) for m in $ALL; do [ "${m%%-*}" != "$i" ] || name=",\"name\":\"$m\""; done ;; esac
        [ -z "$now" ] || { now=",\"set\":{$now}"; [ -s "$S/before/$i.config" ] && now="$now,\"older\":1"; }
        [ -z "$rest" ] || rest=",\"rest\":{$rest}"
        guard=0 why=; for t in "$F/$i"-*/state/tripped; do [ -e "$t" ] && { guard=1; read -r day time why <"$t"; }; done      # "2026-12-26 18:05:11: 2 crashes in one run"
        case $why in *[!A-Za-z0-9\ .,\(\)-]*) why= ;; esac; [ ${#why} -le 90 ] || why=
        echo "$comma{\"id\":\"$i\",\"mark\":\"$w\",\"live\":\"$live\",\"tripped\":$guard${why:+,\"why\":\"$why\"},\"version\":\"$version\"${by:+,\"by\":\"$by\"}$extra$name$now$rest}"; comma=,
    done
    echo ']'
}
write_mods() { mods >"$T/mods.new" && mv "$T/mods.new" "$T/mods.json"; }
tripped() {                                     # a mod has switched itself off (its own guard did) since we looked last: the start page tells it once
    every_mod; is=" " new=
    was=" $(cat "$S/tripped" 2>/dev/null) "
    for m in $ALL; do
        [ -e "$F/$m/state/tripped" ] || continue
        is="$is${m%%-*} "; case $was in *" ${m%%-*} "*) ;; *) new="$new ${m%%-*}" ;; esac
    done
    is=${is# }; is=${is% }; was=${was# }; was=${was% }
    [ "$is" = "$was" ] || { if [ -n "$is" ]; then put "$S/tripped" "$is"; else rm -f "$S/tripped"; fi; }
    [ -z "$new" ] || news "tripped$new"
}
changes() {                                     # [ask]: a mod was changed before this start. The page asks once "keep it?"
    open=                                       # as it was before: what was cut off in the middle, what nobody can be asked about, what nobody said yes to
    for f in changing pending asking; do [ ! -s "$S/$f" ] || [ "$1 $f" = "ask pending" ] || open="$open $f"; done
    [ -z "$open" ] || sh "$G/run/helper.sh" marks $open
    [ "$1" = ask ] && [ -s "$S/pending" ] && [ ! -s "$S/asking" ] || return 0
    mv "$S/pending" "$S/asking"; cat "$S/asking" >"$T/ask"; flush "$S"
}

whole() { [ -s "$1/Main.qml" ] && [ -s "$1/files.md5" ] && ( cd "$1" && md5sum -c files.md5 >/dev/null 2>&1 ); }       # DIR: a design that is as it was made
whole_designs() { for d in "$G"/designs/*; do ! whole "$d" || echo "${d##*/}"; done; }
designs() {                                     # -> /tmp/garage/designs, for the page "Designs". A damaged one is not shown, and Garage does not mind
    [ ! -d "$T" ] || { whole_designs >"$T/designs.new" && mv -f "$T/designs.new" "$T/designs"; }
}
take_designs() {                                # DIR: every design in it into /opt/garage/designs, each one whole or not at all. bad: those that could not
    bad=
    for d in "$1"/*; do
        n=${d##*/}; [ -s "$d/files.md5" ] || continue
        case $n in *[!a-z0-9-]*|-*) continue ;; esac
        rm -rf "${G:?}/designs/.new"; mkdir -p "$G/designs" && cp -r "$d" "$G/designs/.new" && whole "$G/designs/.new" && sync &&
            rm -rf "${G:?}/designs/$n" && mv "$G/designs/.new" "$G/designs/$n" || { rm -rf "${G:?}/designs/.new"; bad="$bad $n"; }
    done
    sync; designs; [ -z "$bad" ]
}
design() {                                      # list | add DIR (one or more designs) | remove NAME
    case $1 in
        list)
            designs; first=$(cat "$S/design" 2>/dev/null) any=
            for d in "$G"/designs/*; do
                [ -d "$d" ] || continue
                n=${d##*/} any=1
                echo "$n$(whole "$d" || echo ' - DAMAGED, it is not shown. Add it again')$([ "$n" != "$first" ] || echo ' - opens together with Garage')"
            done
            [ -n "$any" ] || echo "no design is on this NAC"
            shown designs || echo "the page Designs is not switched on (on the screen: Settings, Pages; or designs=on in garage.conf, then: settings)" ;;
        add)
            [ -e "$G/installed" ] || { echo "Garage is not installed"; return 1; }
            free=$(df -k "$R/opt" | awk 'NR>1 {v=$(NF-2)} END {print v}')
            [ "${free:-0}" -ge 8192 ] || { echo "less than 8 MB free in /opt, nothing changed"; return 1; }
            take_designs "$2" || { say "a design could not be saved:$bad"; return 1; }
            say "designs on this NAC: $(whole_designs | tr '\n' ' ')" ;;
        remove)
            case $2 in ''|*[!a-z0-9-]*|-*) echo "which design?"; return 1 ;; esac
            [ -d "$G/designs/$2" ] || { echo "there is no design $2 on this NAC"; return 1; }
            [ "$(cat "$S/design" 2>/dev/null)" != "$2" ] || rm -f "$S/design"
            rm -rf "${G:?}/designs/${2:?}"; sync; designs
            [ ! -e "$G/designs/$2" ] || { say "the design $2 could not be removed"; return 1; }
            say "design $2 removed" ;;
        *) echo "design list, design add DIR, or design remove NAME"; return 1 ;;
    esac
}

lay_over() {                                    # first every check, then the start is counted, and only then the pages are laid over
    only=
    if [ -e "$S/off" ]; then
        [ -e "$S/once" ] || { echo "switched off: $(cat "$S/off")"; return 1; }
        only=", for this start only"
    fi
    n=$(number "$S/starts")
    [ "$n" -lt $STARTS ] || { off "$n starts in a row were not confirmed" itself; return 1; }
    wait_for_folders
    ! bad=$(damaged) || { off "a file of Garage is damaged: $bad. Run install again"; return 1; }
    for p in $(programs); do
        [ -z "$(pid_of "$p")" ] || { say "nothing done: too late, $p runs already"; return 1; }
    done
    fits || { say "nothing done: $why. The NAC uses its own page"; return 1; }
    [ "$(cat "$K/mode" 2>/dev/null)" != on ] || [ -e "$R/run/garage-rescue.ok" ] || { say "nothing done: the recovery could not count this start"; return 1; }
    put "$S/starts" $((n+1)) || { say "nothing done: the NAC can't save anything in /opt. Garage stays away until it can"; return 1; }
    rm -f "$S/once"; flush "$S"                 # used up before anything is laid over: the next start is without Garage again
    for_pages; recovers >"$T/recovers"; rm -f "$T/stamps"
    lay || { say "nothing done: $why"; return 1; }
    say "start: $pages page(s) laid over$only"
}
start() {
    mkdir -p "$T" "$S" "$G/data" 2>/dev/null
    [ -e "$T/applied" ] && { echo "the pages are laid over already"; return 0; }
    [ -s "$T/mods.start" ] || marks >"$T/mods.start"
    case $(cat "$S/crashes" 2>/dev/null) in *" good") rm -f "$S/crashes" ;; esac       # the last start was confirmed, and no crash came after it
    if lay_over; then changes ask; else changes; fi
}

stamp() {                                       # when the NAC's own recovery last had to restart this unit ("unknown" without systemd)
    x=$(systemctl show --no-pager -p InactiveExitTimestampMonotonic "recovery@$1:3.service" 2>/dev/null) && echo "${x#*=}" || echo unknown
}
helping() { p=; [ ! -s "$T/helping" ] || read -r p <"$T/helping"; [ -n "$p" ] && kill -0 "$p" 2>/dev/null; }      # helper.sh is at work
helper() {                                      # what a page asked for, beside the guard, one at a time; the answer is a file for the page
    ! helping || [ $((up-helping)) -ge 300 ] || return 0
    if [ "$1" = request ]; then
        words=$(dd if="$T/request" bs=300 count=1 2>/dev/null)
        case $words in *" end") ;; *) [ "$words" = "$half" ] && true >"$T/request"; half=$words; return 0 ;; esac      # half written: a second look
        true >"$T/request"; set -- request "$words"
    fi
    helping=$up
    sh "$G/run/helper.sh" "$@" >/dev/null 2>&1 </dev/null 3<&- & echo $! >"$T/helping"
}
measure() {                                     # km or miles in the car's own menu? helper.sh asks, beside everything else. First until it is known, then only while a page is open:
    if [ -e "$T/measured" ] || [ $measures -ge 5 ]; then     # each question opens a new door in the NAC's sensor service, so every two minutes at most, and not without end
        at=; [ ! -s "$T/motion" ] || read -r at rest <"$T/motion"
        case $at in ''|*[!0-9]*) return 0 ;; esac
        [ $((up-at)) -le 4 ] || return 0
    fi
    measures=$((measures+1)) measure_at=$((up+120))
    sh "$G/run/helper.sh" measure >/dev/null 2>&1 </dev/null 3<&- &
}
aside() {                                       # everything of Garage: nobody knows yet what was wrong
    uncover; [ -z "$(pid_of garaged)" ] || stop_reader
    say "stepped aside until the next start: $1"
}
confirm() {                                     # this start was good; "good" holds the versions that had one, "on" asks for that
    v=$(cat "$G/run/version" 2>/dev/null)
    [ -z "$v" ] || grep -qxF "$v" "$S/good" 2>/dev/null || put "$S/good" "$(tail -n 4 "$S/good" 2>/dev/null; echo "$v")"
    n=$(number "$S/crashes"); [ "$n" = 0 ] || put "$S/crashes" "$n good"
    confirmed=1; rm -f "$S/starts"; say "start confirmed after $up s"
}
going_down() {                                  # shut down properly before it was confirmed, and the NAC's recovery had nothing to do: neither good nor failed
    [ -z "$confirmed" ] && [ -e "$T/applied" ] && [ "$(recovers)" = "$(cat "$T/recovers" 2>/dev/null)" ] || return 0
    n=$(($(number "$S/starts")-1))
    if [ $n -gt 0 ]; then put "$S/starts" $n; else rm -f "$S/starts"; flush "$S"; fi
}
guard() {
    [ -e "$T/applied" ] || [ -s "$T/undo" ] || return 0
    [ "$(cat "$T/applied" 2>/dev/null)" != begun ] || aside "the start was cut off in the middle"
    tripped; write_mods; designs
    look
    n=0; while [ $n -lt 10 ] && { [ $n -lt 2 ] || [ -s "$T/bands" ]; }; do n=$((n+1)); sleep 2; done      # an open design may hide the bands once more, and gives them back
    bands_back                                  # by itself within 18 s, when it sees that nobody watches any more. Should it end before that, they are given back here
    n=0; while helping && [ $n -lt 200 ]; do n=$((n+1)); sleep 1; done      # with the guard systemd would end a helper that is just changing a mod, in the middle
    while [ -s "$T/undo" ]; do                  # no pages, but a change nobody said yes to is still to be taken back
        uptime_s; [ "$up" -lt $UNDO ] || { sh "$G/run/helper.sh" apply >/dev/null 2>&1; return 0; }
        sleep 5
    done
}
look() {                                        # a look every 2 s; while all is well it starts no program at all
    trap 'going_down; exit 0' TERM INT
    up=0 helping=0 half= measures=0 measure_at=$CONFIRM; [ -x "$G/bin/garage-ask" ] || measures=99
    count=0 tick=0 stops=0 since= confirmed= quiet= beat= still=0
    again=; [ ! -s "$T/stamps" ] || again=1     # the guard was ended and started again: did a program crash meanwhile? It may be running again by now
    [ -e "$S/starts" ] || confirmed=1
    off_was=$(cat "$S/off" 2>/dev/null)         # in a trial start it is there from the beginning
    for name in $(programs); do
        grep -q "^$name " "$T/stamps" 2>/dev/null || echo "$name $(stamp "$(unit_of "$name")")" >>"$T/stamps"
        count=$((count+1)); eval "name$count=\$name pid$count= seen$count= old$count=\$(sed -n 's/^$name //p' \"\$T/stamps\")"
    done
    echo $$ >"$T/guard"
    rm -f "$T/wait"; wait_by=sleep              # reading from an empty pipe with a time limit waits as well, without a new program each time
    [ -z "$R" ] && mkfifo "$T/wait" 2>/dev/null && exec 3<>"$T/wait" && wait_by=read
    while [ -e "$T/applied" ]; do
        i=0 missing=
        while [ $i -lt $count ]; do
            i=$((i+1)); eval "name=\$name$i p=\$pid$i seen=\$seen$i old=\$old$i"
            [ -n "$p" ] && [ -d "$PROC/$p" ] && continue
            gone=$p
            [ -z "$gone" ] || { uncover "$name"; sleep 1; } # first the NAC's own page back, then ask why: it may be starting again
            if [ -n "$gone$seen$again" ] || [ $((tick%3)) = 2 ]; then
                now=$(stamp "$(unit_of "$name")")
                if [ "$now" != "$old" ] || { [ -n "$gone" ] && [ "$now" = unknown ]; }; then
                    uncover
                    n=$(($(number "$S/crashes")+1)); put "$S/crashes" $n; news "crash $name"
                    if [ $n -ge $CRASHES ]; then off "$name crashed in $n starts in a row" itself; else aside "$name crashed"; fi
                    return 0
                fi
            fi
            if [ -n "$gone" ]; then             # no crash: the NAC stopped it, or somebody did by hand
                stops=$((stops+1))
                [ $stops -le $STOPS ] || { aside "programs were stopped $stops times"; return 0; }
                [ -e "$T/applied" ] || return 0 # switched off meanwhile, from the laptop
                cover || { aside "$why"; return 0; }
                [ "$(cat "$S/off" 2>/dev/null)" = "$off_was" ] || { uncover; return 0; }        # or while it was laying them: off, install and uninstall write that first
                say "$name was stopped by the NAC, no crash"
            fi
            p=$(pid_of "$name"); [ -z "$p" ] || seen=1
            [ -n "$p" ] || missing=1
            eval "pid$i=\$p seen$i=\$seen"
        done
        again=; uptime_s; tick=$((tick+1)); echo "$up" >"$T/alive"      # the pages see by it that somebody watches
        if [ -s "$T/bands" ]; then              # a design says once a second that it is still there
            was=$beat; read -r beat <"$T/bands"; still=$((still+1)); [ "$beat" = "$was" ] || still=0
            [ $still -lt 4 ] || bands_back
        fi
        if [ -s "$T/request" ]; then helper request; elif [ -s "$T/undo" ] && [ "$up" -ge $UNDO ]; then helper apply
        elif [ ! -e "$T/detected" ] && [ "$up" -ge $CONFIRM ] && [ -x "$G/bin/garage-coding" ] && ! helping; then : >"$T/detected"; helper detect; fi      # what the car says, once
        if [ $measures -lt 40 ] && [ "$up" -ge $measure_at ]; then measure; fi
        if [ -n "$missing" ]; then
            since=
            if [ -z "$confirmed" ] && [ "$up" -ge "$GIVE_UP" ]; then aside "not all programs were running after $up s"; return 0; fi
        else
            [ -n "$since" ] || since=$up
            [ -n "$confirmed" ] || [ "$up" -lt $CONFIRM ] || [ $((up-since)) -lt 20 ] || confirm
            if [ -z "$quiet" ] && [ $((up-since)) -ge $QUIET ]; then quiet=1; rm -f "$S/crashes"; fi
        fi
        if [ $wait_by = read ]; then read -t 2 -r nothing <&3; else sleep 2; fi
    done
}

reader() {
    case $(cat "$T/applied" 2>/dev/null) in ''|begun) exit 0 ;; esac
    [ -x "$G/bin/garaged" ] || exit 0
    n=0; while [ ! -e "$DEVICE" ] && [ $n -lt 60 ]; do sleep 1; n=$((n+1)); done       # early after the start the car's messages may not be there yet
    [ -e "$T/applied" ] || exit 0               # switched off meanwhile
    cd / || exit 0
    song= height=; rm -f "$T/height"
    prune
    [ ! -x "$G/bin/garage-song" ] || ! shown designs || song=yes                 # which song plays, for the designs
    [ ! -x "$G/bin/garage-height" ] || ! shown height || height=yes              # how high the car is, for the hills of a drive
    # Both end together with the recorder, and nothing waits for them. FROM THE TRAP ON NO OTHER COMMAND: the NAC's shell waits for one until all its children have ended, so until these two do: for ever
    trap '' CHLD
    if [ -n "$song" ]; then "$G/bin/garage-song" -r "$T" </dev/null >/dev/null 2>&1 & fi
    if [ -n "$height" ]; then "$G/bin/garage-height" -o "$T/height" </dev/null >/dev/null 2>&1 & fi
    exec "$G/bin/garaged" -r "$T" -D "$G/data" -c "$G/garage.conf"
}
stop_reader() {                                 # it saves the open drive before it ends
    systemctl stop garaged.service 2>/dev/null; p=$(pid_of garaged); [ -z "$p" ] || kill "$p" 2>/dev/null
    n=0; while [ $n -lt 10 ] && [ -n "$(pid_of garaged)" ]; do n=$((n+1)); usleep 500000; done
}
close_drive() {                                 # the recorder that wrote the open drive also closes it: another version may keep it in another form
    [ -n "$(ls "$G"/data/current.bin "$G"/data/held*.bin 2>/dev/null)" ] || return 0
    [ -x "$G/bin/garaged" ] || return 0
    mkdir -p "$T/closing"; "$G/bin/garaged" -r "$T/closing" -D "$G/data" -c "$G/garage.conf" -e 4000000000 --replay /dev/null >/dev/null 2>&1
    rm -rf "${T:?}/closing"
}

off() {                                         # [WHY [itself]]: itself = this version has to prove itself anew
    why=${1:-by hand}
    mkdir -p "$S"
    put "$S/off" "$why" || { rm -f "$S/log" "$S/helper.log"; put "$S/off" "$why"; }; noted=$?     # no room: the logs make some
    rm -f "$S/once" "$S/starts" "$S/crashes"; [ "$2" != itself ] || rm -f "$S/good"; flush "$S"
    uncover
    [ -z "$(pid_of garaged)" ] || stop_reader   # it saves the open drive first
    [ $noted = 0 ] || { say "NOT switched off for good: the NAC can't save anything in /opt. The pages are gone until the next start"; return 1; }
    say "switched off: $why"
    cat "$S/pending" "$S/asking" 2>/dev/null | grep -q . && echo "a change of a mod that nobody said yes to is taken back at the next start"
    return 0
}
fit_to_run() {                                  # for on and once
    [ "$(cat "$S/off" 2>/dev/null)" != "$UNFINISHED" ] || { echo "not switched on: $UNFINISHED"; return 1; }
    ! bad=$(damaged) || { echo "not switched on: a file of Garage is damaged: $bad. Run install again"; return 1; }
}
begin_anew() {                                  # every count from zero; the recovery's plan and report too, or it would switch off again at once
    rm -f "$S/starts" "$S/crashes"; flush "$S"
    [ ! -e "$K/rescue.sh" ] || sh "$K/rescue.sh" reset >/dev/null
}
on() {
    fit_to_run || return 1
    if ! grep -qxF "$(cat "$G/run/version" 2>/dev/null)" "$S/good" 2>/dev/null; then
        if [ -e "$S/once" ]; then echo "not switched on: the trial start is still to come. Restart the NAC, and wait two minutes in it"
        else echo "not switched on: the trial start was not confirmed (status says more). Make another one first: once, then restart the NAC"; fi
        return 1
    fi
    begin_anew; rm -f "$S/once" "$S/off"; flush "$S"
    [ ! -e "$S/off" ] || { say "NOT switched on: the NAC can't change anything in /opt"; return 1; }
    say "switched on; the tile is there after the next start"
}
once() { fit_to_run && trial "$(cat "$S/off" 2>/dev/null)"; }
trial() {                                       # WHY IT IS OFF: the next start is with Garage, the one after it is not
    put "$S/off" "${1:-only trial starts so far}" && { begin_anew; put "$S/once" yes; } ||
        { say "no trial start: the NAC can't save anything in /opt"; return 1; }
    say "the next start is a trial start"
}

restart_programs() {
    for p in $(programs); do
        echo "restarting $p"
        $RESTART "$(unit_of "$p").service" || { echo "$p does not start again"; return 1; }
    done
}
try() {                                         # the new version lies in /tmp/garage-try; only an empty folder is made in /opt
    [ -e "$PAGES" ] && { echo "Garage is installed or being tried already"; return 1; }
    [ -e "$R/tmp/garage-try/pages/pages.txt" ] || { echo "no files in /tmp/garage-try"; return 1; }
    mkdir -p "$G" "$T" && mount -o bind "$R/tmp/garage-try" "$G" || return 1
    mkdir -p "$S" "$G/data"; for_pages; rm -f "$T/stamps"
    cover || { echo "nothing done: $why"; try_end; return 1; }
    restart_programs || { try_end; return 1; }
    ( trap '' HUP; sh "$G/run/garage.sh" guard >/dev/null 2>&1 </dev/null & )
    ( trap '' HUP; sh "$G/run/garage.sh" reader >/dev/null 2>&1 </dev/null & )
    say "tried from memory: gone after a restart of the NAC"
}
try_end() {
    [ -d "$R/tmp/garage-try" ] || { echo "nothing is being tried"; return 1; }
    was=$(programs); units=$(awk '{print $6}' "$PAGES" 2>/dev/null)
    uncover; stop_reader
    sleep 3                                     # the guard ends by itself when nothing is laid over any more
    umount "$G" 2>/dev/null || umount -l "$G"; rmdir "$G" 2>/dev/null
    [ -z "$was" ] || for u in $units; do echo "restarting $u"; $RESTART "$u.service"; done
    echo "the NAC's own pages are back"
}

ETC=$R/etc/systemd/system
root_ro() { awk '$2=="/" {o=$4} END {exit o !~ /(^|,)ro(,|$)/}' "$PROC/mounts" 2>/dev/null; }
writable() {                                    # the system partition is writable only for this, and then as it was before: on some NACs it is writable all the time
    ro=; ! root_ro || ro=1
    [ -z "$ro" ] || mount -o remount,rw "$R/" || return 1
    "$@"; code=$?; sync
    [ -z "$ro" ] || mount -o remount,ro "$R/" 2>/dev/null; [ -z "$ro" ] || root_ro || say "the system partition is still writable: the next restart sets it back"
    return $code
}
hangs_in() { sed -n 's/^WantedBy=//p' "$1" | tr -d '\r' | head -n 1; }      # UNIT FILE -> the target that starts it
units_there() {                                 # all as in this version? Then nothing has to be written to the system partition
    for u in "$G"/units/*.service; do
        n=${u##*/}; [ "$(sum "$u")" = "$(sum "$ETC/$n")" ] && [ -e "$ETC/$(hangs_in "$u").wants/$n" ] || return 1
    done
}
put_units() {
    for u in "$G"/units/*.service; do
        n=${u##*/} w=$ETC/$(hangs_in "$u").wants
        mkdir -p "$w" && cp "$u" "$ETC/$n.new" && [ "$(sum "$u")" = "$(sum "$ETC/$n.new")" ] && flush "$ETC/$n.new" && mv -f "$ETC/$n.new" "$ETC/$n" &&
            ln -sf "/etc/systemd/system/$n" "$w/$n" || return 1
    done
}
our_units() { echo garage garage-guard garaged; [ "$1" != all ] && [ "$(cat "$K/mode" 2>/dev/null)" = on ] || echo garage-rescue garage-rescue-watch; }       # [all]. A recovery that is "on" looks after the mods too: it stays without Garage
take_units() { for n in "$@"; do rm -f "$ETC"/*.wants/$n.service "$ETC/$n.service" "$ETC/$n.service.new"; done; }
install() {                                     # DIR: the new version is checked and copied beside the present one before anything is replaced
    new=$1
    [ -e "$R/tmp/garage-try/pages" ] && [ -e "$PAGES" ] && [ ! -e "$G/installed" ] && { echo "first end the trial from memory: try-end"; return 1; }
    ! helping || { echo "a page is changing something right now. Wait a moment, then again"; return 1; }
    [ -s "$new/files.md5" ] || { echo "no complete version in $new"; return 1; }
    ( cd "$new" && md5sum -c files.md5 >/dev/null 2>&1 ) || { echo "a file in $new is damaged, nothing changed"; return 1; }
    while read -r stock changed place file rest; do
        have=$(sum "$UI/$place")
        [ "$have" = "$stock" ] || [ "$have" = "$(awk -v f="$file" '$4==f {print $2}' "$PAGES" 2>/dev/null)" ] ||
            { echo "$file on this NAC is not the expected stock page, nothing changed"; return 1; }
    done <"$new/pages/pages.txt"
    free=$(df -k "$R/opt" | awk 'NR>1 {v=$(NF-2)} END {print v}')
    [ "${free:-0}" -ge 8192 ] || { echo "less than 8 MB free in /opt, nothing changed"; return 1; }
    was=; [ -e "$G" ] || was=nothing
    beside "$new" || { echo "copying to /opt failed, nothing changed"; rm -rf "${G:?}/new"; [ -z "$was" ] || rm -rf "${G:?}"; return 1; }
    # from here on something changes. Cut off anywhere below: the next start is without Garage and says why
    put "$S/off" "$UNFINISHED" || { echo "the NAC can't save anything in /opt, nothing changed"; rm -rf "${G:?}/new"; return 1; }
    rm -f "$S/once"; uncover; stop_reader; close_drive
    was=$(cat "$G/run/version" 2>/dev/null) now=$(cat "$G/new/run/version" 2>/dev/null)
    [ -z "$was" ] || [ "${was%% *}" = "${now%% *}" ] || put "$S/previous" "$was"        # what "back" brings back
    rm -rf "${G:?}/old"; mkdir "$G/old"
    for d in $FOLDERS; do
        { [ ! -e "$G/$d" ] || mv "$G/$d" "$G/old/$d"; } && mv "$G/new/$d" "$G/$d" || { say "replacing $d failed: $UNFINISHED"; return 1; }
    done
    mv -f "$G/new/installed" "$G/installed"; rm -rf "${G:?}/new" "${G:?}/old"
    [ -e "$G/garage.conf" ] || cp "$new/garage.conf" "$G/garage.conf"
    [ "$(sum "$G/garage.conf")" = "$(sum "$new/garage.conf")" ] || echo "the settings that are on the NAC stay (garage.conf). To send yours: settings"
    sync
    ! bad=$(damaged) || { off "a file of Garage is damaged: $bad. Run install again"; return 1; }
    if ! units_there; then
        writable put_units || { writable take_units $(our_units); off "the start units could not be written"; return 1; }
        systemctl daemon-reload 2>/dev/null
    fi
    put_rescue || say "the recovery could not be installed; Garage works without it"
    [ ! -d "$new/designs" ] || take_designs "$new/designs" || say "could not be saved, Garage works without:$bad (designs)"
    say "installed: ${now:-no version named}"
    trial
}
put_rescue() {                                  # into its own folder. A new one only watches: "on" is a decision of its own
    [ -e "$G/run/rescue.sh" ] || return 0       # an older version of Garage has none; the one that is there stays
    mkdir -p "$K" && cp "$G/run/rescue.sh" "$K/rescue.sh.new" && [ "$(sum "$G/run/rescue.sh")" = "$(sum "$K/rescue.sh.new")" ] && flush "$K/rescue.sh.new" &&
        mv -f "$K/rescue.sh.new" "$K/rescue.sh" && flush "$K" && { [ -s "$K/mode" ] || put "$K/mode" watch; }
}
beside() {                                      # DIR: the whole new version into /opt/garage/new, compared there with its own list
    rm -rf "${G:?}/new"; mkdir -p "$G/new" "$S" "$G/data" || return 1
    for d in $FOLDERS; do cp -r "$1/$d" "$G/new/$d" || return 1; done
    chmod 755 "$G"/new/bin/* "$G"/new/run/*.sh; grep -v -e ' installer.sh$' -e ' designs/' "$1/files.md5" >"$G/new/installed"; sync        # installer.sh: this script, sent along with an older version. Designs have lists of their own
    ( cd "$G/new" && grep -v ' garage.conf$' installed | md5sum -c >/dev/null 2>&1 )
}
units_left() { for n in "$@"; do [ ! -e "$ETC/$n.service" ] && [ -z "$(ls "$ETC"/*.wants/$n.service 2>/dev/null)" ] || return 0; done; return 1; }
uninstall() {                                   # [all]: first off, then the start units, and the files only when no unit waits for them any more
    ! helping || { echo "a page is changing something right now. Wait a moment, then again"; return 1; }
    mkdir -p "$S" "$T"; put "$S/off" "it is being removed" || { echo "the NAC can't change anything in /opt. Nothing was removed"; return 1; }
    rm -f "$S/once"
    open=; for f in changing pending asking; do [ ! -s "$S/$f" ] || open="$open $f"; done
    if [ -n "$open" ]; then                     # a change of a mod that nobody said yes to. All on one list, the newest first: an older version of the helper only knows that one
        notes=$(cat "$S/changing" "$S/pending" "$S/asking" 2>/dev/null)
        [ -n "$notes" ] && put "$S/asking" "$notes" && rm -f "$S/changing" "$S/pending" && open=asking
        sh "$G/run/helper.sh" marks $open; sh "$G/run/helper.sh" apply
    fi
    uncover; stop_reader; [ "$1" = all ] || close_drive
    names=$(our_units "$1"); writable take_units $names; systemctl daemon-reload 2>/dev/null
    ! units_left $names || { say "The start entries could not be removed. Garage is off and does nothing. Restart the NAC, then uninstall again"; return 1; }
    case $names in *rescue*) systemctl stop garage-rescue-watch.service 2>/dev/null; rm -rf "${K:?}" ;; esac
    if [ "$1" = all ]; then rm -rf "${G:?}"; else for d in $FOLDERS designs state installed new old; do rm -rf "${G:?}/$d"; done; fi
    sync; rm -rf "${T:?}"
    for d in run units state; do [ ! -e "$G/$d" ] || { echo "The files in /opt/garage could not be removed. Garage does not start any more. Restart the NAC, then uninstall again"; return 1; }; done
    echo "removed; the NAC's own pages are back after a restart$([ -d "$G/data" ] && echo ', the drives are still in /opt/garage/data')"
}

status() {
    [ ! -e "$K/rescue.sh" ] || sh "$K/rescue.sh" acted       # first of all, if it ever had to
    if [ ! -e "$PAGES" ] && [ ! -s "$S/off" ]; then echo "Garage is not installed"; [ ! -e "$K/rescue.sh" ] || sh "$K/rescue.sh" status; return 0; fi
    [ ! -e "$G/installed" ] || ! bad=$(damaged) || echo "!! a file of Garage is damaged: $bad. Run install again"
    [ -e "$G/installed" ] && echo "installed in /opt/garage ($(du -sk "$G" | cut -f1) kB)" || echo "running from memory only (try)"
    if [ -e "$S/off" ]; then echo "switched OFF: $(cat "$S/off")$([ -e "$S/once" ] && echo ' - but the next start is a trial start')"; else echo "switched on"; fi
    if [ -e "$T/applied" ]; then echo "pages laid over at $(cat "$T/applied") s after the start"; else echo "no page laid over now"; fi
    echo "starts not confirmed: $(number "$S/starts"), starts with a crash: $(number "$S/crashes")"
    [ ! -d "$G/designs" ] || design list | sed 's/^/design: /'
    parts=$(sed -n 's/^\([a-z]*\)=on.*/\1/p' "$G/garage.conf" | tr '\n' ' ')
    echo "version $(cat "$G/run/version" 2>/dev/null)$([ -s "$S/previous" ] && echo ", before it $(cat "$S/previous")"); parts that are switched on: ${parts:-none}"
    [ -s "$T/broken" ] && echo "!! a page could not be opened: $(head -n 1 "$T/broken" | cut -c1-60 | tr -dc 'A-Za-z0-9 .'). Install again"
    [ -s "$S/pending" ] && echo "changed mods, waiting for a restart: $(tr '\n' ';' <"$S/pending")"
    [ -s "$S/asking" ] && echo "changed mods, waiting for a yes on the screen: $(tr '\n' ';' <"$S/asking")"
    while read -r stock changed place file program unit; do
        have=$(sum "$UI/$place")
        case $have in "$stock") w="the NAC's own" ;; "$changed") w="Garage's" ;; *) w="UNKNOWN" ;; esac
        echo "$file: $w page in place; $program: $([ -n "$(pid_of "$program")" ] && echo runs || echo 'does not run')"
    done <"$PAGES"
    echo "guard: $([ -d "$PROC/$(cat "$T/guard" 2>/dev/null || echo none)" ] && echo runs || echo 'does not run')"
    p=$(pid_of garaged)
    echo "reader: $([ -n "$p" ] && echo runs || echo 'does not run') $(cat "$T/reader.json" 2>/dev/null)"
    ls -l $PROC/[0-9]*/fd 2>/dev/null | awk '/\/fd:$/ { sub(/\/fd:$/, ""); sub(/^.*\//, ""); p = $0 } / -> .*\/vuc_spy$/ { if (!n[p]++) print p }' |
        while read -r p; do echo "reads the car's messages: $(cat "$PROC/$p/comm" 2>/dev/null)"; done
    if [ -e "$K/rescue.sh" ]; then sh "$K/rescue.sh" status; else echo "recovery: not installed"; fi
    echo "last lines of the log:"; tail -n 8 "$S/log" 2>/dev/null
}

case $1 in
    start|guard|reader|on|once|try|status|mods|versions) "$1" ;;
    off|install|uninstall|news|log|design) c=$1; shift; "$c" "$@" ;;
    shown) shown "$2" ;;                        # for helper.sh
    word) installer_word "$2" ;;
    try-end) try_end ;;
    *) sed -n '2,26p' "$0"; exit 2 ;;
esac

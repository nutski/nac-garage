#!/bin/sh
# helper.sh - does the few things a page of Garage may ask for. A page can start no program: it writes one line into
# /tmp/garage/request, the guard (garage.sh) sees it within 2 s and starts this script beside itself, one at a time.
#
#   request "NUMBER WORDS end"     price KWH LITRE LOST eur|lei|gbp | record on|off | plug off|5..80 | units car|metric|uk | best clear | design NAME|none | told      only Garage's own files
#                                  paper add KIND FIRST LAST KM0 KM1 NAME | paper set ID FIRST LAST KM0 KM1 NAME | paper del ID | paper seen ID STEP STEP
#                                  mod NN on|off | adjust NN KEY=VALUE ... | before NN            the mods of nac_unchained
#                                  keep | undo                                                    the question after the restart
#                                  massage driver|passenger                                       opens the car's own massage screen of that seat (garage-seat)
#                                  config KEY VALUE                                               one line of garage.conf (car, massage, rear, carline, the parts)
#   marks LIST ... | apply         the old state back: first the marks and the settings (garage.sh start), then the mods' own scripts
#                                  (guard, when the NAC has started). LIST: changing (cut off in the middle), pending (made, waiting for
#                                  a restart), asking (the page asked "keep it?", and nobody said yes)
#
#   measure                        asks the NAC whether the car's own menu is set to km or miles (guard, now and then)
#
# The answer for the page is /tmp/garage/answer.json. Everything that is not on these lists is refused; for the mods the car must
# stand. A mod is switched the way its author made it: the file DISABLED in its folder, then its own feature-apply.sh. Its settings
# file is changed line by line, whole or not at all. This script never restarts anything.
R=${GARAGE_ROOT:-}                              # tests: a folder that stands for /
G=$R/opt/garage; T=$R/tmp/garage; S=$G/state; D=$G/data
N=$R/opt/nac-unchained; F=$N/features
PROC=${GARAGE_PROC:-/proc}
umask 022; set -f                               # set -f: no word of a request ever becomes a file name
export NACU_ROOT=$R                             # the mods' own word for the same, empty on the NAC
id=0

flush() { fsync "$@" 2>/dev/null || sync; }     # only these files, not everything the NAC has still to write
put() {                                         # FILE TEXT: written beside it, read again, then moved over it
    printf '%s\n' "$2" 2>/dev/null >"$1.new" && flush "$1.new" && [ "$(cat "$1.new" 2>/dev/null)" = "$2" ] && mv -f "$1.new" "$1" && { flush "${1%/*}" || flush "${1%/*}" || true; } && return 0      # once it is moved it counts: never "nothing was changed" after that
    rm -f "$1.new" 2>/dev/null; return 1
}
say() { sh "$G/run/garage.sh" log "$*"; }       # Garage's own log
answer() {                                      # 1|0 TEXT: for the page; ends the script
    text=$(printf '%s' "$2" | tr -d '"\\' | tr '\000-\037' ' ' | cut -c1-240)
    printf '{"id":"%s","ok":%s,"text":"%s"}\n' "$id" "$1" "$text" >"$T/answer.new" && mv -f "$T/answer.new" "$T/answer.json"
    exit $((1-$1))
}
refuse() { answer 0 "$1"; }
part() { sh "$G/run/garage.sh" shown "$1" || refuse "This part of Garage is not switched on (Settings, Pages)."; }

stands() {                                      # 0 stands, 1 moves, 2 nobody knows. The reader says it once a second while a page is open
    read -r up rest <"$PROC/uptime"; up=${up%%.*} at= how=
    [ -f "$T/motion" ] && read -r at how <"$T/motion"
    case $at in ''|*[!0-9]*) return 2 ;; esac
    [ $((up-at)) -le 3 ] && [ $((at-up)) -le 1 ] || return 2
    case $how in stands) return 0 ;; moves) return 1 ;; *) return 2 ;; esac
}
parked() {                                      # for the mods
    stands
    case $? in 0) ;; 1) refuse "Only while the car stands." ;; *) refuse "Garage does not know whether the car stands. Nothing was changed." ;; esac
    [ -e "$G/installed" ] || refuse "Only when Garage is installed: tried from memory it could not take a change back."
    p=; [ ! -s "$R/tmp/garage-busy/who" ] || read -r p rest <"$R/tmp/garage-busy/who"
    [ ! -d "$PROC/${p:-none}" ] || refuse "The laptop is changing something right now. Nothing was changed."
}
number() { case $1 in ''|*[!0-9]*|0?*|????*) return 1 ;; esac; [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }      # WORD FROM TO
even() { [ $(($1%2)) = 0 ]; }

# ---- Garage's own files ----
price() {                                       # one line a day; drives before it keep the older line
    [ $# = 4 ] || refuse "Not a price."
    for x in "$1" "$2"; do
        case $x in ''|.*|*.|*.*.*|*[!0-9.]*|???????*) refuse "Not a price." ;; esac
        [ "${x%%.*}" -le 99 ] || refuse "Not a price."
    done
    number "$3" 0 40 || refuse "Not a share."
    case $4 in eur|lei|gbp) ;; *) refuse "Not a currency." ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    day=${GARAGE_TODAY:-$(date +%Y-%m-%d)}
    case $day in 202[5-9]-*|20[3-9]?-*) ;; *) refuse "The NAC does not know today's date yet." ;; esac
    old=; [ ! -s "$D/prices.csv" ] || old=$(cat "$D/prices.csv") || refuse "The prices could not be read. Nothing was changed."
    new=$(printf '%s\n' "$old" | awk -F';' -v day="$day" -v new="$1;$2;$3;$4" 'BEGIN { print "# from;one kWh;one litre;% lost while charging;money" }
        /^#/ || NF != 5 || $1 >= day { next }
        { print; last = $2 ";" $3 ";" $4 ";" $5 }
        END { if (last != new) print day ";" new }') || new=
    [ -n "$new" ] && put "$D/prices.csv" "$new" || refuse "The price could not be saved (no room?)."
    say "prices: $1 a kWh, $2 a litre, $3 % lost, $4"
    answer 1 "Saved."
}
setting() {                                     # KEY VALUE ...: these lines of settings.txt, all at once. The others stay
    old=; [ ! -s "$D/settings.txt" ] || old=$(tr -d '\r' <"$D/settings.txt") || refuse "The settings could not be read. Nothing was changed."
    new=$old
    while [ $# -ge 2 ]; do new=$(printf '%s\n' "$new" | with_line "$1" "$2" | sed '/^$/d') && [ -n "$new" ] || refuse "It could not be saved (no room?)."; shift 2; done
    put "$D/settings.txt" "$new" || refuse "It could not be saved (no room?)."
}
plug() {                                        # below how many % the car asks for its cable when it is switched off
    case $1 in off) ;; *) number "$1" 5 80 || refuse "Not a limit." ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    setting plug "$1"
    say "remind to plug in: $1"
    answer 1 "$([ "$1" = off ] && echo 'No reminder any more.' || echo "Garage reminds you below $1 %.")"
}
units() {                                       # how distances, speeds and consumption are shown. unitsfrom: what garage.conf said then; once the installer sends another word there, that one counts (Format.js, units)
    part settings
    case $1 in car|metric|uk) ;; *) refuse "Car, metric or UK?" ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    from=$(tr -d '\r' <"$G/garage.conf" 2>/dev/null | sed -n 's/^units=//p' | tail -n 1); case $from in metric|uk) ;; *) from=car ;; esac
    setting units "$1" unitsfrom $from
    say "units: $1"
    case $1 in car) answer 1 "Shown as in the car's own menu from now on." ;; uk) answer 1 "Shown in miles from now on." ;; *) answer 1 "Shown in kilometres from now on." ;; esac
}
measure() {                                     # -> DATA/measure.txt: uk or metric, for the pages. Out of the car's message 0x260: bit 0 is 1 while its units are valid, and only then bit 6 counts: 0 km, 1 miles.
    case $(sed -n 's/^BUILD_ID=.*NAC_SOC_SYS_\([0-9.]*\)_.*/\1/p' "$R/etc/os-release" 2>/dev/null) in       # the NAC's numbers for the two are others in each firmware: read in SensorFramework
        44.07.33.32) v=571 m=573 ;;             # and libHMIMasterLib of these two. In another one the same numbers may be anything, so there nobody asks
        44.06.44.22) v=558 m=560 ;;
        *) return 1 ;;
    esac
    rm -f "$T/measure"                          # garage-ask leaves a zero out: so km is "valid, and no word about miles"
    "$G/bin/garage-ask" -t 1 -o "$T/measure" $m $v >/dev/null 2>&1 </dev/null
    valid= miles=0
    [ ! -s "$T/measure" ] || while read -r n x rest; do case $n in $v) valid=$x ;; $m) miles=$x ;; esac; done <"$T/measure"
    case $valid$miles in 10) is=metric ;; 11) is=uk ;; *) return 1 ;; esac
    was=; [ ! -s "$D/measure.txt" ] || read -r was <"$D/measure.txt"
    [ "$is" = "$was" ] || { put "$D/measure.txt" "$is" && say "the car's own menu says: $is"; } || return 1
    true >"$T/measured"                         # for the guard: known since this start
}
record() {
    case $1 in on|off) ;; *) refuse "On or off?" ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    if [ "$1" = on ] && grep -q '^record=off' "$D/settings.txt" 2>/dev/null; then setting record on from "$(date +%s)"       # from: for the pages. What was driven before that, nobody knows
    else setting record "$1"; fi
    say "record drives: $1"
    answer 1 "$([ "$1" = on ] && echo 'Drives are recorded from now on.' || echo 'Drives are not recorded any more.')"
}
SHOWS="mycar live drives health papers designs massage sport break energy trip height
mycar.overview mycar.battery mycar.range mycar.engine mycar.consumers mycar.trips live.consumption live.charging live.power
drives.now drives.drive drives.since drives.charges drives.last drives.regular drives.history health.battery health.alerts health.service"
visible() {                                     # show NAME on|off: what the owner wants to see (car/qml/Parts.js has the names and the rule)
    [ $# = 2 ] || refuse "Not understood."
    case " $(echo $SHOWS) " in *" $1 "*) ;; *) refuse "Which part?" ;; esac
    case $2 in on|off) ;; *) refuse "On or off?" ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    w=$(sh "$G/run/garage.sh" word "$1")
    case $w in on|off) ;; *) refuse "Garage does not know what is set. Nothing was changed." ;; esac
    setting "show.$1" "$2:$w"
    say "show $1: $2"
    case $1:$2 in height:*|designs:on) answer 1 "Saved. It counts after a restart of the screen." ;; papers:off) answer 1 "Hidden. Its reminders are silent while it is hidden." ;; esac
    answer 1 "$([ "$2" = on ] && echo 'It is shown.' || echo 'It is hidden.')"
}
best() {
    part sport; [ "$1" = clear ] || refuse "What should be done with the best times?"
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    rm -f "$D/best.csv"; sync
    [ ! -e "$D/best.csv" ] || refuse "The best times could not be deleted."
    say "best times deleted"
    answer 1 "The best times are deleted."
}
score() {                                       # night|quiz|yourself NUMBER: the best result of a game on the page Break. Only a better one is kept
    part break; [ $# = 2 ] || refuse "Not a result."
    case $1 in night|quiz|yourself) ;; *) refuse "Which game?" ;; esac
    case $2 in ''|*[!0-9]*|0*|???????*) refuse "Not a result." ;; esac
    old=; [ ! -s "$D/scores.txt" ] || old=$(tr -d '\r' <"$D/scores.txt") || refuse "It could not be saved."
    is=$(printf '%s\n' "$old" | sed -n "s/^$1=\([0-9]\{1,6\}\)$/\1/p" | head -n 1)
    [ "${is:-0}" -lt "$2" ] || answer 1 "Not better than before."
    new=$(printf '%s\n' "$old" | with_line "$1" "$2" | sed '/^$/d') && [ -n "$new" ] && put "$D/scores.txt" "$new" || refuse "It could not be saved (no room?)."
    answer 1 "Saved."
}
design() {                                      # NAME: this one opens together with Garage; live: the page Live, which is always there; none: the start page
    [ $# = 1 ] || refuse "Which design?"
    case $1 in live|none) ;; *) part designs ;; esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    case $1 in
        ''|-*|*[!a-z0-9-]*) refuse "Which design?" ;;
        none) rm -f "$S/design"; flush "$S"; [ ! -e "$S/design" ] || refuse "It could not be saved."; say "no design opens together with Garage"; answer 1 "Garage opens with its start page." ;;
        live) ;;
        *) [ -s "$G/designs/$1/Main.qml" ] || refuse "This design is not on the NAC." ;;
    esac
    put "$S/design" "$1" || refuse "It could not be saved (no room?)."
    [ "$1" != live ] || { say "the page Live opens together with Garage"; answer 1 "Garage opens with the page Live."; }
    say "the design $1 opens together with Garage"
    answer 1 "It opens together with Garage from now on."
}

config() {                                      # KEY VALUE: one line of garage.conf, from the tab Config. Only these keys and words
    part settings; [ $# = 2 ] || refuse "Not a setting."
    v=$2
    case $1 in
        car) case $v in 508|508-pse) kind=hybrid ;; 508-diesel) kind=diesel ;; e2008) kind=electric ;; *) refuse "Which car?" ;; esac ;;
        massage|rear) case $v in auto|on|off) ;; *) refuse "Auto, on or off?" ;; esac ;;
        massage_seats) case $v in driver|passenger|both) ;; *) refuse "Which seat?" ;; esac ;;
        carline) case $v in auto) v= ;; *) number "$v" 1 36 || refuse "Not a picture number." ;; esac ;;
        cold_oil) number "$v" 0 90 || refuse "Not a temperature." ;;
        sport|papers|break|designs|switches|adjust|detect|massage_start) case $v in on|off) ;; *) refuse "On or off?" ;; esac ;;
        *) refuse "This setting is not changed from the screen." ;;
    esac
    stands; [ $? != 1 ] || refuse "Only while the car stands."
    old=$(tr -d '\r' <"$G/garage.conf") && [ -n "$old" ] || refuse "The settings could not be read. Nothing was changed."
    new=$(printf '%s\n' "$old" | with_line "$1" "$v") || new=
    [ "$1" != car ] || new=$(printf '%s\n' "$new" | with_line powertrain $kind | with_line like "") || new=      # they must fit the car
    case $1 in car|carline) new=$(printf '%s\n' "$new" | with_line detect off) || new= ;; esac              # the owner's choice stays over what the car says
    [ "$1" != massage_seats ] || new=$(printf '%s\n' "$new" | with_line seats_by owner) || new=             # the seats only: the rest is still detected
    [ "$1=$v" != detect=on ] || new=$(printf '%s\n' "$new" | with_line seats_by "") || new=                  # asked to follow the car again
    [ -n "$new" ] && put "$G/garage.conf" "$new" || refuse "It could not be saved (no room?)."
    say "garage.conf: $1=$v"
    [ "$1=$v" != detect=on ] || rm -f "$T/detected"        # read the car again now
    case $1 in
        adjust) show ;;                          # the page Mods reads what can be adjusted out of this list
        car|designs) echo "$1" >"$T/restart"     # the recorder and its helpers read these when they start; /tmp is empty after a restart
            answer 1 "Saved. Restart the NAC to show all of it." ;;
    esac
    answer 1 "Saved."
}

read_car() {                                    # how the car itself is coded, out of the NAC's store, into T/coding. It only reads; why: what went wrong
    # the numbers both firmwares keep them under (the same in each one's list of storage numbers): brand, carline, drive, massage, rear motor, which seats
    grep -qE '^BUILD_ID=.*NAC_SOC_SYS_44\.(06\.44\.22|07\.33\.32)_' "$R/etc/os-release" 2>/dev/null || { why="Reading the coding is only made for firmware 44.06.44.22 and 44.07.33.32."; return 1; }
    out=$("$G/bin/garage-coding" 88a0 88b2 889a ca81 e581 d9a0 2>/dev/null) || { why="The car's settings store did not answer."; return 1; }
    new=$(printf '%s\n' "$out" | {
        while read -r id v; do
            case $v in ([0-9a-f][0-9a-f]) ;; (*) continue ;; esac
            case $id in (88a0) k=brand ;; (88b2) k=carline ;; (889a) k=energy ;; (ca81) k=massage ;; (e581) k=rear ;; (d9a0) k=seats ;; (*) continue ;; esac
            echo "$k=$((0x$v))"
        done
    })
    case $new in (*carline=*) ;; (*) why="The car has no coding stored."; return 1 ;; esac
    put "$T/coding" "$new" || { why="It could not be kept."; return 1; }
}
coding() {                                      # for the tab Car Config
    part settings; [ $# = 0 ] || refuse "Not understood."
    read_car || refuse "$why"
    answer 1 "Read from the car."
}
coded() { sed -n "s/^$1=\([0-9]*\)\$/\1/p" "$T/coding" 2>/dev/null; }
detect() {                                      # garage.conf is set from what the car says: once after every start, unless detect=off
    rm -f "$T/manual"                                        # why the owner has to set the car: told when Garage is opened (Home.qml)
    ! tr -d '\r' 2>/dev/null <"$G/garage.conf" | grep -qx 'detect=off' || return 0
    read_car || { say "car not read: $why"; echo "$why" >"$T/manual"; return 0; }
    old=$(tr -d '\r' <"$G/garage.conf") && [ -n "$old" ] || return 0
    brand=$(coded brand) line=$(coded carline)
    case $(coded energy) in (0|1|2|5) drive=petrol ;; (3) drive=diesel ;; (4) drive=hybrid ;; (7) drive=electric ;; (*) drive= ;; esac
    # Peugeot, and a carline that goes with this drive. The same table as NAC Companion and tools/which_car.py
    model=
    if [ "$brand" = 0 ]; then
        case $line:$drive in
            (6:petrol|6:diesel|30:petrol|30:diesel|26:hybrid|32:hybrid) model=3008 ;;
            (7:petrol|7:diesel|31:petrol|31:diesel|27:hybrid|33:hybrid) model=5008 ;;
            (20:petrol|21:petrol) model=508-petrol ;;
            (20:diesel|21:diesel) model=508-diesel ;;
            (28:hybrid|29:hybrid) model=508 ;;
            (34:hybrid|35:hybrid) model=508-pse ;;
            (22:petrol|22:diesel) model=208 ;;
            (23:petrol|23:diesel) model=2008 ;;
            (24:electric) model=e2008 ;;
            (25:electric) model=e-208 ;;
        esac
    fi
    [ -n "$model" ] || { say "car not in the list (brand $brand, carline $line, $drive): garage.conf stays as it is"; echo "This car is not in Garage's list." >"$T/manual"; return 0; }
    folder=$((line+1)); case $line in (1[1-4]) folder=15 ;; esac
    new=$old
    keep_line() { new=$(printf '%s\n' "$new" | with_line "$1" "$2"); }
    keep_line car "$model"; keep_line powertrain "$drive"; keep_line like ""; keep_line carline "$folder"
    case $(coded massage) in (1) keep_line massage_coded on ;; (0) keep_line massage_coded off ;; esac
    case $(coded rear) in (1) keep_line rear_coded on ;; (0) keep_line rear_coded off ;; esac
    if [ "$(coded massage)" = 1 ] && ! printf '%s\n' "$old" | grep -qx 'seats_by=owner'; then       # seats the owner chose stay
        case $(coded seats) in (0) keep_line massage_seats driver ;; (1) keep_line massage_seats passenger ;; (2) keep_line massage_seats both ;; esac
    fi
    [ "$new" != "$old" ] || return 0                       # nothing is written when nothing changed
    put "$G/garage.conf" "$new" || { say "the car was read, but garage.conf could not be saved"; return 0; }
    say "garage.conf set from the car: $model, $drive"
    echo detect >"$T/restart"                              # the recorder reads garage.conf when the NAC starts
}

named() {                                       # NAME: what the NAC's own picture plugin calls the car (Home.qml). Any firmware, without the store
    part settings; [ $# = 1 ] || refuse "Not understood."
    case $1 in
        (R83_PHEV_Perfo) line=34 car=508-pse drive=hybrid ;; (R82_PHEV_Perfo) line=35 car=508-pse drive=hybrid ;;
        (R83_PHEV) line=29 car=508 drive=hybrid ;;           (R82_PHEV) line=28 car=508 drive=hybrid ;;
        (P84_PHEV) line=26 car=3008 drive=hybrid ;;          (P84_PHEV_MV) line=32 car=3008 drive=hybrid ;;
        (P87_PHEV) line=27 car=5008 drive=hybrid ;;          (P87_PHEV_MV) line=33 car=5008 drive=hybrid ;;
        (P24_Elec) line=24 car=e2008 drive=electric ;;       (P21_Elec) line=25 car=e-208 drive=electric ;;
        (P84) line=6 car=3008 drive= ;; (P84_MV) line=30 car=3008 drive= ;; (P87) line=7 car=5008 drive= ;; (P87_MV) line=31 car=5008 drive= ;;
        (P21) line=22 car=208 drive= ;;  (P24) line=23 car=2008 drive= ;;   (R83) line=20 car= drive= ;;    (R82) line=21 car= drive= ;;
        (*) refuse "Garage does not know this name." ;;
    esac                                                       # an engine's name does not say petrol or diesel: that stays as it is
    old=$(tr -d '\r' <"$G/garage.conf") && [ -n "$old" ] || refuse "The settings could not be read."
    case $old in (*detect=off*) answer 1 "Detection is off." ;; esac
    new=$old
    keep_line() { new=$(printf '%s\n' "$new" | with_line "$1" "$2"); }
    keep_line carline $((line+1))
    [ -z "$car" ] || { keep_line car "$car"; keep_line like ""; }
    [ -z "$drive" ] || keep_line powertrain "$drive"
    [ "$new" != "$old" ] || answer 1 "Nothing to change."
    put "$G/garage.conf" "$new" || refuse "It could not be saved."
    say "garage.conf set from the NAC's name for the car: $1"
    answer 1 "Saved."
}

# ---- papers: inspection, insurance, vignettes, own reminders. DATA/papers.txt, one line a paper, twelve at most (car/qml/Dates.js reads it) ----
PAPERS="# id;kind;name;first day;last day;km at the start;km when due;reminded by date;reminded by km"
isdate() {                                      # YYYY-MM-DD of 2020 to 2049, a day there is
    case $1 in 20[2-4][0-9]-[01][0-9]-[0-3][0-9]) ;; *) return 1 ;; esac
    y=${1%%-*}; m=${1#*-}; d=${m#*-}; m=${m%-*}; m=${m#0}; d=${d#0}
    case $m in 1|3|5|7|8|10|12) top=31 ;; 4|6|9|11) top=30 ;; 2) top=28; [ $((y%4)) != 0 ] || top=29 ;; *) return 1 ;; esac
    [ "${d:-0}" -ge 1 ] && [ "$d" -le "$top" ]
}
within() {                                      # FIRST LAST, both dates: not before it, and at most 40 months after it
    a=${1#*-}; b=${2#*-}
    am=${a%-*}; ad=${a#*-}; bm=${b%-*}; bd=${b#*-}
    gap=$(( (${2%%-*} - ${1%%-*}) * 12 + ${bm#0} - ${am#0} ))                    # in months
    [ $gap -ge 0 ] && [ $gap -le 40 ] || return 1
    [ $gap != 0 ] || [ "${bd#0}" -ge "${ad#0}" ] || return 1
    [ $gap != 40 ] || [ "${bd#0}" -le "${ad#0}" ]
}
distance() { case $1 in ''|*[!0-9]*|0?*|???????*) return 1 ;; esac; }          # km: at most six digits
paper_of() {                                    # KIND FIRST LAST KM0 KM1 NAME ("-" for nothing) -> fields: name;first;last;km0;km1. Refuses what does not fit
    [ $# = 6 ] || refuse "Not a paper."
    kind=$1 first=$2 last=$3 km0=$4 km1=$5 name=$6
    [ "$first" != - ] || first=; [ "$last" != - ] || last=; [ "$km0" != - ] || km0=; [ "$km1" != - ] || km1=; [ "$name" != - ] || name=
    case $kind in itp|rca) [ -z "$name" ] || refuse "Not a paper." ;; vignette|other) case $name in ''|*[!A-Za-z0-9_-]*|???????????????????*) refuse "Not a name." ;; esac ;; *) refuse "Not a paper." ;; esac
    [ -z "$first" ] || isdate "$first" || refuse "Not a date."
    if [ -n "$last" ]; then isdate "$last" && [ -n "$first" ] && within "$first" "$last" || refuse "Not a date."; fi
    if [ -n "$km0$km1" ]; then [ "$kind" = other ] && distance "$km0" && distance "$km1" && [ "$km1" -gt "$km0" ] || refuse "Not a distance."; fi
    case $kind in other) [ -n "$last$km1" ] || refuse "When is it due?" ;; *) [ -n "$last" ] || refuse "Until when?" ;; esac
    fields="$name;$first;$last;$km0;$km1"
}
paper_line() {                                  # ID -> line, kind: the paper of this number
    number "$1" 1 12 || refuse "Not a paper."
    line=$(printf '%s\n' "$lines" | grep "^$1;")
    [ -n "$line" ] || refuse "This paper is not there any more."
    kind=${line#*;}; kind=${kind%%;*}
}
paper() {                                       # add | set | del: not while the car moves. seen: the reminder was said
    part papers
    [ $# -ge 2 ] || refuse "Not a paper."
    act=$1; shift
    [ "$act" = seen ] || { stands; [ $? != 1 ] || refuse "Only while the car stands."; }
    old=; [ ! -s "$D/papers.txt" ] || old=$(tr -d '\r' <"$D/papers.txt") || refuse "The papers could not be read. Nothing was changed."
    lines=$(printf '%s\n' "$old" | awk -F';' '!/^#/ && NF == 9 && $1 ~ /^([1-9]|1[0-2])$/ && $2 ~ /^(itp|rca|vignette|other)$/ && !got[$1]++')
    case $act in
        add)
            paper_of "$@"
            [ "$(printf '%s\n' "$lines" | grep -c .)" -lt 12 ] || refuse "There are twelve papers already."
            case $kind in itp|rca) ! printf '%s\n' "$lines" | grep -q "^[0-9]*;$kind;" || refuse "There is one already: change that one." ;; esac
            n=1; while printf '%s\n' "$lines" | grep -q "^$n;"; do n=$((n+1)); done
            lines="$lines
$n;$kind;$fields;;" ;;
        set)
            num=$1; shift; paper_line "$num"; paper_of "$kind" "$@"
            lines="$(printf '%s\n' "$lines" | grep -v "^$num;")
$num;$kind;$fields;;" ;;
        del)
            [ $# = 1 ] || refuse "Not a paper."
            paper_line "$1"; lines=$(printf '%s\n' "$lines" | grep -v "^$1;") ;;
        seen)
            [ $# = 3 ] || refuse "Not a step."
            paper_line "$1"
            case $2 in -|w30|w23|w16|w9|d[0-7]|x[1-7]|xw[2-9]|xw[1-9][0-9]|xw[1-9][0-9][0-9]) ;; *) refuse "Not a step." ;; esac
            case $3 in -|k1000|k500|k100) ;; kx*) distance "${3#kx}" || refuse "Not a step." ;; *) refuse "Not a step." ;; esac
            lines=$(printf '%s\n' "$lines" | awk -F';' -v OFS=';' -v which="$1" -v day="$2" -v way="$3" '$1 == which { if (day != "-") $8 = day; if (way != "-") $9 = way } { print }') ;;
        *) refuse "Not a paper." ;;
    esac
    new=$(printf '%s\n' "$PAPERS"; printf '%s\n' "$lines" | awk -F';' 'NF == 9 { l[$1] = $0 } END { for (i = 1; i <= 12; i++) if (i in l) print l[i] }')
    put "$D/papers.txt" "$new" || refuse "It could not be saved (no room?)."
    case $act in add) say "paper added: $kind" ;; set) say "paper changed: $kind" ;; del) say "paper deleted: $kind" ;; seen) answer 1 "Noted." ;; esac
    answer 1 "$([ "$act" = del ] && echo 'Deleted.' || echo 'Saved.')"
}

# ---- the mods ----
folder() {                                      # NN -> d, id of the mod's folder; fails for a mod that cannot be changed from the screen
    case $1 in 01) d=01-aa-autostart ;; 03) d=03-fullscreen ;; 05) d=05-speed-touch ;; 06) d=06-aa-cluster-map ;; 08) d=08-rear-camera ;; 09) d=09-themes-menus ;; 10) d=10-misc-stuff ;; 28) d=28-vp2-camera ;; 29) d=29-aa-corner ;; *) return 1 ;; esac
    d=$F/$d
}
installed() { folder "$1" || refuse "This mod is not changed from the screen."; [ -f "$d/feature-apply.sh" ] || refuse "This mod is not installed."; }
lim() { t=$1; shift; if timeout -t 1 true 2>/dev/null; then timeout -t "$t" "$@"; else timeout "$t" "$@"; fi; }      # the NAC's timeout wants -t
apply() {                                       # NN: the mod's own script, then the list of libraries of all mods, as at every start of the NAC
    folder "$1" || return 1
    ro=; awk '$2=="/" {o=$4} END {exit o !~ /(^|,)ro(,|$)/}' "$PROC/mounts" 2>/dev/null && ro=1
    out=$(lim 120 sh "$d/feature-apply.sh" 2>&1); code=$?
    if [ -f "$N/preload-sync.sh" ]; then more=$(lim 60 sh "$N/preload-sync.sh" 2>&1) || code=1; out="$out
$more"; fi
    sync; [ -z "$ro" ] || mount -o remount,ro "$R/" 2>/dev/null
    { tail -n 160 "$S/helper.log" 2>/dev/null; echo "== $(date '+%Y-%m-%d %H:%M:%S') mod $1, result $code"; printf '%s\n' "$out"; } >"$S/helper.log.new" && mv "$S/helper.log.new" "$S/helper.log"
    why=$(printf '%s\n' "$out" | grep '!!' | head -n 1 | sed 's/^[^!]*!! *//')
    return $code
}
state() { if [ -e "$d/DISABLED" ]; then echo off; else echo on; fi; }
mark() {                                        # on|off; fails if it could not be written
    if [ "$1" = off ]; then true >"$d/DISABLED"; else rm -f "$d/DISABLED"; fi 2>/dev/null
    flush "$d"; [ "$(state)" = "$1" ]
}
for_good() { [ ! -e "$S/off" ] || refuse "Mods can be changed once Garage is switched on for good."; }        # after a trial start nobody could ask "keep it?"
seen() {                                        # NN: the next change comes, and nobody has said "keep it" to the last one ("Later"). Then the next start asks about both
    [ "$1" != 01 ] && [ -s "$S/asking" ] || return 0
    open=; while read -r a b c; do [ -z "$a" ] || open="$open$NL$a $b${c:+ $c}"; done <"$S/asking"
    [ ! -s "$S/pending" ] || while read -r a b c; do    # of the same thing only the older state
        case "$open$NL" in *"$NL$a $b "*|*"$NL$a $b$NL"*) ;; *) [ -z "$a" ] || open="$open$NL$a $b${c:+ $c}" ;; esac
    done <"$S/pending"
    [ -n "$open" ] && put "$S/pending" "${open#$NL}" || refuse "The last change could not be noted (no room?). Nothing was changed."
    rm -f "$S/asking" "$T/ask"; flush "$S"
}
NL='
'
lines_of() {                                    # FILE [LINE] -> lines: all its lines but this one. The shell itself reads: a program that fails would look like "nothing there"
    lines=; [ ! -s "$1" ] || while read -r line; do [ -z "$line" ] || [ "$line" = "$2" ] || lines=$lines${lines:+$NL}$line; done <"$1"
}
save_lines() { if [ -n "$lines" ]; then put "$1" "$lines"; else rm -f "$1"; flush "$S"; [ ! -e "$1" ]; fi; }      # FILE
noted() {                                       # START -> line: the first line of "pending" that begins like this
    [ ! -s "$S/pending" ] || while read -r line; do case $line in "$1"*) return 0 ;; esac; done <"$S/pending"
    line=; return 1
}
begin() {                                       # NN "LINE that brings the old state back": noted before anything is changed. The next start that finds it takes the change back
    [ ! -s "$S/changing" ] || refuse "The last change was not finished. The next restart of the NAC takes it back."
    case $2 in mod*) kind="mod $1 " ;; *) kind="config $1" ;; esac
    noted "$kind" || line=$2                    # changed twice since the start of the NAC: back to the state before both
    put "$S/changing" "$line" || refuse "The change could not be noted (no room?). Nothing was changed."
}
finished() { rm -f "$S/changing"; flush "$S"; }
unfinished() {                                  # NN: the note stays
    show; say "mod $1: a change could not be finished, the next start takes it back"
    answer 0 "It could not be finished (no room?). The next restart of the NAC takes it back."
}
remember() {                                    # NN "LINE that brings the old state back" "LINE that means: as before again"
    [ "$1" != 01 ] || return 0                  # counts at once and has nothing to do with the screen
    lines_of "$S/pending"
    case $NL$lines$NL in
        *"$NL${3:-nothing}$NL"*) lines_of "$S/pending" "$3" ;;                          # as before again: nothing left to ask
        *"$NL${2%% *} $1 "*|*"$NL${2%% *} $1$NL"*) return 0 ;;                          # the older state is noted already
        *) lines=$lines${lines:+$NL}$2 ;;
    esac
    save_lines "$S/pending"
}
version() { sh "$G/run/garage.sh" versions 2>/dev/null | sed -n "s/^$1 //p"; }      # NN -> "3.2, 22.12"
HEAD="# kept by Garage:"
keep() {                                        # NN FILE TEXT: settings of a mod, with their checksum and the version of the mod they belong to; looks whether they can be used
    put "$2" "$HEAD $(printf '%s\n' "$3" | md5sum | cut -c1-32) $(version "$1")
$3" && [ "$(kept "$1" "$2")" = "$3" ]
}
kept() {                                        # NN FILE -> these settings; fails if the file is damaged or the mod has another version by now
    [ -s "$2" ] && text=$(cat "$2") && [ -n "$text" ] || return 1
    first=${text%%$NL*}
    case $first in "$HEAD "*) text=${text#*$NL} ;; *) first= ;; esac                    # Garage 1.2 kept them without that line
    [ -z "$first" ] || [ "$first" = "$HEAD $(printf '%s\n' "$text" | md5sum | cut -c1-32) $(version "$1")" ] || return 1
    printf '%s\n' "$text"
}
UNUSABLE="The older settings can't be used any more. Standard brings the mod's own values."
show() { sh "$G/run/garage.sh" mods >"$T/mods.new" 2>/dev/null && mv "$T/mods.new" "$T/mods.json"; }
at_once() { [ "$1" = 01 ] && { grep -v "^01 " "$T/mods.start"; echo "01 $2"; } >"$T/mods.start.new" 2>/dev/null && mv "$T/mods.start.new" "$T/mods.start"; }
one_camera() {                                  # NN: only one mod may draw the camera. The page does not decide this: the car's own folders do
    case $1 in 08|28) ;; *) return 0 ;; esac
    for other in 08 28; do
        [ "$other" != "$1" ] || continue
        folder "$other"
        [ ! -f "$d/feature-apply.sh" ] || [ -e "$d/DISABLED" ] || { case $other in 08) name="Rear camera" ;; *) name="Front and rear camera" ;; esac
            folder "$1"; refuse "First switch off “${name}”: only one mod can draw the camera. Nothing was changed."; }
    done
    folder "$1"
}
mod() {                                         # NN on|off
    part switches; case $2 in on|off) ;; *) refuse "On or off?" ;; esac
    installed "$1"; for_good; parked
    was=$(state)
    [ "$was" != "$2" ] || { show; answer 1 "It is $2 already."; }
    [ "$2" != on ] || { one_camera "$1"; key_clash "$1" "$(tr -d '\r' 2>/dev/null <"$d/config")"; }
    seen "$1"; begin "$1" "mod $1 $was"
    mark "$2" || { finished; refuse "The mark could not be written. Nothing was changed."; }
    apply "$1"; code=$?
    remember "$1" "mod $1 $was" "mod $1 $2" || unfinished "$1"
    finished; at_once "$1" "$2"; show
    say "mod $1 switched $2$([ $code = 0 ] || echo ", its script reports: $why")"
    [ $code = 0 ] || answer 1 "Switched $2, but the mod reports: $why"
    [ "$1" = 01 ] && answer 1 "Counts from the next time the phone is plugged in."
    answer 1 "Counts after the next restart of the NAC."
}

src_full() {                                    # X,Y,WIDTH,HEIGHT: the part of the phone's 800 x 480 picture that the cluster shows
    case $1 in *[!0-9,]*|*,*,*,*,*) return 1 ;; *,*,*,*) ;; *) return 1 ;; esac
    ifs=$IFS; IFS=,; set -- $1; IFS=$ifs
    number "$1" 0 400 && number "$2" 0 280 && number "$3" 400 800 && number "$4" 200 480 || return 1
    [ $(($1%8)) = 0 ] && [ $(($3%8)) = 0 ] && even "$2" && even "$4" && [ $(($1+$3)) -le 800 ] && [ $(($2+$4)) -le 480 ]
}
crop() {                                        # X,Y,WIDTH,HEIGHT,Y2: since mod 06 v18 (release 2.0) the part for the time without a route, and the height of the one with a route
    case $1 in *[!0-9,]*|*,*,*,*,*,*) return 1 ;; *,*,*,*,*) ;; *) return 1 ;; esac
    ifs=$IFS; IFS=,; set -- $1; IFS=$ifs
    number "$1" 0 400 && number "$2" 0 280 && number "$3" 400 800 && number "$4" 150 480 && number "$5" 0 280 || return 1
    [ $(($1%8)) = 0 ] && [ $(($3%8)) = 0 ] && even "$2" && even "$4" && even "$5" && [ $(($1+$3)) -le 800 ] && [ $(($2+$4)) -le 480 ] && [ $(($5+$4)) -le 480 ]
}
valid() {                                       # NN KEY VALUE -> how: cut: the lines CROP_...; line; new: a line that only newer versions of the mod have; or the line whose words hold it
    how=line
    case "$1 $2" in
        "03 SIDEBARS"|"03 CARPLAY_FULLSCREEN"|"05 FULL_FRAME_RATE"|"05 FAST_TOUCH"|"05 AA_60FPS"|"29 SWIPE") number "$3" 0 1 ;;
        "29 STYLE") number "$3" 0 2 ;;
        "05 CARPLAY_MAP_DRAG"|"06 CARPLAY_TURNS"|"10 CARPLAY_TEXT"|"10 CARPLAY_COVER"|"10 COVER_FRESH"|"10 AA_TRACK_TEXT") how=new; number "$3" 0 1 ;;
        "10 NAVI_KEY") how=new; number "$3" 0 2 ;;
        "06 SRC_FULL") src_full "$3" ;;
        "06 CUT") how=cut; crop "$3" ;;
        "06 FULL_HEIGHT") number "$3" 300 480 && even "$3" ;;
        "06 CARPLAY_CLUSTER_FPS") number "$3" 5 30 ;;
        "06 CARPLAY_MAIN_FPS") [ "$3" = 0 ] || number "$3" 5 30 ;;
        "06 TURNS") case $3 in 0|15|17) ;; *) false ;; esac ;;
        "06 CLUSTER_PICTURE") number "$3" 0 2 ;;
        "06 theme") how=PICTURE; number "$3" 0 2 ;;
        "06 density") how=PICTURE; number "$3" 100 200 ;;
        "06 inset_bottom") how=PICTURE; number "$3" 0 100 ;;
        "08 MENU") how=new; case $3 in left|bottom) ;; *) false ;; esac ;;
        "08 VIEW") how=new; case $3 in wide|stretched) ;; *) false ;; esac ;;
        "08 CONTRAST") how=new; number "$3" 0 100 ;;
        "10 CAR_KEY") how=new; number "$3" 0 1 ;;
        "08 zoom") how=WORDS; number "$3" 100 150 ;;
        "08 zoomy"|"08 rcas") how=WORDS; number "$3" 0 100 ;;
        "28 fullscreen") how=WORDS; case $3 in 0|2) ;; *) false ;; esac ;;
        "28 rcas"|"28 contrast"|"28 vibrance"|"28 denoise") how=WORDS; number "$3" 0 100 ;;
        "28 black") how=WORDS; number "$3" 0 30 ;;
        "28 double_click_camera") how=WORDS; number "$3" 0 1 ;;
        *) false ;;
    esac
}
with_line() { awk -v k="$1" -v v="$2" 'index($0, k "=") == 1 { if (!n++) print k "=" v; next } { print } END { if (!n) print k "=" v }'; }      # KEY VALUE
with_cut() {                                    # X,Y,WIDTH,HEIGHT,Y2: into CROP_FULL and CROP_FULL_ROUTE, and into the lines of the other maps of Android Auto that had the same part (the e-2008's cluster)
    awk -v to="$1" '
        function part(s) { sub(/^[^=]*=/, "", s); sub(/[ \t].*$/, "", s); return s }
        { line[NR] = $0 }
        /^CROP_FULL=[0-9]/ { full = part($0) }
        /^CROP_FULL_ROUTE=[0-9]/ { route = part($0) }
        END {
            if (full == "") exit 1
            split(to, t, ","); a = t[1] "," t[2] "," t[3] "," t[4]; b = t[1] "," t[5] "," t[3] "," t[4]
            for (i = 1; i <= NR; i++) {
                s = line[i]; k = s; sub(/=.*$/, "", k)
                if ((k == "CROP_FULL" || k == "CROP_WINDOW") && part(s) == full) s = k "=" a
                else if (route != "" && (k == "CROP_FULL_ROUTE" || k == "CROP_WINDOW_ROUTE" || k == "CROP_POPUP") && part(s) == route) s = k "=" b
                print s
            }
        }'
}
with_word() {                                   # LINE WORD VALUE: LINE="a=1 b=2" gets this word, or this word anew
    awk -v line="$1" -v w="$2" -v v="$3" '
        index($0, line "=\"") == 1 {
            s = substr($0, length(line) + 3); sub(/".*$/, "", s); c = split(s, a, " "); o = ""; n = 0
            for (i = 1; i <= c; i++) { if (index(a[i], w "=") == 1) { if (n++) continue; a[i] = w "=" v }; if (o != "") o = o " "; o = o a[i] }
            if (!n) { if (o != "") o = o " "; o = o w "=" v }
            print line "=\"" o "\""; found = 1; next
        }
        { print }
        END { exit !found }'
}
UNREADABLE="The settings file of this mod could not be read. Nothing was changed."
new_config() {                                  # NN TEXT: written and applied; if the mod does not take it, the old one comes back
    old=$(cat "$d/config") && [ -n "$old" ] || refuse "$UNREADABLE"
    file=$S/before/$1                           # NN.config: the settings from before the last change. Until the mod has taken the new ones, the present ones are NN.next
    [ "$(printf '%s' "$old" | tr -d '\r')" != "$2" ] || { show; answer 1 "Nothing to change."; }
    seen "$1"; mkdir -p "$S/before"
    twice=; ! noted "config $1" || twice=1      # changed twice since the start of the NAC: NN.config stays
    [ -n "$twice" ] || keep "$1" "$file.next" "$old" || refuse "The old settings could not be kept (no room?). Nothing was changed."
    begin "$1" "next $1"
    put "$d/config" "$2" || { finished; refuse "The settings could not be written (no room?). Nothing was changed."; }
    if ! apply "$1"; then
        first=$why; put "$d/config" "$old" || unfinished "$1"
        if apply "$1"; then finished; show; say "mod $1: new settings refused: $first"; answer 0 "The mod does not take this: $first. The old settings are back."; fi
        put "$d/config" "$2" || unfinished "$1"
        apply "$1"                              # it complains with the old ones too: these are not the reason
    fi
    [ -n "$twice" ] || mv -f "$file.next" "$file.config" || unfinished "$1"
    flush "$S/before"
    again=; [ "$2" != "$(kept "$1" "$file.config" | tr -d '\r')" ] || again="config $1"
    remember "$1" "config $1" "$again" || unfinished "$1"
    finished; show; say "mod $1: settings changed"
}
key_clash() {                                   # NN TEXT: the "Car" key held (mod 10) and pressed twice (mod 28) are never both on
    case $1 in 10) other=28 want='^CAR_KEY=1$' theirs='double_click_camera=1' ;; 28) other=10 want='double_click_camera=1' theirs='^CAR_KEY=1$' ;; *) return 0 ;; esac
    printf '%s\n' "$2" | grep -q "$want" || return 0
    folder "$other"; if [ -f "$d/feature-apply.sh" ] && [ ! -e "$d/DISABLED" ] && tr -d '\r' <"$d/config" 2>/dev/null | grep -q "$theirs"; then
        folder "$1"; [ "$1" = 10 ] && refuse "Mod 28 has the Car key (pressed twice). Leave this Off, or switch 28 off first. Nothing was changed."
        refuse "The Car key held is taken by “Navi key and music”. Switch off “Car key held: camera” first. Nothing was changed."
    fi
    folder "$1"
}
when() { case $1 in 05) echo "The pictures a second count at once, the rest after the next restart of the NAC." ;; 06) echo "Counts after the next restart of the NAC, with the phone unplugged." ;; *) echo "Counts after the next restart of the NAC." ;; esac; }
adjust() {                                      # NN KEY=VALUE ...: all of them or none
    part adjust; installed "$1"; for_good; parked
    n=$1; shift; [ $# -ge 1 ] && [ $# -le 7 ] && [ -f "$d/config" ] || refuse "Nothing to change."
    restart=
    text=$(tr -d '\r' <"$d/config") && [ -n "$text" ] || refuse "$UNREADABLE"
    for x in "$@"; do
        valid "$n" "${x%%=*}" "${x#*=}" || refuse "Not allowed: $x"
        if [ $how = new ]; then
            printf '%s\n' "$text" | grep -q "^${x%%=*}=" || refuse "The version of this mod on the NAC does not have ${x%%=*}. Nothing was changed."
            how=line
        fi
        if [ $how = cut ]; then text=$(printf '%s\n' "$text" | with_cut "${x#*=}") || refuse "The version of this mod on the NAC has no such settings. Nothing was changed."
        elif [ $how = line ]; then text=$(printf '%s\n' "$text" | with_line "${x%%=*}" "${x#*=}") || text=
        else text=$(printf '%s\n' "$text" | with_word $how "${x%%=*}" "${x#*=}") || refuse "The settings file of this mod is not as expected. Nothing was changed."
        fi
        [ -n "$text" ] || refuse "$UNREADABLE"
        [ $how = PICTURE ] || restart=1         # that line is read by the phone when it is plugged in
    done
    key_clash "$n" "$text"
    new_config "$n" "$text"; [ -n "$restart" ] || answer 1 "Counts when the phone is plugged in the next time."
    [ "$n $*" != "10 CAR_KEY=0" ] || answer 1 "Counts at once."
    answer 1 "$(when "$n")"
}
before() {                                      # NN: the settings from before the last change
    part adjust; installed "$1"; for_good; parked
    [ -s "$S/before/$1.config" ] || refuse "There are no older settings."
    text=$(kept "$1" "$S/before/$1.config") || refuse "$UNUSABLE"
    text=$(printf '%s' "$text" | tr -d '\r'); key_clash "$1" "$text"
    new_config "$1" "$text"; answer 1 "The settings from before are back. $(when "$1")"
}

# ---- after the restart: keep it? ----
back() {                                        # LIST: the old state, only marks and settings -> ids; lost: no older settings that can be used. Fails if something could not be written
    ids= lost= code=0
    while read -r what n is; do                 # "mod NN on|off", "config NN" (before/NN.config), "next NN" (before/NN.next, as long as it is there)
        folder "$n" && [ -d "$d" ] || continue
        case "$what $is" in
            "mod on"|"mod off") mark "$is" || { code=1; continue; } ;;
            "config "|"next ")
                older=$S/before/$n.$what; [ -s "$older" ] || older=$S/before/$n.config
                text=$(kept "$n" "$older") || text=$(kept "$n" "$older") || { lost="$lost $n"; continue; }      # looked twice: a program may have failed
                put "$d/config" "$text" || { code=1; continue; } ;;
            *) continue ;;
        esac
        case " $ids " in *" $n "*) ;; *) ids="$ids $n" ;; esac
    done <"$S/$1"
    return $code
}
undo() {
    [ -s "$S/asking" ] || refuse "There is nothing to take back."
    parked; back asking || refuse "It could not be taken back (no room?). The next restart of the NAC tries it again."
    rm -f "$S/asking" "$T/ask"; flush "$S"; bad=
    for n in $ids; do apply "$n" || bad=$why; done
    show; say "taken back:$ids${lost:+; no older settings for:$lost}"
    [ -z "$lost" ] || answer 0 "$UNUSABLE"
    answer 1 "As before after the next restart of the NAC.${bad:+ The mod reports: $bad}"
}
marks() {                                       # LIST ...: the newest first, so that the oldest state is the one that stays
    all=
    for list in "$@"; do
        [ -s "$S/$list" ] || continue
        back "$list"; code=$?
        for n in $ids; do case " $all " in *" $n "*) ;; *) all="$all $n" ;; esac; done
        [ -z "$all" ] || echo "$all" >"$T/undo"                 # the marks are right again; now it is the turn of the mods' own scripts
        case $list in changing) first="cut off in the middle" word=interrupted ;; *) first='nobody said "keep it"' word=unconfirmed ;; esac
        [ -z "$ids" ] || { say "$first: back to the old state:$ids"; sh "$G/run/garage.sh" news "$word$ids"; }
        [ -z "$lost" ] || { say "$first, but there are no older settings that can be used for:$lost"; sh "$G/run/garage.sh" news "lost$lost"; }
        [ $code = 0 ] || { say "not everything could be taken back, the next start tries it again"; continue; }
        if [ "$list" = changing ] && [ -s "$S/pending" ]; then  # this one does not wait for a restart any more
            read -r line <"$S/changing"; case $line in next*) line="config ${line#next }" ;; esac
            lines_of "$S/pending" "$line"; save_lines "$S/pending"
        fi
        if [ "$list" = asking ] && [ -s "$S/pending" ]; then    # noted twice, when seen() was cut off in the middle: already as before, nothing left to ask
            while read -r line; do lines_of "$S/pending" "$line"; save_lines "$S/pending"; done <"$S/asking"
        fi
        rm -f "${S:?}/${list:?}"; flush "$S"
    done
}

massage() {                                     # driver|passenger: the car's own massage screen, which looks itself whether this seat has it. It starts no massage
    case $# in 1) ;; *) refuse "Which seat?" ;; esac
    case $1 in driver|passenger) ;; *) refuse "Which seat?" ;; esac
    [ -x "$G/bin/garage-seat" ] || refuse "A part of Garage is missing. Installing Garage again brings it back."
    lim 12 "$G/bin/garage-seat" "$1" >/dev/null 2>&1
    case $? in
        0) answer 1 "Passed on." ;;
        1) refuse "The massage program did not take it. Just after the NAC starts it is not ready yet: try again in a minute." ;;
        3) refuse "The NAC's screen manager was not there. Try again in a minute." ;;
        *) refuse "The connection to the NAC's screen manager broke off. Try again." ;;
    esac
}

case $1 in
    request)
        line=$2
        case $line in *[!A-Za-z0-9\ .,=_-]*) refuse "Not understood." ;; esac
        [ ${#line} -le 200 ] || refuse "Not understood."
        set -- $line
        case $1 in ''|*[!0-9]*|????????????????????*) refuse "Not understood." ;; esac
        id=$1 what=$2
        trap 'rm -f "$T/helping"' EXIT
        [ $# -ge 3 ] || refuse "Not understood."
        shift 2; n=$#; words=                   # without the last word, "end"
        for x in "$@"; do n=$((n-1)); [ $n = 0 ] || words="$words $x"; done
        [ "$x" = end ] || refuse "Not understood."
        set -- $words
        case $what in
            price|record|plug|units|best|score|design|mod|adjust|before|undo|paper|massage|config|coding|named) $what "$@" ;;
            show) visible "$@" ;;
            keep) rm -f "$S/asking" "$T/ask"; flush "$S"; say "change kept"; answer 1 "Kept." ;;
            told) rm -f "$S/news"; flush "$S"; answer 1 "Told." ;;          # the start page has shown what is in it
            *) refuse "Not understood." ;;
        esac ;;
    marks) shift; marks "$@" ;;
    measure) measure ;;
    detect) trap 'rm -f "$T/helping"' EXIT; detect ;;
    apply)
        trap 'rm -f "$T/helping"' EXIT
        [ -s "$T/undo" ] || exit 0
        read -r ids <"$T/undo"; rm -f "$T/undo"
        for n in $ids; do apply "$n" || say "mod $n reports: $why"; at_once "$n" "$(state)"; done
        show ;;
    *) sed -n '2,18p' "$0"; exit 2 ;;
esac

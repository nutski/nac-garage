#!/bin/bash
# config_test.sh - "config" of car/run/helper.sh: the lines of garage.conf the tab Config may write. Against a folder that stands for the NAC.
cd "$(dirname "$0")/.." || exit 2
top=$(mktemp -d); trap 'rm -rf "$top"' EXIT
export GARAGE_ROOT=$top GARAGE_PROC=$top/proc
G=$top/opt/garage T=$top/tmp/garage; mkdir -p "$G/run" "$G/data" "$G/state" "$T" "$top/proc"
cp car/run/helper.sh "$G/run/"; echo 'exit 0' >"$G/run/garage.sh"; echo "100.0 1.0" >"$top/proc/uptime"
sed 's/$/\r/' car/garage.conf >"$G/garage.conf"                     # as a Windows laptop may have sent it
n=0 bad=0
ask() { bash "$G/run/helper.sh" request "7 config $1 end" >/dev/null 2>&1; code=$?; echo "$code"; }
line() { grep "^$1=" "$G/garage.conf"; }
ok() { n=$((n+1)); [ "$2" = "$3" ] || { bad=1; echo "FAILED: $1: '$2' instead of '$3'"; }; }
for x in "massage on" "massage_seats driver" "rear off" "cold_oil 0" "sport on" "switches on"; do
    ok "$x" "$(ask "$x") $(line "${x% *}")" "0 ${x% *}=${x#* }"
done
ok "a number" "$(ask "carline 35") $(line carline)" "0 carline=35"
ok "auto empties it" "$(ask "carline auto") $(line carline)" "0 carline="
ok "the PSE with its kind" "$(ask "car 508-pse") $(line car) $(line powertrain) $(line like)" "0 car=508-pse powertrain=hybrid like="
ok "the diesel" "$(ask "car 508-diesel") $(line powertrain)" "0 powertrain=diesel"
ok "one line each" "$(grep -c '^car=' "$G/garage.conf") $(grep -c '^massage=' "$G/garage.conf")" "1 1"
ok "the comments stay" "$(grep -c '^#' "$G/garage.conf")" "$(grep -c '^#' car/garage.conf)"
ok "a restart is noted" "$(cat "$T/restart")" "car"
rm "$T/restart"; ask "massage auto" >/dev/null; ok "not for massage" "$([ -e "$T/restart" ] && echo yes)" ""
ok "for designs" "$(ask "designs on") $(cat "$T/restart")" "0 designs"
before=$(cat "$G/garage.conf")
for x in "car 208" "massage yes" "carline 37" "carline 035" "cold_oil 100" "settings off" "screen 7" "money GBP" "car" "massage on off"; do
    ok "refused: $x" "$(ask "$x")" 1
done
ok "nothing changed by those" "$(cat "$G/garage.conf")" "$before"
echo "100 moves" >"$T/motion"; ok "not while driving" "$(ask "massage off")" 1
rm "$T/motion"; sed -i.old 's/^settings=on/settings=off/' "$G/garage.conf"; ok "only with the part Settings" "$(ask "massage off")" 1
[ $bad = 0 ] && echo "$n checks, ALL PASSED" || { echo "$n checks, some FAILED"; exit 1; }

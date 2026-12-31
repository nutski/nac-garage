#!/bin/bash
# units_test.sh - "units" of car/run/helper.sh: metric or uk, chosen on the page Settings. Against a folder that stands for the NAC. No car, no root rights.
cd "$(dirname "$0")/.." || exit 2
top=$(mktemp -d) || exit 2; trap 'rm -rf "${top:?}"' EXIT
export GARAGE_ROOT=$top/nac GARAGE_PROC=$top/proc
G=$GARAGE_ROOT/opt/garage; T=$GARAGE_ROOT/tmp/garage; n=0 bad=0
mkdir -p "$G/data" "$G/run" "$G/state" "$T" "$GARAGE_PROC"; echo 'echo "$*" >>"$GARAGE_ROOT/log"' >"$G/run/garage.sh"
printf 'settings=on\nunits=metric\n' >"$G/garage.conf"; echo "100.00 90.00" >"$GARAGE_PROC/uptime"; echo "100 stands" >"$T/motion"
ok() { n=$((n+1)); [ "$2" = "$3" ] || { bad=$((bad+1)); printf 'FAILED %s\n  is   %s\n  want %s\n' "$1" "$2" "$3"; }; }
ask() { bash car/run/helper.sh request "7 $1 end" >/dev/null 2>&1; echo "$? $(sed 's/.*"text":"\(.*\)"}/\1/' "$T/answer.json")"; }
kept() { tr '\n' ' ' <"$G/data/settings.txt" 2>/dev/null; }
ok "uk" "$(ask 'units uk')$(echo; kept)" "0 Shown in miles from now on.
units=uk unitsfrom=metric "
ok "as the car" "$(ask 'units car') $(kept)" "0 Shown as in the car's own menu from now on. units=car unitsfrom=metric "
printf 'record=off\nplug=20\nunits=uk\nunitsfrom=metric\n' >"$G/data/settings.txt"
ok "metric, and the other settings stay" "$(ask 'units metric') $(kept)" "0 Shown in kilometres from now on. record=off plug=20 units=metric unitsfrom=metric "
printf 'settings=on\r\nunits=uk\r\n' >"$G/garage.conf"
ok "what the installer said then" "$(ask 'units metric') $(kept)" "0 Shown in kilometres from now on. record=off plug=20 units=metric unitsfrom=uk "
ok "no other word" "$(ask 'units miles') $(kept)" "1 Car, metric or UK? record=off plug=20 units=metric unitsfrom=uk "
ok "none at all" "$(ask 'units')" "1 Car, metric or UK?"
echo "100 moves" >"$T/motion"
ok "not while the car moves" "$(ask 'units uk') $(kept)" "1 Only while the car stands. record=off plug=20 units=metric unitsfrom=uk "
echo "100 stands" >"$T/motion"; echo 'units=uk' >"$G/garage.conf"
ok "not without the page Settings" "$(ask 'units metric')" "1 This part of Garage is not switched on (garage.conf)."
sed -i '/^units=/d' "$G/garage.conf"; echo settings=on >>"$G/garage.conf"; rm "$G/data/settings.txt"; ask 'units uk' >/dev/null
ok "the installer says nothing" "$(kept)" "units=uk unitsfrom=car "

# ---- km or miles in the car's own menu: a stand-in for garage-ask that answers what is in the file "says"
mkdir -p "$G/bin"; printf '#!/bin/bash\necho "$*" >>"%s/asked"\n[ ! -e "%s/says" ] || cp "%s/says" "$4"\n' "$top" "$top" "$top" >"$G/bin/garage-ask"; chmod +x "$G/bin/garage-ask"
firmware() { mkdir -p "$GARAGE_ROOT/etc"; printf 'NAME="NAC\nWAVE_W4_NAC Linux"\nVERSION_ID="NAC_SOC_SYS_%s_NAC"\nBUILD_ID="NAC_SOC_SYS_%s_NAC#1-230821"\n' "$1" "$1" >"$GARAGE_ROOT/etc/os-release"; }
firmware 44.06.44.22
says() { rm -f "$T/measured" "$top/says"; [ -z "$1" ] || printf "$1" >"$top/says"; bash car/run/helper.sh measure >/dev/null 2>&1; echo "$(cat "$G/data/measure.txt" 2>/dev/null) $([ -e "$T/measured" ] && echo known)"; }
ok "nobody answers" "$(says '')" " "
ok "miles" "$(says '560 1 0\n558 1 0\n')" "uk known"
ok "asked for" "$(tail -n 1 "$top/asked")" "-t 1 -o $T/measure 560 558"
ok "nobody answers now: what was heard stays" "$(says '')" "uk "
ok "miles, but the units are not valid" "$(says '560 1 0\n')" "uk "
ok "km" "$(says '558 1 0\n')" "metric known"
ok "not valid, no word about the unit" "$(says '558 2 0\n')" "metric "
ok "something else than km and miles" "$(says '560 2 0\n558 1 0\n')" "metric "

rm -f "$top/asked"; firmware 44.05.10.01
ok "another firmware: nobody asks" "$(says '573 1 0\n571 1 0\n560 1 0\n558 1 0\n') $([ -e "$top/asked" ] || echo quiet)" "metric  quiet"
firmware 44.07.33.32
ok "44.07.33.32: its own numbers" "$(says '573 1 0\n571 1 0\n') $(tail -n 1 "$top/asked")" "uk known -t 1 -o $T/measure 573 571"
ok "km there" "$(says '571 1 0\n')" "metric known"
firmware 44.06.44.22

# ---- the guard's own part, taken out of garage.sh: when it asks
eval "$(sed -n '/^measure() {/,/^}/p' car/run/garage.sh)"
cp car/run/helper.sh "$G/run/"; rm -f "$T/measured" "$T/motion" "$top/says" "$top/asked"
run() { for up in $(seq $1 2 $2); do if [ $measures -lt 40 ] && [ "$up" -ge $measure_at ]; then echo "$3" >"$T/motion"; [ -z "$4" ] || echo "$up stands" >"$T/motion"; measure; wait; fi; done; echo "$measures"; }
measures=0 measure_at=60
run 0 3000 "" >"$top/n"; ok "no answer, nobody looks: five times" "$(cat "$top/n") $(wc -l <"$top/asked")" "5 5"
printf '558 1 0\n' >"$top/says"; measures=0 measure_at=60
run 0 3000 "" >"$top/n"; ok "known at once: not again while nobody looks" "$(cat "$top/n")" 1
run 3002 3240 "" open >"$top/n"; ok "a page is open: every two minutes" "$(cat "$top/n")" 3
run 3242 20000 "" open >"$top/n"; ok "not without end" "$(cat "$top/n")" 40

# ---- the massage tiles: a stand-in for garage-seat
seat() { printf '#!/bin/bash\necho "$*" >>"%s/seat"\nexit %s\n' "$top" "$1" >"$G/bin/garage-seat"; chmod +x "$G/bin/garage-seat"; }
rm -f "$G/bin/garage-seat"; ok "massage, the program is missing" "$(ask 'massage driver')" "1 A part of Garage is missing. Installing Garage again brings it back."
seat 0
for x in driver passenger; do ok "massage $x" "$(ask "massage $x") $(cat "$top/seat")" "0 Passed on. $x"; rm -f "$top/seat"; done
for x in "" " back" " driver passenger" " -b"; do ok "massage$x" "$(ask "massage$x") $(cat "$top/seat" 2>/dev/null)" "1 Which seat? "; done
for x in 1:did.not.take.it 3:was.not.there 4:broke.off 124:broke.off; do seat "${x%%:*}"; ok "massage, garage-seat says ${x%%:*}" "$(ask 'massage driver' | grep -c "^1 .*${x#*:}")" 1; done
echo "units: $n checks, $([ $bad = 0 ] && echo ALL PASSED || echo "$bad FAILED")"; [ $bad = 0 ]

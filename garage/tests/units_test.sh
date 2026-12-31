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
printf 'record=off\nplug=20\nunits=uk\nunitsfrom=metric\n' >"$G/data/settings.txt"
ok "metric, and the other settings stay" "$(ask 'units metric') $(kept)" "0 Shown in kilometres from now on. record=off plug=20 units=metric unitsfrom=metric "
printf 'settings=on\r\nunits=uk\r\n' >"$G/garage.conf"
ok "what the installer said then" "$(ask 'units metric') $(kept)" "0 Shown in kilometres from now on. record=off plug=20 units=metric unitsfrom=uk "
ok "no other word" "$(ask 'units miles') $(kept)" "1 Metric or UK? record=off plug=20 units=metric unitsfrom=uk "
ok "none at all" "$(ask 'units')" "1 Metric or UK?"
echo "100 moves" >"$T/motion"
ok "not while the car moves" "$(ask 'units uk') $(kept)" "1 Only while the car stands. record=off plug=20 units=metric unitsfrom=uk "
echo "100 stands" >"$T/motion"; echo 'units=uk' >"$G/garage.conf"
ok "not without the page Settings" "$(ask 'units metric')" "1 This part of Garage is not switched on (garage.conf)."
echo "units: $n checks, $([ $bad = 0 ] && echo ALL PASSED || echo "$bad FAILED")"; [ $bad = 0 ]

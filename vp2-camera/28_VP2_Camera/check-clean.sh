#!/bin/sh
# check-clean.sh - only reads: is anything of mod 28 left on this NAC? After uninstall.sh and a restart. Lines: OK, LEFT (something of 28), INFO.
HERE=$(cd "$(dirname "$0")" && pwd); PL=$HERE/payload
[ -f "$PL/common.sh" ] || { echo "payload/common.sh is missing here: copy the whole folder"; exit 1; }
. "$PL/common.sh"
n=0
ok() { echo "  OK    $*"; }; info() { echo "  INFO  $*"; }; left() { echo "  LEFT  $*"; n=$((n+1)); }
gone() { if is_there "$1"; then left "$1 ($2)"; else ok "$1 is not there ($2)"; fi; }
echo "== files"
for u in $UNITS; do gone "$SYSD/$u" "unit"; gone "$WANTS/$u" "its link"; done
gone "$D" "the folder of the mod"
for x in $PROGRAMS; do
    f=$SYSD/${x%%:*}.service.d/zz-nacu-preload.conf
    if grep -qs /run/nacu28/ "$f"; then left "$f names our library"; else ok "${x%%:*}.service loads nothing of ours"; fi
done
if [ "$(readlink "$CONF" 2>/dev/null)" = "$RUN/better_camera.conf" ]; then left "$CONF (our link)"
elif is_there "$CONF"; then info "$CONF is there, but it is not ours"; else ok "$CONF is not there"; fi
for f in $(find "$R/etc" "$R/opt" "$R/lib/systemd" 2>/dev/null | grep -E 'nacu28|28-vp2-camera' | grep -v -e "^$D" -e "^$SYSD/nacu28-" -e "^$WANTS/nacu28-"); do left "$f"; done
over=$(laid)
if [ -n "$over" ]; then info "something is laid over the camera pages, their files can be compared after a restart:" $over
else
    which_firmware "$PL"                         # not known: compared with 44.07.33.32
    w=$(wrong_sums "$R/" "$PL/pages$V.md5")
    if [ -z "$w" ]; then ok "the five camera pages are the original ones"; else info "not the original camera pages of $FIRMWARES (28 never writes them): $w"; fi
fi
echo "== running now"
if [ -e "$RUN" ]; then left "$RUN (in memory: gone after a restart)"; else ok "nothing of it in memory"; fi
for x in $PROGRAMS; do
    p=$(pid_of "${x%%:*}")
    if [ -z "$p" ]; then info "${x%%:*} does not run"
    elif grep -q /28-vp2-camera/ "$R/proc/$p/maps" 2>/dev/null; then left "${x%%:*} still has our library (until the restart)"
    else ok "${x%%:*} runs without our library"; fi
done
echo
if [ $n = 0 ]; then echo "RESULT: nothing of mod 28 is left"; else echo "RESULT: $n thing(s) of mod 28 are left, see the lines LEFT"; fi
exit 0

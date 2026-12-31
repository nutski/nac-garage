#!/bin/sh
# check-clean.sh - only reads: is anything of mod 29 left on this NAC? After uninstall.sh. Lines: OK, LEFT (something of 29), INFO.
HERE=$(cd "$(dirname "$0")" && pwd); PL=$HERE/payload
[ -f "$PL/common.sh" ] || { echo "payload/common.sh is missing here: copy the whole folder"; exit 1; }
. "$PL/common.sh"
n=0
ok() { echo "  OK    $*"; }; info() { echo "  INFO  $*"; }; left() { echo "  LEFT  $*"; n=$((n+1)); }
gone() { if is_there "$1"; then left "$1 ($2)"; else ok "$1 is not there ($2)"; fi; }
gone "$SYSD/$UNIT" unit; gone "$WANTS/$UNIT" "its link"; gone "$D" "the folder of the mod"; gone "$T/nacu29" "what the helper says"; gone "$Q.nacu29-new" "half a page"; gone "$SYSD/$UNIT.new" "half a unit"
if [ ! -f "$Q" ]; then info "the page of the climate band is not there"
elif has "$Q"; then left "$Q has lines of ours"
elif like_stock "$Q"; then ok "the page of the climate band: Peugeot's own$(grep -qF '>>> NACU 03-fullscreen' "$Q" && echo ', with the lines of mod 03')"
else info "the page of the climate band is not the original one, but has nothing of ours"; fi
if [ -z "$R" ] && pidof nacu29-corner >/dev/null 2>&1; then left "the helper still runs (until the restart)"; else ok "the helper does not run"; fi
echo
if [ $n = 0 ]; then echo "RESULT: nothing of mod 29 is left"; else echo "RESULT: $n thing(s) of mod 29 are left, see the lines LEFT"; fi
exit 0

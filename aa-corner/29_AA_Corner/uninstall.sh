#!/bin/sh
# uninstall.sh [--no-reboot] - takes mod 29 away: its lines out of the climate band's page, its unit and link, and its folder in /opt. The page is then as it was
# before, byte for byte (with mod 03's own lines, if that one stays). Afterwards: sh 29_AA_Corner/check-clean.sh
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=${HERE%/*}; PL=$HERE/payload
say() { echo "[NAC UNCHAINED/29] $*"; }
[ -f "$PL/common.sh" ] || { say "ERROR: payload/common.sh is missing here: copy the whole folder. Nothing was changed." >&2; exit 1; }
. "$PL/common.sh"
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { say "run it as root" >&2; exit 1; }
mount -o remount,rw /
mkdir -p "$D" && touch "$D/DISABLED" || { say "!! cannot write in $D (no room in /opt?). Nothing was changed"; exit 1; }
for f in common.sh feature-apply.sh; do          # a damaged installation gets the two scripts from here
    cmp -s "$PL/$f" "$D/$f" && continue
    cp "$PL/$f" "$D/$f.new" && cmp -s "$PL/$f" "$D/$f.new" && mv -f "$D/$f.new" "$D/$f" || { say "!! cannot copy $f (no room in /opt?). The mod is switched off, not removed"; exit 1; }
done
if ! sh "$D/feature-apply.sh" || has "$Q"; then
    systemctl daemon-reload; sync
    say "!! NOT everything could be removed: see the lines with !! above. The mod is switched off, and the NAC tries again at every start. Or run this again"
    exit 1
fi
rm -rf "${FEATURES:?}/29-aa-corner"; [ ! -e "$D" ] || { say "!! cannot remove $D: run this again"; exit 1; }
[ ! -f "$ROOT/_framework/uninstall-framework.sh" ] || sh "$ROOT/_framework/uninstall-framework.sh"
systemctl daemon-reload; sync
say "removed"
[ "$1" != --no-reboot ] || exit 0
printf '[NAC UNCHAINED/29] Restart the NAC now? [y/N] '; read -r a
case $a in [yY]*) sync; reboot ;; esac
exit 0

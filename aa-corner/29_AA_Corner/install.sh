#!/bin/sh
# install.sh [--reset] [--no-reboot] - mod 29: battery, range and outside temperature in the corner of Android Auto and CarPlay. Run as root ON THE NAC, from the
# copied NAC_UNCHAINED folder, like the other mods, or by install-all.sh. Needs mod 03 (its climate bands go away for the phone) and Garage (the values).
# It adds one block of lines to the page of the right climate band, one unit with its link, and /opt/nac-unchained/features/29-aa-corner.
#   --reset      the settings of this version instead of yours      --no-reboot  does not ask for the restart
# Safe to run again. NACU_ROOT, NACU_TMP: only for tests on a PC.
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=${HERE%/*}; PL=$HERE/payload
say() { echo "[NAC UNCHAINED/29] $*"; }
die() { say "ERROR: $*. Nothing was changed." >&2; exit 1; }
[ -f "$PL/common.sh" ] && [ -f "$ROOT/_framework/install-framework.sh" ] && [ -f "$ROOT/_framework/fw-detect.sh" ] ||
    die "payload/ or the folder _framework is missing. This folder belongs beside the other mods in the copied NAC_UNCHAINED folder"
. "$PL/common.sh"
[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run it as root"
reset= ask=1
for a in "$@"; do case $a in --reset) reset=1 ;; --no-reboot) ask= ;; *) die "unknown word $a" ;; esac; done

# ---- 1. is everything as it must be? Until step 2 nothing is written
w=$(wrong_sums "$PL"); [ -z "$w" ] || die "not as built: ${w% }. Copy the folder again (with FTP: binary)"
[ -d "$FEATURES/03-fullscreen" ] || die "mod 03 is not installed, and without it there is no place for the corner"
[ -f "$Q" ] || die "the page of the climate band is not there"
! has "$Q" || whole "$Q" || die "older lines of this mod in the climate band are not complete"
like_stock "$Q" || die "the page of the climate band is not that of firmware 44.07.33.32, or somebody else has changed it"
. "$ROOT/_framework/fw-detect.sh"
fw_confirm 29 "$ROOT" 29 || exit 1

# ---- 2. the files, first all of them into a folder of their own
sh "$ROOT/_framework/install-framework.sh" || exit 1
N=$FEATURES/29-aa-corner/new
no_new() { rm -rf "${FEATURES:?}/29-aa-corner/new"; }
die() { no_new; say "ERROR: $*. The mod is switched off: run install.sh again, or uninstall.sh." >&2; exit 1; }
mkdir -p "$D/state" && touch "$D/DISABLED" && no_new && cp -r "$PL" "$N" || die "cannot write in $D (no room in /opt?)"
w=$(wrong_sums "$N"); [ -z "$w" ] || die "not as built after copying (no room in /opt?): ${w% }"
if [ -z "$reset" ] && grep -q '^CONFIG_VERSION=2' "$D/config" 2>/dev/null; then say "your settings stay as they are ($D/config)"; cp "$D/config" "$N/config" || die "cannot copy your settings"
else cmp -s "$PL/config" "$N/config" || die "cannot copy the settings (no room in /opt?)"; fi
chmod -R u=rwX,go=rX "$N" && chmod 755 "$D" "$D/state" "$N"/*.sh "$N/nacu29-corner" || die "cannot set the rights"
[ ! -e "$SYSD/$UNIT" ] || systemctl stop "$UNIT" 2>/dev/null                            # the helper's own file is replaced now
mv -f "$N"/* "$D/" && rmdir "$N" || die "cannot put the files in their place"
sync

# ---- 3. on
rm -f "${FEATURES:?}/29-aa-corner/DISABLED"
sh "$D/feature-apply.sh"; code=$?
systemctl daemon-reload; sync
[ $code = 0 ] || { say "NOT COMPLETE: see the lines with !! above. Everything away again: sh 29_AA_Corner/uninstall.sh"; exit 1; }
grep -q corner.ask "$R/opt/garage/bin/garaged" 2>/dev/null || say "  Garage 2.4 is not on this NAC yet: until then the corner has only -- instead of the values"
say "installed. It counts from the next restart of the NAC. After that:  sh $D/feature-apply.sh --status"
[ -n "$ask" ] || exit 0
printf '[NAC UNCHAINED/29] Restart the NAC now? [y/N] '; read -r a
case $a in [yY]*) sync; reboot ;; esac
exit 0

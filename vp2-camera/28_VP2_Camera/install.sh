#!/bin/sh
# install.sh [--reset] [--no-reboot] [--vp2] - mod 28: the camera on the whole screen for cars with VisioPark 2. The libraries and pages are those of
# better_camera by smeukinou, unchanged. Run as root ON THE NAC, from the copied NAC_UNCHAINED folder, like the other mods, or by install-all.sh.
# It only adds files: /opt/nac-unchained/features/28-vp2-camera, two units and their links, the link /etc/better_camera.conf, and its lines in
# the shared list of libraries. No file of the NAC is changed. It counts from the next restart.
#   --reset      the settings of this version instead of yours      --no-reboot  does not ask for the restart
#   --vp2        skips the check which camera the car has
# Safe to run again (update, repair, a new try after the guard switched the mod off). NACU_ROOT, NACU_TMP: only for tests on a PC.
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=${HERE%/*}; PL=$HERE/payload
say() { echo "[NAC UNCHAINED/28] $*"; }
die() { say "ERROR: $*. Nothing was changed." >&2; exit 1; }
[ -f "$PL/common.sh" ] && [ -f "$ROOT/_framework/install-framework.sh" ] && [ -f "$ROOT/_framework/fw-detect.sh" ] ||
    die "payload/ or the folder _framework is missing. This folder belongs beside the other mods in the copied NAC_UNCHAINED folder"
. "$PL/common.sh"
[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run it as root"
reset= ask=1 vp2=
for a in "$@"; do case $a in --reset) reset=1 ;; --no-reboot) ask= ;; --vp2) vp2=1 ;; *) die "unknown word $a" ;; esac; done

# ---- 1. is everything as it must be? Until step 2 nothing is written
w=$(wrong_sums "$PL" "$PL/payload.md5"); [ -z "$w" ] || die "not as built: ${w% }. Copy the folder again (with FTP: binary)"
w=$(foreign); [ -z "$w" ] || die "better_camera is here already, with its own installer (${w% }). First its 99_rollback.sh and a restart"
! mod_08 || die "mod 08 is on, and only one of the two can draw the camera. First 08_Rear_Camera_Tweaks/uninstall.sh and a restart"
for x in $PROGRAMS; do [ -f "$SYSD/${x%%:*}.service" ] || die "this NAC has no ${x%%:*}.service"; done
[ -d "$WANTS" ] || die "this NAC has no $WANTS"
if [ -z "$vp2" ]; then                           # the camera program loads the library of the camera the car has
    p=$(pid_of ovip-parking-aid); seen=$(grep -oE '/libVP[12]\.so' "$R/proc/${p:-none}/maps" 2>/dev/null | sort -u | tr -dc 12)
    case $seen in
        2) say "this car has VisioPark 2" ;;
        1) die "this car has VisioPark 1 (only a rear camera). The mod for it is 08_Rear_Camera_Tweaks" ;;
        *) die "the NAC does not say which camera this car has. Show the camera picture once (reverse gear), then run this again" ;;
    esac
fi
which_firmware "$PL" || die "not the programs of firmware $FIRMWARES: ${w% }"
over=$(laid)
if [ -f "$RUN/applied" ]; then say "the mod is on in this start: the NAC's own camera pages were compared when it began"
elif [ -n "$over" ]; then die "something is laid over the camera pages ($(echo $over)). Restart the NAC first"
else w=$(wrong_sums "$R/" "$PL/pages$V.md5"); [ -z "$w" ] || die "not the NAC's original camera pages: ${w% }"; fi
. "$ROOT/_framework/fw-detect.sh"
fw_confirm 28 "$ROOT" 28 || exit 1

# ---- 2. the files, first all of them into a folder of their own. DISABLED until every one is compared and in its place. A program that has one of
#         our libraries now, and a page that is laid over now, keep the old file until the restart, although its name goes to the new one
sh "$ROOT/_framework/install-framework.sh" || exit 1
N=$D/new
die() { rm -rf "${N:?}"; say "ERROR: $*. The mod is switched off: run install.sh again, or uninstall.sh." >&2; exit 1; }
mkdir -p "$ST" && touch "$D/DISABLED" && rm -rf "${N:?}" && cp -r "$PL" "$N" || die "cannot write in $D (no room in /opt?)"
w=$(wrong_sums "$N" "$N/payload.md5"); [ -z "$w" ] || die "not as built after copying (no room in /opt?): ${w% }"
if [ -z "$reset" ] && grep -q '^CONFIG_VERSION=1' "$D/config" 2>/dev/null; then say "your settings stay as they are ($D/config)"; rm -f "$N/config"
else cmp -s "$PL/config" "$N/config" || die "cannot copy the settings (no room in /opt?)"; fi
chmod -R u=rwX,go=rX "$N" && chmod 755 "$D" "$ST" "$N"/*.sh && rm -rf "${D:?}/libs" "${D:?}/none" "${D:?}/pages" "${D:?}"/pages-*/ && mv -f "$N"/* "$D/" && rmdir "$N" || die "cannot put the files in their place"
rm -f "${D:?}"/programs*.seen "${ST:?}/pending" "${ST:?}/tripped" "${ST:?}/forced" "${ST:?}/on" "${ST:?}/crashed"; sync

# ---- 3. on
rm -f "${D:?}/DISABLED"
sh "$D/feature-apply.sh"; code=$?
systemctl daemon-reload; sync
sh "$D/feature-apply.sh" --status
[ $code = 0 ] || { say "NOT COMPLETE: see the lines with !! above. Everything away again: sh 28_VP2_Camera/uninstall.sh"; exit 1; }
say "installed. It counts from the next restart of the NAC. After that:  sh $D/feature-apply.sh --status"
[ -n "$ask" ] || exit 0
printf '[NAC UNCHAINED/28] Restart the NAC now? [y/N] '; read -r a
case $a in [yY]*) sync; reboot ;; esac
exit 0

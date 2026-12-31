#!/bin/bash
# camera_test.sh - mod 28 (vp2-camera) against folders that stand for a NAC of each firmware it is made for. No car, no root rights. Linux or WSL (it needs links).
# Neither the NAC's files nor those of better_camera are in this repository: here they are made up, and the lists of the mod with them.
#   CAMERA_REAL=DIR  with the true ones: DIR/mod (28_VP2_Camera, completed), DIR/44.07.33.32 and DIR/44.06.44.22 (the programs and pages, each at its place)
#   TEST_SHELL=dash  uses another shell
here=$(cd "$(dirname "$0")" && pwd); . "$here/common.sh"
top=$(mktemp -d) && [ -n "$top" ] || exit 2; trap 'rm -rf "${top:?}"' EXIT
A=44.07.33.32 B=44.06.44.22
export NACU_ROOT=$top/nac NACU_TMP=$top/tmp NACU28_ROUNDS=1
R=$NACU_ROOT M=$top/copied/28_VP2_Camera D=$R/opt/nac-unchained/features/28-vp2-camera
Q=mnt/mmc_ovip/media/datastore/ui/HMIApplications/Vehicle/DriveHMILib/qml/DriveHMILib
mkdir -p "$top/bin" "$top/copied/_framework"
tool() { printf '#!/bin/bash\n%s\n' "$2" >"$top/bin/$1"; chmod +x "$top/bin/$1"; }
tool systemctl '[ "$1" = show ] || exit 0; shift; while :; do case $1 in --*) shift ;; -p) what=$2; shift 2 ;; *) break ;; esac; done
for u in "$@"; do if [ $what = MainPID ]; then echo "MainPID=$(cat "$NACU_ROOT/pids/$u" 2>/dev/null || echo 0)"; else echo "$what=0"; fi; done'
tool mount '[ "$2" = bind ] || exit 0; [ -f "$3" ] && [ -f "$4" ] || exit 1; echo "$3" >>"$NACU_ROOT/laid"; mv "$4" "$4.under"; cp "$3" "$4"; echo "1 1 0:1 / ${4#"$NACU_ROOT"} rw" >>"$NACU_ROOT/proc/self/mountinfo"'
tool umount '[ -e "$1.under" ] || exit 1; mv "$1.under" "$1"; grep -v " ${1#"$NACU_ROOT"} " "$NACU_ROOT/proc/self/mountinfo" >"$NACU_ROOT/m"; mv "$NACU_ROOT/m" "$NACU_ROOT/proc/self/mountinfo"'
tool sync ''; tool fsync ''; tool usleep ''
export PATH="$top/bin:$PATH"
echo 'fw_confirm() { return 0; }' >"$top/copied/_framework/fw-detect.sh"
echo 'mkdir -p "$NACU_ROOT/opt/nac-unchained"; echo true >"$NACU_ROOT/opt/nac-unchained/preload-sync.sh"' >"$top/copied/_framework/install-framework.sh"

# ---- the mod, and the files of the two firmwares
if [ -n "$CAMERA_REAL" ]; then cp -r "$CAMERA_REAL/mod" "$M"; cp -r "$CAMERA_REAL/$A" "$CAMERA_REAL/$B" "$top/"
else
    cp -r "$here/../../vp2-camera/28_VP2_Camera" "$M"; P=$M/payload; rm -rf "${P:?}/libs" "$P"/pages "$P"/pages-*/; mkdir -p "$P/libs" "$P/pages" "$P/pages-$B"
    lib() { echo "library $1" >"$P/libs/$1"; echo "$(sum "$P/libs/$1")  $1"; }
    for l in $(awk '{print $2}' "$P/libs.md5"); do lib "$l"; done >"$top/libs.md5"; mv "$top/libs.md5" "$P/libs.md5"
    for f in $(awk '{print $2}' "$P/pages.md5"); do echo "wide ${f##*/}" >"$P/pages/${f##*/}"; done; echo "wide 0158 without the button" >"$P/pages-$B/DRIVE_0158SkinLogic.qml"
    for v in $A $B; do
        s=; [ $v = $A ] || s=-$v
        for l in programs pages; do for f in $(awk '{print $2}' "$P/$l$s.md5"); do
            mkdir -p "$top/$v/${f%/*}"; case $f in *0158*|usr/*) echo "$v $f"; [ $v = $A ] || echo "and longer" ;; *) echo "both $f" ;; esac >"$top/$v/$f"; echo "$(sum "$top/$v/$f")  $f"
        done >"$top/list"; cp "$top/list" "$P/$l$s.md5"; done
        for f in $(awk '{print $2}' "$P/pages$s.md5"); do w=$P/pages$s/${f##*/}; [ -f "$w" ] || w=$P/pages/${f##*/}; echo "$(sum "$w")  $f"; done >"$top/list"; cp "$top/list" "$P/laid$s.md5"
    done
    for f in $(awk '{print $2}' "$P/payload.md5"); do echo "$(sum "$P/$f")  $f"; done >"$top/list"; cp "$top/list" "$P/payload.md5"
fi

# the mod looks at size and date first, and compares the sums only when those have changed: so the two firmwares are of two days, as they are
find "$top/$A" -type f -exec touch -d 2026-10-01 {} +; find "$top/$B" -type f -exec touch -d 2026-08-01 {} +

nac() {      # FIRMWARE [CAMERA]: a NAC as it runs, the camera was shown once
    rm -rf "${R:?}" "${NACU_TMP:?}"; mkdir -p "$NACU_TMP"; cp -rp "$top/$1" "$R"; W=$R/etc/systemd/system
    mkdir -p "$W/oip-cpi-mandatory.target.wants" "$R/run" "$R/proc/self" "$R/proc/71" "$R/pids"; : >"$R/proc/self/mountinfo"; echo "30.00 9" >"$R/proc/uptime"; echo "run_rsn=1" >"$R/proc/cmdline"
    for u in ovip-parking-aid ovip-sys-veh-drive-app ovip-sys-hmi-uifwkappprocess; do : >"$W/$u.service"; done
    echo 71 >"$R/pids/ovip-parking-aid.service"; echo "4 r-xp /usr/lib/ovip/Vehicle/libVP${2:-2}.so" >"$R/proc/71/maps"
}
install() { said=$($SH "$M/install.sh" --no-reboot "$@" 2>&1); code=$?; }
start() {    # the next start: what is laid over files, /run and /tmp are gone, and none of the programs runs yet
    for u in "$R/$Q"/*.under; do [ ! -e "$u" ] || mv "$u" "${u%.under}"; done
    rm -rf "${R:?}/run" "$R/laid" "${R:?}/pids" "${NACU_TMP:?}"; mkdir -p "$R/run" "$R/pids" "$NACU_TMP"; : >"$R/proc/self/mountinfo"
    $SH "$D/feature-apply.sh" >/dev/null 2>&1; said=$($SH "$D/camera-boot.sh" boot 2>&1)
}
shows() { ( cd "$R" && md5sum $(awk '{print $2}' "$1") ) | sed 's/ \*/  /' | cmp -s - "$1" && echo yes; }                       # LIST: are these the pages the NAC sees?
page() { sum "$R/$Q/DRIVE_0158SkinLogic.qml"; }
untouched() { [ ! -e "$R/opt" ] && [ -z "$(find "$R/etc" -name '*nacu28*')" ] && echo yes; }

for v in $A $B; do
    s=; [ $v = $A ] || s=-$v
    nac $v; install; ok "$v: installed" $code 0; has "$v: it says so" "$said" "installed. It counts from the next restart"
    start; has "$v: on" "$said" "on (starts in a row"; ok "$v: its five wide pages show" "$(shows "$M/payload/laid$s.md5")" yes
    ok "$v: five pages, no more" "$(wc -l <"$R/laid")" 5; ok "$v: the page 0158 is the one for this firmware" "$(page)" "$(sum "$M/payload/pages$s/DRIVE_0158SkinLogic.qml")"
    ok "$v: the libraries are ours" "$(readlink "$R/run/nacu28/libbetter_camera.so")" "$D/libs/libbetter_camera.so"
    ok "$v: the firmware is remembered, once" "$(cd "$D" && ls programs*.seen)" "programs$s.seen"
    start; has "$v: on in the second start too" "$said" "on (starts in a row"; ok "$v: with the same pages" "$(shows "$M/payload/laid$s.md5")" yes
    install --vp2; ok "$v: installed again over itself, while it is on" "$code $(cd "$D" && ls -d pages*/ | tr '\n' ' ')" "0 pages-$B/ pages/ "; start; has "$v: and still on" "$said" "on (starts in a row"
    # one program changed, as by an update nobody knows
    echo x >>"$R/usr/lib/libxsg.so"; start; has "$v: a program was changed: the NAC's own camera" "$said" "the camera is the NAC's own"; ok "$v: nothing is laid" "$([ -e "$R/laid" ] && echo laid)" ""; ok "$v: its own pages show" "$(shows "$M/payload/pages$s.md5")" yes
    nac $v; install; start; echo x >>"$R/$Q/DRIVE_0166SkinLogic.qml.under"; start; has "$v: a page was changed" "$said" "not the NAC's original camera pages"
    nac $v; install; start; said=$($SH "$M/uninstall.sh" --no-reboot 2>&1); has "$v: taken off" "$said" "removed."
    for f in "$R/$Q"/*.under; do mv "$f" "${f%.under}"; done; : >"$R/proc/self/mountinfo"; rm -rf "${R:?}/run/nacu28"; said=$($SH "$M/check-clean.sh"); has "$v: nothing is left" "$said" "nothing of mod 28 is left"; has "$v: and the pages are the original ones" "$said" "are the original ones"
    nac $v 1; install; ok "$v: refused with VisioPark 1" "$code $(untouched)" "1 yes"
done

# ---- a mix is no firmware: every single file of the other one is refused, by the installer and at the start
for f in $(awk '{print $2}' "$M/payload/programs.md5") "$Q/DRIVE_0158SkinLogic.qml"; do for v in $A $B; do
    o=$A; [ $v = $B ] || o=$B
    nac $v; cp -p "$top/$o/$f" "$R/$f"; install; ok "$v with ${f##*/} of $o: not installed" "$code $(untouched)" "1 yes"; has "and only this file is named" "$said" ": ${f}. Nothing was changed"
    nac $v; install; cp -p "$top/$o/$f" "$R/$f"; start; ok "$v, later ${f##*/} of $o: nothing is laid" "$([ -e "$R/laid" ] && echo laid)" ""
done; done
# ---- the whole NAC is updated while the mod is on it, and set back
for v in $A $B; do
    o=$A s=; [ $v = $B ] || { o=$B; s=-$B; }
    nac $v; install; start; for f in "$R/$Q"/*.under; do mv "$f" "${f%.under}"; done; : >"$R/proc/self/mountinfo"; cp -rp "$top/$o/." "$R/"
    start; has "from $v to $o: on" "$said" "on (starts in a row"; ok "from $v to $o: with the pages of $o" "$(shows "$M/payload/laid$s.md5")" yes; ok "from $v to $o: only this one is remembered" "$(cd "$D" && ls programs*.seen)" "programs$s.seen"
done
# ---- an installation of 1.0 is replaced; a copy that was not completed is refused
nac $A; install; rm -rf "${D:?}/pages-$B" "$D"/*-$B.md5; mv "$D/programs.seen" "$D/x" 2>/dev/null; cp "$D/x" "$D/programs.seen" 2>/dev/null; install; start; has "over version 1.0" "$said" "on (starts in a row"
mv "$M/payload/pages-$B" "$top/away"; nac $B; install; ok "without the page for $B: refused" "$code $(untouched)" "1 yes"; has "it says what is missing" "$said" "not as built: pages-$B/"; mv "$top/away" "$M/payload/pages-$B"
nac $B; echo x >>"$R/usr/bin/ovip/Vehicle/parkaid"; echo x >>"$R/usr/lib/libxsg.so"; install; ok "an unknown firmware: refused" "$code $(untouched)" "1 yes"; has "and which ones it is for" "$said" "$A or $B"
if [ $bad = 0 ]; then echo "$n checks, ALL PASSED"; else echo "$bad of $n checks FAILED"; exit 1; fi

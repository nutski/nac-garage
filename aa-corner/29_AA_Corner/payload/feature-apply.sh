#!/bin/sh
# feature-apply.sh [--status] - mod 29 (version 1.2, 31.12): what it has outside its own folder is as it should be, or it is gone (the file DISABLED).
# Run by install.sh and uninstall.sh, and by nac-unchained.service at every start.
#   One block of lines in the page of the right climate band (RWHDScreenUILogicZ5.qml, beside mod 03's block), and one unit with its link in /etc.
#   The page is only touched if it is Peugeot's own apart from the two blocks. It is written beside the old one, compared, and then takes its place.
# Exit code 0: everything asked for is done. The lines with !! are what is wrong.
. "$(dirname "$0")/common.sh" || exit 1
bad=0 changed=0 back_ro=
say() { echo "$ID: $*"; }
fail() { echo "$ID: !! $*"; bad=1; }
rw() { [ $changed = 1 ] || mount -o remount,rw / 2>/dev/null; changed=1; }
page_rw() {
    [ -z "$back_ro" ] || return
    if awk -v m="$MMC" '$2 == m { n = split($4, o, ","); for (i = 1; i <= n; i++) if (o[i] == "ro") r = 1 } END { exit !r }' "$R/proc/mounts" 2>/dev/null; then back_ro=yes; else back_ro=no; fi
    mount -o remount,rw "$MMC" 2>/dev/null
}
page() {                                         # COMMAND: what it prints becomes the page. Whole or not at all
    page_rw; new=$Q.nacu29-new
    if cp -p "$Q" "$new" && "$1" "$Q" >"$new" && [ -s "$new" ] && "$1" "$Q" | cmp -s - "$new" && like_stock "$new" && sync && mv -f "$new" "$Q"; then sync; return 0; fi
    rm -f "${BAR:?}/RWHDScreenUILogicZ5.qml.nacu29-new"; return 1
}

halves() {                                       # what a power cut may have left beside the two files: never read by anybody, and away again now
    if is_there "$Q.nacu29-new"; then page_rw; rm -f "${BAR:?}/RWHDScreenUILogicZ5.qml.nacu29-new"; ! is_there "$Q.nacu29-new" || fail "cannot remove $Q.nacu29-new"; fi
    if is_there "$SYSD/$UNIT.new"; then rw; rm -f "${SYSD:?}/nacu29-corner.service.new"; ! is_there "$SYSD/$UNIT.new" || fail "cannot remove $SYSD/$UNIT.new"; fi
}

off=; [ ! -e "$D/DISABLED" ] || off="switched off"
if [ "$1" = --status ]; then
    say "state: ${off:-on} (version 1.2)"
    if has "$Q"; then if with_ours "$Q" 2>/dev/null | cmp -s - "$Q"; then say "  the climate band has our lines"; else say "  !! the climate band has other lines of ours: run install.sh again"; fi
    elif [ -z "$off" ]; then say "  !! the climate band has no lines of ours"; fi
    p=$(pidof nacu29-corner 2>/dev/null); say "  the helper: $([ -n "$p" ] && echo "runs ($p)" || echo "does not run"), it says: $(cat "$T/nacu29" 2>/dev/null || echo nothing)"
    [ -d "$FEATURES/03-fullscreen" ] && [ ! -e "$FEATURES/03-fullscreen/DISABLED" ] || say "  mod 03 is not on: without it there is no corner"
    ! grep -q '^SIDEBARS=0' "$FEATURES/03-fullscreen/config" 2>/dev/null || say "  mod 03 leaves the climate bands where they are (SIDEBARS=0): so there is no corner"
    grep -q corner.ask "$R/opt/garage/bin/garaged" 2>/dev/null || say "  Garage 2.4 is not on this NAC: the values come from it, the corner has only --"
    exit 0
fi

halves
if [ -z "$off" ]; then
    w=$(wrong_sums "$D")
    if [ -n "$w" ]; then why="its own files are not as built (${w% }): run install.sh again"
    elif [ ! -f "$Q" ]; then why="the page of the climate band is not there"
    elif has "$Q" && ! whole "$Q"; then why="our lines in the climate band are not complete. The page is left as it is"
    elif ! like_stock "$Q"; then why="the page of the climate band is not that of firmware 44.07.33.32, or somebody else has changed it. It is left as it is"
    else why=; fi
    [ -z "$why" ] || { fail "$why"; off="cannot work here"; }
fi
if [ -z "$off" ]; then
    if ! with_ours "$Q" | cmp -s - "$Q"; then if page with_ours; then say "our lines are in the climate band"; else fail "the climate band could not be written (no room?)"; fi; fi
    if ! cmp -s "$D/$UNIT" "$SYSD/$UNIT"; then
        rw; cp "$D/$UNIT" "$SYSD/$UNIT.new" && chmod 644 "$SYSD/$UNIT.new" && mv -f "$SYSD/$UNIT.new" "$SYSD/$UNIT" && say "installed $SYSD/$UNIT" ||
            { rm -f "${SYSD:?}/nacu29-corner.service.new"; fail "cannot write $SYSD/$UNIT"; }
    fi
    [ "$(readlink "$WANTS/$UNIT" 2>/dev/null)" = "../$UNIT" ] || { rw; mkdir -p "$WANTS"; ln -sf "../$UNIT" "$WANTS/$UNIT" || fail "cannot make the link $WANTS/$UNIT"; }
else
    if has "$Q" && whole "$Q"; then if page ours_out; then say "our lines are out of the climate band"; else fail "our lines could not be taken out of the climate band"; fi; fi
    if is_there "$SYSD/$UNIT" || is_there "$WANTS/$UNIT"; then
        rw; systemctl stop "$UNIT" 2>/dev/null
        rm -f "${WANTS:?}/nacu29-corner.service" "${SYSD:?}/nacu29-corner.service"
        if is_there "$SYSD/$UNIT" || is_there "$WANTS/$UNIT"; then fail "cannot remove $UNIT and its link"; else say "removed $UNIT and its link"; fi
    fi
    rm -f "${T:?}/nacu29" "${T:?}/nacu29.new"
fi
[ "$back_ro" != yes ] || mount -o remount,ro "$MMC" 2>/dev/null
[ $changed = 0 ] || { sync; systemctl daemon-reload 2>/dev/null; }
exit $bad

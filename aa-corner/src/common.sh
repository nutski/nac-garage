# common.sh - what the scripts of mod 29 share. Not a program: the others read it in.
# NACU_ROOT, NACU_TMP: a folder that stands for / and one for /tmp, only for tests on a PC (empty on the NAC), as in nac_unchained.
# Every removal in these scripts names our own file in full, behind a variable that must not be empty.
R=${NACU_ROOT:-}; T=${NACU_TMP:-/tmp}
ID=29-aa-corner
FEATURES=$R/opt/nac-unchained/features
D=$FEATURES/29-aa-corner
UNIT=nacu29-corner.service
SYSD=$R/etc/systemd/system; WANTS=$SYSD/multi-user.target.wants
MMC=/mnt/mmc_ovip
BAR=$R$MMC/media/datastore/ui/HMIApplications/UIFramework/UIFwkApplications/HMIInternalApplication/qml/StatusBar
Q=$BAR/RWHDScreenUILogicZ5.qml                   # the right climate band
STOCK=e85655d40f5a65f837228e72bcf005c9           # as Peugeot made it: 44.07.33.32
BEGIN='>>> NACU 29-aa-corner'; END='<<< NACU 29-aa-corner'

without() {                                      # FILE BEGIN END: its text without the lines between these two marks
    awk -v b="$2" -v e="$3" 'index($0, b) { skip = 1 } !skip { print } skip && index($0, e) { skip = 0 }' "$1"
}
ours_out() { without "$1" "$BEGIN" "$END"; }
has() { grep -qF "$BEGIN" "$1" 2>/dev/null; }
whole() {                                        # FILE: does every beginning of ours have its end? Else nobody knows where our lines stop
    awk -v b="$BEGIN" -v e="$END" 'index($0, b) { if (p) bad = 1; p = 1 } index($0, e) { if (!p) bad = 1; p = 0 } END { exit (p || bad) }' "$1"
}
like_stock() {                                   # FILE: is it Peugeot's, apart from our lines and those of mod 03?
    ls_=$(ours_out "$1" | awk -v b='>>> NACU 03-fullscreen' -v e='<<< NACU 03-fullscreen' 'index($0, b) { skip = 1 } !skip { print } skip && index($0, e) { skip = 0 }' | md5sum)
    [ "${ls_%% *}" = "$STOCK" ]
}
with_ours() {                                    # FILE: its text with our lines as the last ones in the band's page, before the brace that ends it
    ours_out "$1" | awk -v bf="$D/block.qml" '{ l[NR] = $0 } /^}[ \t\r]*$/ { last = NR } END { if (!last) exit 1
        for (i = 1; i <= NR; i++) { if (i == last) while ((getline x < bf) > 0) { gsub(/@ROOT@/, "idRWHDScreenUILogicZ5", x); print x } print l[i] } }'
}
wrong_sums() {                                   # DIR: which files do not have the sum of payload.md5
    ( cd "$1" 2>/dev/null && [ -s payload.md5 ] && while read -r s n; do x=$(md5sum <"$n" 2>/dev/null); [ "${x%% *}" = "$s" ] || printf '%s ' "$n"; done <payload.md5 ) || printf 'payload.md5 '
}
is_there() { [ -e "$1" ] || [ -L "$1" ]; }

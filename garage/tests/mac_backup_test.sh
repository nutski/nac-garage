#!/bin/bash
# Exercise the launcher and backup without a network or a car.
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GARAGE_TEST_WS="$tmp/test folder" NACPROBE_TEST_SSH="$tmp/fake ssh" GARAGE_WINDOW=1
export NAC_ADDRESS=192.168.4.7
./garage/garage.sh 2008-diesel new diesel
cat > "$NACPROBE_TEST_SSH" <<'SSH'
#!/bin/bash
set -eu
[[ $* == *BatchMode=yes* && $* == *HostKeyAlias=nac-2008-diesel* && $* == *root@192.168.4.7* ]] || exit 255
cd "$GARAGE_TEST_WS"
mkdir -p etc/systemd/system Data/mnt-wt/wifi/node opt/test
echo example > Data/mnt-wt/wifi/node/mac.txt
COPYFILE_DISABLE=1 tar -cf - etc Data opt
exit "${RESULT:-0}"
SSH
chmod +x "$NACPROBE_TEST_SSH"
probe=./tools/nac-probe-kit/probe.sh
if RESULT=255 "$probe" 2008-diesel backup; then exit 1; fi
folder="$GARAGE_TEST_WS/2008-diesel/backup"
[[ -z $(ls -A "$folder") ]]
"$probe" 2008-diesel backup
[[ $(tar -xOf "$folder"/*.tar Data/mnt-wt/wifi/node/mac.txt) == example ]]
echo 'Mac backup checks passed.'

# The Mods page uses the same backup and SSH identity.
export GARAGE_TEST_SSH="$tmp/mock ssh.py" MODS_TEST_RELEASES="$tmp/releases"
cat > "$GARAGE_TEST_SSH" <<'PY'
import sys
assert 'HostKeyAlias=nac-2008-diesel' in sys.argv
assert 'root@192.168.4.7' in sys.argv
print('garage-connected')
sys.exit(75)  # No mods installed
PY
mods=./tools/nac-mods/mods.sh
[[ $("$mods" 2008-diesel list) == *"OF -"* ]]
if message=$("$mods" 2008-diesel install +06); then exit 1; fi
[[ $message == *"./mods.sh fetch"* ]]
echo 'Mac mods checks passed.'

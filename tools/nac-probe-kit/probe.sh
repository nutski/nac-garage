#!/bin/bash
# Keep the archive private and out of Garage's *.tar list until verified.
set -eu
umask 077
root=$(cd "$(dirname "$0")/../.." && pwd)
car=${1:-}
if [[ $# != 2 || ${2:-} != backup || ! $car =~ ^[a-z0-9][a-z0-9-]{0,22}$ ]]; then
    echo 'Usage: probe.sh CAR backup' >&2
    exit 2
fi
folder="${GARAGE_TEST_WS:-$root}/$car"
case "$car" in
    508|e2008|508-pse|508-diesel) ;;
    *) if [[ ! -f "$folder/garage.conf" ]]; then
           echo "Create the car first with ./garage.sh $car new petrol (or diesel, hybrid, electric)." >&2
           exit 2
       fi ;;
esac
alias_name="nac-$car"
if [[ $car == 508 ]]; then alias_name=192.168.4.2; fi
opts=(-o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=8
      -o StrictHostKeyChecking=accept-new -o "HostKeyAlias=$alias_name")
if [[ -f "$folder/.ssh_nac" ]]; then opts+=(-i "$folder/.ssh_nac"); fi
if [[ -n ${GARAGE_WINDOW:-} ]]; then opts+=(-o BatchMode=yes); fi

mkdir -p "$folder/backup"
tmp=$(mktemp "$folder/backup/nac-backup-$(date +%Y%m%d-%H%M%S).XXXXXX")
trap 'rm -f "$tmp" "$tmp.list"' EXIT
echo "Copying settings from the $car. This takes one to three minutes."
remote="cd / && tar -cf - etc Data/mnt-wt \$(ls -d opt/* opt/oip/* | grep -vE '^opt/oip(/speech)?$')"
code=0
"${NACPROBE_TEST_SSH:-ssh}" "${opts[@]}" "root@${NAC_ADDRESS:-192.168.4.2}" "$remote" </dev/null >"$tmp" || code=$?
if (( code > 1 )) || ! tar -tf "$tmp" >"$tmp.list" ||
   ! grep -q '^etc/systemd/system/' "$tmp.list" ||
   ! grep -q '^Data/mnt-wt/wifi/node/mac\.txt$' "$tmp.list" ||
   ! grep -q '^opt/' "$tmp.list"; then
    echo 'THE COPY IS NOT COMPLETE. Check the Wi-Fi and the NAC, then try again.' >&2
    exit 1
fi
mv "$tmp.list" "$tmp.tar.list.txt"
mv "$tmp" "$tmp.tar"
if (( code )); then echo 'Warning: some files changed or could not be read.'; fi
echo "Saved $tmp.tar. It holds passwords and the car's identity. Never post it."

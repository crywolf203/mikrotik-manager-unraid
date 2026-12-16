#!/bin/bash
# Called before any database, web server or migration starts.
set -euo pipefail
umask 077
cd /config
id=$(cat /etc/mtm-build)
[[ "$id" =~ ^[0-9a-f]{64}$ ]]
[[ -s pg/PG_VERSION ]] || exit 0
[[ ! -L recovery && ! -L .mtm-build ]]
if [[ -f .mtm-build && $(cat .mtm-build) == "$id" ]]; then exit 0; fi
mkdir -p recovery
chmod 700 recovery
out="recovery/$(date -u +%Y%m%dT%H%M%SZ)-${id:0:12}.tar.gz"
echo "Saving offline pre-upgrade snapshot to /config/$out"
tmp=$(mktemp recovery/.pending.XXXXXX)
trap 'rm -f "$tmp"' EXIT
shopt -s dotglob nullglob
files=()
for item in ./*; do
  [[ "$item" == ./recovery ]] || files+=("$item")
done
tar -czf "$tmp" "${files[@]}"
tar -tzf "$tmp" | grep -x './pg/PG_VERSION' >/dev/null
gzip -t "$tmp"
mv "$tmp" "$out"
# Only this application's dated snapshots are rotated.
mapfile -t archives < <(printf '%s\n' recovery/????????T??????Z-????????????.tar.gz | sort -r)
for old in "${archives[@]:3}"; do
  if [[ $old =~ ^recovery/[0-9]{8}T[0-9]{6}Z-[0-9a-f]{12}\.tar\.gz$ ]]; then rm -f "$old"; fi
done

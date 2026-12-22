#!/usr/bin/env bash

# cleandrive deletes files, so check it only ever touches the chosen volume.
#   It once split volume names at spaces, failed to change directory, and
#   deleted from the caller's directory instead; and an invalid menu choice
#   ran it on everything in /Volumes.
# Runs a copy pointed at fake volumes, with macOS's dot_clean stubbed.

set -u
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

fails=0
err() {
  echo "  ❌ $*"
  fails=$((fails + 1))
}

mkdir -p "$TMP/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >>"%s/dot_clean.log"\n' "$TMP" >"$TMP/bin/dot_clean"
chmod +x "$TMP/bin/dot_clean"
sed "s#^BASEDIR=.*#BASEDIR=\"$TMP/vols/\"#" "$REPO_ROOT/bin.homelink/cleandrive" >"$TMP/cleandrive"
# without this the test would run against the real /Volumes
grep -qF "BASEDIR=\"$TMP/vols/\"" "$TMP/cleandrive" || {
  echo "  ❌ couldn't redirect BASEDIR; not running"
  exit 1
}

# $1 = what to type at the menu
run() {
  rm -rf "$TMP/vols" "$TMP/cwd" "$TMP/boot" "$TMP/dot_clean.log"
  mkdir -p "$TMP/vols/My Drive/sub" "$TMP/vols/Other" "$TMP/cwd" \
    "$TMP/vols/Guji TM" "$TMP/vols/Guji CCC" "$TMP/vols/Guji CCC 1" "$TMP/vols/Recovery" "$TMP/boot"
  ln -s "$TMP/boot" "$TMP/vols/Renamed Boot Disk"
  touch "$TMP/vols/My Drive/sub/.DS_Store" "$TMP/vols/My Drive/keep.txt" \
    "$TMP/vols/Other/.DS_Store" "$TMP/cwd/.DS_Store" "$TMP/boot/.DS_Store"
  (cd "$TMP/cwd" && printf "$1" | PATH="$TMP/bin:$PATH" bash "$TMP/cleandrive") >"$TMP/out" 2>&1
}
untouched() {
  local f
  for f in "$@"; do
    [ -e "$TMP/$f" ] || err "deleted $f"
  done
}

echo "· volume name with a space"
run '1\n'
[ ! -e "$TMP/vols/My Drive/sub/.DS_Store" ] || err "chosen volume wasn't cleaned"
untouched "vols/My Drive/keep.txt" vols/Other/.DS_Store cwd/.DS_Store boot/.DS_Store
[ "$(cat "$TMP/dot_clean.log" 2>/dev/null)" = "-m
$TMP/vols/My Drive" ] || err "dot_clean got the wrong arguments"

echo "· invalid choices delete nothing"
run '9\nfoo\n'
untouched "vols/My Drive/sub/.DS_Store" vols/Other/.DS_Store cwd/.DS_Store boot/.DS_Store
[ ! -e "$TMP/dot_clean.log" ] || err "dot_clean ran"

echo "· the boot disk's symlink isn't offered"
if grep -q "Renamed Boot Disk" "$TMP/out"; then err "boot disk was listed"; fi

echo "· backup and recovery drives aren't offered, others still are"
if grep -qE "Guji (TM|CCC)|Recovery" "$TMP/out"; then err "a backup or recovery drive was listed"; fi
for v in "My Drive" Other; do
  grep -q "$v" "$TMP/out" || err "$v is missing from the menu"
done

if [ $fails -ne 0 ]; then
  echo "test_cleandrive: $fails failure(s)"
  exit 1
fi
echo "test_cleandrive: all checks passed"

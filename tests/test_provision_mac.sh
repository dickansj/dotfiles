#!/usr/bin/env bash

# provision-mac.sh can't be run in a test (it really changes the system), so
#   this checks only the pieces that can be lifted out safely. Both guard
#   against `set -e` ending provisioning early, which nobody would notice
#   until setting up a new Mac.

set -u
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
SCRIPT="$REPO_ROOT/provision-mac.sh"
FAKE_HOME="$(mktemp -d)"
trap 'rm -rf "$FAKE_HOME"' EXIT

fails=0
err() {
  echo "  ❌ $*"
  fails=$((fails + 1))
}

echo "· Full Disk Access warning prints, and doesn't end the run"
mkdir -p "$FAKE_HOME/bin"
printf '#!/bin/sh\necho "permission denied" >&2\nexit 101\n' >"$FAKE_HOME/bin/syncdict-agent"
chmod +x "$FAKE_HOME/bin/syncdict-agent"
block=$(sed -n '/^if \[ -x "\$HOME\/bin\/syncdict-agent" \]/,/^fi$/p' "$SCRIPT")
[ -n "$block" ] || err "couldn't find the syncdict-agent block in provision-mac.sh"
out=$(HOME="$FAKE_HOME" bash -c "set -e
$block
echo REACHED_END" 2>&1)
case "$out" in *"Full Disk"*) : ;; *) err "warning didn't print: $out" ;; esac
case "$out" in *REACHED_END*) : ;; *) err "a failing agent ended the script" ;; esac

echo "· preferences section runs with set +e"
relax=$(grep -n '^set +e$' "$SCRIPT" | head -1 | cut -d: -f1)
prefs=$(grep -nE '^(duti|defaultbrowser|defaults|dockutil|osascript) ' "$SCRIPT" | head -1 | cut -d: -f1)
if [ -z "$relax" ] || [ -z "$prefs" ] || [ "$relax" -gt "$prefs" ]; then
  err "set +e must come before the first preference command (line ${prefs:-?})"
fi
if sed -n "$((${relax:-0} + 1)),\$p" "$SCRIPT" | grep -q '^set -e'; then
  err "set -e is turned back on during the preferences section"
fi

if [ $fails -ne 0 ]; then
  echo "test_provision_mac: $fails failure(s)"
  exit 1
fi
echo "test_provision_mac: all checks passed"

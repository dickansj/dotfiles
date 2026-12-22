#!/usr/bin/env bash

# One-off regressions in small commands, each run against stubs that log
#   their arguments one per line.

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
stub() { # $1 = name, $2 = extra output line, if any
  printf '#!/bin/sh\nfor a in "$@"; do echo "$a"; done >"%s/%s.log"\n%s\n' "$TMP" "$1" "${2:-}" >"$TMP/bin/$1"
  chmod +x "$TMP/bin/$1"
}
expect_args() { # $1 = stub name, $2 = label, rest = expected arguments
  local name=$1 label=$2 want got
  shift 2
  want=$(printf '%s\n' "$@")
  got=$(cat "$TMP/$name.log" 2>/dev/null)
  [ "$got" = "$want" ] || err "$label: $name got [$(echo "$got" | tr '\n' '|')]"
  rm -f "$TMP/$name.log"
}

if command -v fish >/dev/null; then
  F="$REPO_ROOT/fish.configlink"
  f() { PATH="$TMP/bin:$PATH" fish --no-config -c "set -p PATH '$TMP/bin'; $1" 2>&1; }

  echo "· tma / tms with and without a session name"
  stub tmux
  f "source $F/functions/tma.fish; tma" && expect_args tmux "tma" attach-session
  f "source $F/functions/tma.fish; tma foo" && expect_args tmux "tma foo" attach-session -t foo
  f "source $F/functions/tms.fish; tms"
  [ ! -s "$TMP/tmux.log" ] || err "tms passed arguments: $(cat "$TMP/tmux.log")"
  f "source $F/functions/tms.fish; tms foo" && expect_args tmux "tms foo" new-session -s foo

  echo "· ghwatch watches origin, not upstream"
  stub git 'echo git@github.com:me/fork.git'
  stub gh 'echo 42'
  f "source $F/aliases.fish; ghwatch" >/dev/null
  expect_args gh "ghwatch" run watch -R git@github.com:me/fork.git --exit-status 42
  rm -f "$TMP/bin/git" "$TMP/bin/gh"
else
  echo "  (fish not installed; skipped fish commands)"
fi

echo "· extract hands unar just the file"
stub unar
touch "$TMP/my file.rar"
if command -v zsh >/dev/null; then
  PATH="$TMP/bin:$PATH" zsh -f "$REPO_ROOT/bin.homelink/extract" "$TMP/my file.rar"
  expect_args unar "extract" "$TMP/my file.rar"
else
  echo "  (zsh not installed; skipped)"
fi

echo "· sublime-wait keeps filenames with spaces whole"
stub subl
stub fakeeditor
sed "s#SUBL=\".*\"#SUBL=\"$TMP/bin/subl\"#" "$REPO_ROOT/bin.homelink/sublime-wait" >"$TMP/sw"
bash "$TMP/sw" "my file.txt" b.txt
expect_args subl "sublime-wait" -w "my file.txt" b.txt
rm -f "$TMP/bin/subl"
EDITOR="$TMP/bin/fakeeditor" bash "$TMP/sw" "my file.txt"
expect_args fakeeditor "sublime-wait fallback" "my file.txt"

link() { # $1 = typed input, $2 = src, $3 = dst
  printf '%s' "$1" | bash -c '
    source "$0/utility/utility_functions.sh"
    overwrite_all=false backup_all=false skip_all=false
    link_file "$1" "$2"' "$REPO_ROOT" "$2" "$3" >"$TMP/link.log" 2>&1
}
reset() {
  rm -rf "$TMP/src" "$TMP/dst" "$TMP/dst.bak"
  mkdir "$TMP/src" "$TMP/dst"
  touch "$TMP/dst/mine"
}

echo "· link_file: an unlisted key asks again; no input skips"
reset
link 'xs' "$TMP/src" "$TMP/dst"
[ "$(ls "$TMP/dst")" = mine ] || err "a link landed inside the existing folder"
[ "$(grep -c 'kip all' "$TMP/link.log")" -eq 2 ] || err "didn't ask a second time"
link '' "$TMP/src" "$TMP/dst"
[ "$(ls "$TMP/dst")" = mine ] || err "changed something with no answer given"

echo "· link_file: backup and overwrite still work"
link 'xb' "$TMP/src" "$TMP/dst"
[ -e "$TMP/dst.bak/mine" ] && [ "$(readlink "$TMP/dst")" = "$TMP/src" ] || err "backup failed"
reset
link 'o' "$TMP/src" "$TMP/dst"
[ "$(readlink "$TMP/dst")" = "$TMP/src" ] || err "overwrite failed"

echo "· link_file: a link reaching the same file another way is left alone"
rm -rf "$TMP/dst"
ln -s "$TMP" "$TMP/alias"
ln -s "$TMP/alias/src" "$TMP/dst"
link '' "$TMP/src" "$TMP/dst"
if grep -q "already exists" "$TMP/link.log"; then err "asked about a link that was already right"; fi

if [ $fails -ne 0 ]; then
  echo "test_commands: $fails failure(s)"
  exit 1
fi
echo "test_commands: all checks passed"

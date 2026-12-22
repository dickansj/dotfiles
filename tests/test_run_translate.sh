#!/usr/bin/env bash

# run-translate once asked for the DeepL key on every run, appending another
#   copy each time, and left the key and venv active in the shell. Runs it
#   in a fake $HOME with a stub venv python, so nothing contacts DeepL.

set -u
command -v fish >/dev/null || { echo "fish not installed; skipping"; exit 0; }

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
FAKE_HOME="$(mktemp -d)"
trap 'rm -rf "$FAKE_HOME"' EXIT
VENV="$FAKE_HOME/.dotfiles/utility/deepl-env"
LOG="$FAKE_HOME/calls.log"

fails=0
err() {
  echo "  ❌ $*"
  fails=$((fails + 1))
}

mkdir -p "$VENV/bin"
touch "$FAKE_HOME/.dotfiles/utility/translate_pdf.py"
cat >"$VENV/bin/python" <<EOF
#!/bin/sh
case "\$1" in
  *translate_pdf.py) shift; echo "key=\$DEEPL_API_KEY args=\$*" >>"$LOG"; exit "\${STUB_EXIT:-0}" ;;
esac
EOF
chmod +x "$VENV/bin/python"

# $1 = typed input, $2 = extra fish code to run first
run() {
  printf '%s' "$1" | env -u DEEPL_API_KEY -u VIRTUAL_ENV HOME="$FAKE_HOME" fish --no-config -c "
    source '$REPO_ROOT/fish.configlink/functions/run-translate.fish'
    $2
    run-translate 'my in.pdf' out.pdf --txt
    echo \"status=\$status leaked=\$DEEPL_API_KEY venv=\$VIRTUAL_ENV.\"" 2>&1
}

echo "· an empty key is refused, not saved"
out=$(run $'\n' "")
case "$out" in *status=1*) : ;; *) err "accepted an empty key: $out" ;; esac
[ ! -e "$LOG" ] || err "ran the translation with no key"

echo "· first run asks for the key, saves it privately, leaves the shell clean"
out=$(run $'test-key\n' "")
case "$out" in *"status=0 leaked= venv=."*) : ;; *) err "unexpected result: $out" ;; esac
[ "$(tail -1 "$LOG" 2>/dev/null)" = "key=test-key args=my in.pdf out.pdf --txt" ] || err "translator called wrongly"
mode=$(ls -l "$VENV/deepl-api-key" 2>/dev/null | cut -c1-10)
[ "$mode" = "-rw-------" ] || err "key file mode is '$mode', expected -rw-------"

echo "· second run doesn't ask again or save another copy"
out=$(run "" "")
case "$out" in *"Enter your"* | *status=1*) err "asked again: $out" ;; esac
[ "$(tail -1 "$LOG" 2>/dev/null)" = "key=test-key args=my in.pdf out.pdf --txt" ] || err "saved key wasn't used"
[ "$(cat "$VENV/deepl-api-key" 2>/dev/null)" = "test-key" ] || err "key file isn't exactly one key"

echo "· a failed translation is reported as a failure"
out=$(run "" "set -gx STUB_EXIT 3")
case "$out" in *status=3*) : ;; *) err "failure was hidden: $out" ;; esac

if [ $fails -ne 0 ]; then
  echo "test_run_translate: $fails failure(s)"
  exit 1
fi
echo "test_run_translate: all checks passed"

# osx-dictionaries

Spell-check vocabulary for macOS, tracked here so a new machine starts with
every word I've already taught it, instead of a blank list. It's the same
idea as upstream sjml's `cspell-words.txt` for VS Code, applied to the apps
I actually write in (Word, BBEdit, and other Mac apps).

## Using it

- **Add a word** in whatever app you're in: *Learn Spelling* in most Mac
  apps, *Add to Dictionary* in Word. Or edit `LocalDictionary` here
  directly (plain UTF-8, one word per line). Either way, the other side
  picks it up automatically within moments, and the change shows up in
  `git status`, ready to commit.
- **Remove a word** from *both* `LocalDictionary` and Word's dictionary
  (Word → Settings → Spelling & Grammar → Dictionaries → Edit). The sync
  only ever adds words, so a word deleted from just one side comes back
  from the other on the next sync.
- **Sync by hand** any time with `syncdict`. It's always safe to run.
- **New machine:** grant Full Disk Access to
  `~/.dotfiles/bin.homelink/syncdict-agent` (System Settings → Privacy &
  Security → Full Disk Access → +). Without it, automatic sync quietly
  does nothing; running `syncdict` by hand still works.
- **Sync seems stuck?** Check `/tmp/syncdict.err`. A permissions error
  there means the Full Disk Access grant is missing or was lost.

## How it fits together

There are two word lists, kept in step:

**`LocalDictionary` (this folder)** is the master copy. `install_symlinks.sh`
symlinks it to `~/Library/Spelling/LocalDictionary`, the shared spelling
list that macOS's own spell checker uses. BBEdit, Mail, TextEdit, Notes,
Safari and most other Mac apps read and write that one list, so for them
the symlink is all that's needed. This is the one file in the repo with a
fixed destination rather than one derived from its name, so
`install_dictionaries()` in [`install_symlinks.sh`](../install_symlinks.sh)
links it explicitly.

**Word's custom dictionary** is separate, and it isn't tracked here. It
lives at `~/Library/Group Containers/UBF8T346G9.Office/Custom Dictionary`,
in Word's own UTF-16LE format with CRLF line endings. It can't simply be
symlinked like the other one: trying that once broke Word outright
("Remove" greyed out, "Edit…" did nothing in Word's Dictionaries panel, and
words it had already learned started getting flagged). Word seems to track
the file by more than its path, probably with a security-scoped bookmark
tied to the original file, and a symlink breaks that. So instead,
[`bin.homelink/syncdict`](../bin.homelink/syncdict) merges the two lists:

- It reads both, takes the union, sorts it case-insensitively, and writes
  the result back to **both**. Words learned in Word flow into the repo,
  and words added here flow into Word. Nothing gets overwritten.
- Duplicates are removed only on an exact match, so case variants
  (`Pneumatological` / `pneumatological`) are both kept.
- If either list can't be read cleanly (no permission, or damaged text), it
  stops with an error and changes nothing.
- It writes a file only when the content actually changes. Besides
  avoiding needless churn, that's what stops the watcher (below) from
  setting itself off in an endless loop, since it watches the same two
  files the sync writes.
- `install_symlinks.sh` runs one sync on every install or re-run.

From then on, a LaunchAgent
([`osx-launchagents/com.jdickan.syncdict.plist`](../osx-launchagents/com.jdickan.syncdict.plist))
watches both files and re-syncs whenever either one changes.

## Why the LaunchAgent runs a separate compiled program

The LaunchAgent doesn't run the `syncdict` script. It runs
`bin.homelink/syncdict-agent`, a small compiled program built from
[`utility/syncdict-agent.rs`](../utility/syncdict-agent.rs). The program
isn't tracked in git; it's built on each machine.

That's because of macOS permissions. Word's Group Container is protected
by Full Disk Access. Running `syncdict` from Terminal works because
Terminal has its own grant, but a LaunchAgent has none, and **the grant
can't be given to a shell script.** macOS checks whichever program is
actually reading the files, and for a script that's the interpreter
(`/bin/bash`), not the script. Making it work would mean granting Full
Disk Access to `/bin/bash` itself, which is far too broad for one small
job. A compiled program is checked as itself, so the grant can go to just
that one file. That's why `syncdict-agent.rs` reimplements the merge
natively instead of calling the script: to be the program macOS checks,
it has to do the file reading and writing itself. `tests/test_syncdict.sh`
runs both versions against the same input to make sure they stay
identical.

**How it gets built:** `install_dictionaries()` compiles it with a plain
`rustc -O`. There's no Cargo project, since it uses only the standard
library. If Rust isn't installed yet, as on a brand-new machine where this
script runs before Homebrew exists, it skips quietly. `provision-mac.sh`
re-runs `install_symlinks.sh` after setting up Rust, which builds it then.

**Rebuilding it loses the Full Disk Access grant.** The binary is ad-hoc
signed (there's no developer certificate), so macOS ties the grant to that
exact build. The fixed identifier it's signed with
(`com.jdickan.syncdict-agent`) doesn't change that; checked on macOS 27,
where a rebuild went from working to "Operation not permitted".
`install_symlinks.sh` only rebuilds when `syncdict-agent.rs` has changed, and
prints a reminder when it does. To grant it again, remove the old
`syncdict-agent` entry from the Full Disk Access list with −, then add the
file back with +. Until then the agent changes nothing, and running
`syncdict` from Terminal still works.

## Encoding

`syncdict` converts between Word's UTF-16LE and plain UTF-8 with `iconv`,
and does everything else with `sed`, `sort`, and `awk` in a byte-safe way.
It's been checked to round-trip Greek, Arabic, and Syriac, including
combining accents such as the dot under the ṣ in `Bardaiṣan`, without
losing or mangling anything. The Rust version uses the standard library's
UTF-16 conversion instead of `iconv`.

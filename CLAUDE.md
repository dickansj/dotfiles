# dotfiles

Personal macOS/Linux dotfiles. A fork of [sjml/dotfiles](https://github.com/sjml/dotfiles),
tracked as a real `upstream` git remote alongside `origin` (`dickansj/dotfiles`) —
not a one-time copy. Check `git log main..upstream/main` for changes worth
pulling in; diff specific files against `$(git merge-base main upstream/main)`
before assuming a diff is content drift vs. just upstream's periodic
`fish_indent` reformatting (they use tabs, this repo uses spaces — expect noisy
whitespace-only hunks).

## Documentation map

This file is design notes and history for AI assistants. The human-facing
docs are separate and should stay in step when behavior changes:
`README.md` (onboarding: install, manual post-install steps, day-to-day
use, repo map, troubleshooting) and per-directory READMEs —
`bin.homelink/README.md` (command index), `fish.configlink/functions/README.md`,
`osx-dictionaries/README.md`, `gui-editors/README.md`, `hazel/README.md`,
`resources/README.md`. For `bin.homelink/`, each script's header comment
is its documentation and the README is only a one-line-per-command index;
`tests/lint.sh` fails if a script lacks either.

## Repo structure

The symlink target is encoded in the filename suffix — this is the whole
mechanism, there's no separate manifest:

| Suffix | Destination | Example |
|---|---|---|
| `*.symlink` | `~/.<name>` | `gitconfig.symlink` → `~/.gitconfig` |
| `*.configlink` | `~/.config/<name>` | `fish.configlink` → `~/.config/fish` |
| `*.homelink` | `~/<name>` | `bin.homelink` → `~/bin` |
| `osx-launchagents/*.plist` | `~/Library/LaunchAgents/<name>` | |
| `osx-dictionaries/LocalDictionary` | hardcoded (see below) | |

Note `*.configlink`/`*.homelink` link the whole directory in one shot (not
file-by-file), so e.g. `~/.config/fish` is itself a symlink to
`fish.configlink/` — editing any file under `fish.configlink/` edits the live
config immediately, no re-linking needed. New top-level `*.symlink`/
`*.homelink`/`*.configlink` entries do need `install_symlinks.sh` re-run.

`osx-dictionaries/` breaks from the filename-suffix convention: its one
tracked word list, `LocalDictionary`, has a fixed destination
(`~/Library/Spelling/LocalDictionary` — macOS's shared system spell-check
list, which BBEdit and most other Cocoa apps defer to instead of keeping
their own) that `install_symlinks.sh`'s `install_dictionaries()` hardcodes
explicitly, symlinking it like everything else. Word's custom dictionary
(`~/Library/Group Containers/UBF8T346G9.Office/Custom Dictionary`, UTF-16LE
+ CRLF) is *not* tracked here — it's generated: symlinking it once broke
Word outright (it tracks the file by more than its path, likely a
security-scoped bookmark), so `bin.homelink/syncdict` two-way-merges it
with `LocalDictionary` instead — union of both lists written back to both
sides, so words learned inside Word flow back into the repo and nothing is
ever clobbered. This now runs automatically: a `WatchPaths` LaunchAgent
(`osx-launchagents/com.jdickan.syncdict.plist`) fires the sync the moment
either file changes. It runs a *compiled* binary
(`utility/syncdict-agent.rs`, built by `install_dictionaries()` via a bare
`rustc` when available) rather than the `syncdict` script itself — macOS's
Full Disk Access protection on Word's Group Container checks the identity
of whatever process performs the file I/O, which for a shell script is
always the interpreter (`/bin/bash`) regardless of which script triggered
it, so only a real compiled binary can be granted access narrowly instead
of handing it to `/bin/bash` wholesale. `syncdict` itself is still there for
running by hand (e.g. right after "Add to Dictionary" in Word, without
waiting on the watcher). Full story, including the one-time Full Disk
Access grant a new machine needs, in `osx-dictionaries/README.md`. The
tracked list is seeded with real accumulated vocabulary rather than
starting empty, same spirit as upstream's `cspell-words.txt` for VS Code.

`osx-launchagents/com.jdickan.homilist-themes.plist` is a second `WatchPaths`
agent, unrelated to the dictionary sync: it fires `tools/themes.py` in the
(separate, cloned-elsewhere) `homilist-cli` repo whenever
`~/Parish/Mirror/Homilies/Homily Summaries` changes, rebuilding that repo's
homily-themes index. Unlike `syncdict`, its target isn't behind Full Disk
Access, so it runs the script directly — no compiled binary, no permissions
grant. It's the first LaunchAgent here whose `ProgramArguments` points outside
this repo, which makes it order-sensitive: `install_launchagents()` symlinks
it early in `provision-mac.sh`, before a fresh machine has cloned
`homilist-cli` at all, so it'll fail quietly (see its `StandardErrorPath`)
until that clone exists. It self-heals from the next `Homily Summaries` write
after that — no re-symlink or reload needed — but see the "Liturgy toolchains"
step in `dotfiles-private/README.md` for the manual nudge if you don't want to
wait for one.

Supporting directories (not part of the symlink convention):
- `install_lists/` — Brewfile (primary), plus `r-packages.txt` (kept manually,
  not consumed by any script — same for anything else added here going
  forward unless something is written to actually use it) and
  `setapp-install.txt` (generated, don't hand-edit: a Hazel rule regenerates
  it via an embedded copy of `utility/setapp-install.sh` whenever a Setapp
  app is added — and since `hazel/Setapp.hazelrules` is a binary export,
  changing that script means updating the rule inside Hazel by hand too).
- `resources/` — fonts, Terminal profile, Office templates, `ssh_config.base`.
- `utility/` — helper scripts, git-subtree tooling, one-off Python utilities.
- `gui-editors/`, `hazel/` — editor extensions and Hazel rules, installed
  separately from the main provision flow.

## Bootstrap / install

Three layers, thin to thick — only the top one is meant to be run on a truly
fresh machine:

1. **`bootstrap.sh`** (`.ps1` on Windows) — the `curl | bash` entry point.
   Downloads a tarball (no git needed yet) to `~/.dotfiles`, then dispatches to
   `provision-mac.sh` or `provision-linux.sh` based on `$OSTYPE`.
2. **`install_symlinks.sh`** — OS-agnostic, idempotent, safe to re-run any
   time. Walks the repo for `*.symlink`/`*.homelink`/`*.configlink` and links
   each via `link_file()` (in `utility/utility_functions.sh`), which prompts
   interactively on conflicts (skip/overwrite/backup, with "all" variants).
3. **`provision-mac.sh`** — heavy, **non-idempotent, run-once-on-a-fresh-Mac**
   (says so explicitly at the top; don't re-run on an already-provisioned
   machine). Runs `install_symlinks.sh`, installs Homebrew + Rosetta, `brew
   bundle`s the Brewfile, sets fish as login shell, re-inits git if needed,
   symlinks itself into `~/Projects/dotfiles`, installs Vundle vim bundles,
   then a long tail of `defaults write` calls for Finder/Trackpad/Dock/Safari,
   ending with `dockutil` Dock setup.
   `provision-linux.sh` is the stripped-down sibling (no sudo assumed):
   symlinks, self-link into `~/Projects/dotfiles`, vim bundles, pyenv.

Python, Ruby, Node, and Rust are all plain Homebrew formulae now (`brew
'python'`, `brew 'ruby'`, `brew 'node'`, `brew 'rustup'`) — the old
asdf-managed-multi-version setup was fully removed from `provision-mac.sh`,
not just paused; there's no plugin list or version-pinning to revive.
Homebrew keeps some formulae keg-only when macOS ships its own version, or
to avoid clobbering a manually-managed toolchain (python, ruby, rustup, and
the `-full` variants of imagemagick/ffmpeg all hit this) — keg-only means no
automatic PATH entry, so each one needs an explicit line in `path.fish`'s
"Installed stuff" block or the shell silently falls back to Apple's
ancient bundled version (or, for rustup, just isn't reachable at all —
Homebrew ships its `cargo`/`rustc`/etc. proxy binaries directly in the keg's
own `bin/`, not in `~/.cargo/bin` the way the native rustup.rs installer
does). Found and fixed six of these this session (python, ruby, rustup,
sqlite, trash, mozjpeg) before writing `utility/check_keg_only_paths.py` to
catch the rest mechanically — see Package management below.

`pip` (the `bin.homelink/pip` wrapper) intentionally does *not* try to
install anything outside an active virtualenv — Homebrew's Python is
externally-managed (PEP 668) and refuses bare `pip install` outside a venv
regardless, so the wrapper just fails with a pointer to `uv` instead
(`uv tool install` for a CLI tool, `uv venv && uv pip install` for a
project).

Rust specifically: `brew 'rustup'` only installs the toolchain multiplexer,
not an actual toolchain (same two-step split as pyenv/asdf) — `brew info
rustup` even shows `rustup self update` disabled in favor of `brew upgrade
rustup`, a deliberate Homebrew choice, not a bug. `provision-mac.sh` runs
`rustup default stable` right after the vim bundles step to close that gap,
then immediately re-runs `install_symlinks.sh` a second time — that's not
redundant, it's what lets `install_dictionaries()`'s `rustc`-gated
`syncdict-agent` build (see osx-dictionaries above) actually happen during
the same bootstrap, since the first `install_symlinks.sh` run happens
before Homebrew (and therefore `rustc`) exists at all.
One quirk worth knowing: since path.fish's PATH ordering prefers the keg's
own `bin/` over Homebrew's `rustup` wrapper script (which redirects
`RUSTUP_OVERRIDE_UNIX_FALLBACK_SETTINGS` to `/opt/homebrew/etc/rustup/`),
rustup's actual config lives at the standard `~/.rustup/settings.toml`, not
the Homebrew-provided one — harmless, just two settings files existing where
only one is actually read.

One cargo-installed tool worth knowing about: `pay-respects` (config.fish's
thefuck replacement — see Fish shell conventions below — swapped in this
session because thefuck's Python startup cost is paid on every new shell)
isn't Brewfile-tracked at all. Its only Homebrew route is a third-party
personal tap (`timescam/homebrew-tap`) that Homebrew's tap-trust gate
refuses to load without an explicit `brew trust`, so `provision-mac.sh`
installs it via `cargo install pay-respects` instead, right after `rustup
default stable`. That same step also installs the `cargo-update` crate,
purely so `envup`'s `cargo` check/up (see Package management below) has
something to shell out to — `rustup update stable` only touches the
toolchain itself, never anything cargo installed into `~/.cargo/bin`, which
needed its own entry in path.fish's `addIfExists` block (distinct from the
keg's own `bin/`, already on PATH per above).

## Package management

Homebrew via `install_lists/Brewfile` is the primary package manager —
formulae, casks, Mac App Store apps (`mas`), and taps all live there in one
file, organized into commented sections (shells/utils, languages, dev tools,
GUI apps, fonts, drivers, MAS). Add new packages to the matching section
rather than the end of the file. Anything from a third-party tap must be
written tap-qualified with `trusted: true` (Homebrew refuses untrusted taps,
and a new Mac trusts nothing, so it only fails there; `lint.sh` checks). `utility/audit-brewfile.py` validates it
(see Working conventions below for details — it's also run as a pre-flight
gate in `provision-mac.sh` now, before any installing starts, not just via
CI); `utility/check_untracked_brew.py` checks the opposite direction —
things installed via ad-hoc `brew install` that never made it into the
Brewfile.

Don't confuse it with the second, untracked Brewfile at
`~/.config/brewfile/Brewfile`: brew-file (`rcmdnk/file/brew-file`) is in
the Brewfile and `config.fish` sources its `brew-wrap.fish`, so every
`brew install`/`uninstall` auto-updates that per-machine list. It dates
from keeping several Macs in sync and is kept as a per-machine record,
but provisioning never reads it — `install_lists/Brewfile` is the only
source of truth (README's "Two Brewfiles" section explains this for humans).

Two more standalone `utility/` diagnostics, same pattern as the two above:
`check_keg_only_paths.py` mechanizes the keg-only PATH check described
above. `check_orphaned_symlinks.py` is a small hand-maintained registry
checking whether a `*.symlink`'s target tool is actually installed (same
failure mode as `devbox_no_prompt`/`condarc.symlink`/`ipython.symlink`/
`virtualenv.symlink`, all since removed). These two and
`check_untracked_brew.py` are hooked into `bin.homelink/envup`'s
`all_check()`, so bare `envup` (which already defaults to `check all`)
surfaces all three automatically. `audit-brewfile.py` isn't: it runs in CI
and as `provision-mac.sh`'s pre-flight check.

`envup` also has a fifth env, `cargo`, alongside the original
`brew`/`cask`/`mas`/`rust` — it checks/updates cargo-installed binaries
(currently just `pay-respects`) via the `cargo-update` crate rather than a
hand-rolled diagnostic like the ones above, since `cargo install-update`
already does that job generically for anything cargo installs, not just
one hardcoded tool. See the Rust specifically note above for why this
needed its own env in the first place (`rustup update stable` doesn't
cover it).

`envup`'s `cask_check`/`cask_up` have their own small hand-maintained
allowlist, `greedyCasks`, for casks Homebrew flags `auto_updates true` (so
plain `brew outdated --cask` skips them, assuming they keep themselves
current) but that get confirmed by hand — on the actual machine, comparing
the real installed app version against the cask's target version — to not
reliably self-update in practice. Entries get checked and upgraded
explicitly with `--greedy-auto-updates` instead of trusting the auto-update
assumption. Starts empty and should stay that way except for confirmed
cases: an early attempt to seed it (fiji/zoom/gog-galaxy) turned out to be
based on a stale Homebrew snapshot that no longer matched the real machine,
so nothing goes on this list without verifying directly against `brew info
--cask <name>` run on the machine in question, right before adding it.

Marked is deliberately not Brewfile-managed: Marked 3 comes from Setapp
(`/Applications/Setapp/Marked.app`), which handles its installs and updates.
Don't add the `marked-app` cask back or pin it — it would install a second
copy alongside the Setapp one.

One `git subtree` is in active use: `vim.symlink/bundle/Vundle.vim` ← upstream
`VundleVim/Vundle.vim`, tracked in `utility/git_subtrees.txt` and managed by
the `utility/git_subtree_*.sh` scripts.

## Fish shell conventions

Fish (`fish.configlink/`) is the primary shell. Files under
`functions/` autoload by filename (`tma.fish` → `tma` command) — see
`fish.configlink/functions/README.md` for what every function does before
adding or changing one.

Conventions observed across existing functions:
- A one-to-two-line comment directly above the `function` line explaining
  purpose/origin (e.g. `# Run tmux attach, putting in a session name if
  provided`).
- Anything taking arguments echoes a `Usage: ...` string and `return 1` on bad
  invocation, rather than failing silently.
- **Every file in `functions/` must wrap its logic in `function <name> ...
  end` matching the filename.** A file with bare top-level statements is a
  real footgun: fish's autoloader sources the file the moment you type its
  name as a command, running any top-level code as a side effect, and *then*
  reports "Unknown command" if no matching function was ever defined — so it
  looks like nothing happened when it actually mutated your shell. (Found and
  fixed a live instance of this — see git history around
  `activate-deepl.fish`/`deactivate-deepl.fish` removal.)

`path.fish` builds `$PATH` manually (comment notes it's "ain't broke"
territory, deliberately not using `fish_user_paths`) — new entries go in
either the `addIfExists` block (existence-checked) or the "Installed stuff"
block (unconditional, mirrors what Homebrew itself provides).

Anything sourced unconditionally from `config.fish`/`conf.d/` runs on
*every* interactive shell start, so a subprocess spawn there is worth
questioning if it's resolving something that doesn't actually change
between shells — `fish --profile-startup /tmp/out.prof -i -c exit` (then
sort the file by its second, microsecond column) is how to check before
assuming a line is fine. Two real instances found and fixed this way:
`config.fish`'s brew-wrap block used to call `(brew --prefix)` twice,
spawning Homebrew's own Ruby interpreter twice per shell just to resolve a
value that's static per machine — now it checks `/opt/homebrew` before
`/usr/local` directly instead (that order is deliberate: if a Rosetta
Homebrew ever exists at `/usr/local` alongside the native arm64 one, arm64
should win, matching the precedence `provision-mac.sh`'s `uname -m` branch
would give it), no subprocess at all. `conf.d/fzf.fish` used to run `fzf
--fish` (fzf regenerating its whole integration script from scratch) on
every shell start — now that output is cached to
`$__fish_cache_dir/fzf-init.fish`, invalidated by comparing the fzf
binary's mtime against a marker stamped at cache-build time (an equality
check via two `-nt`/`-ot` comparisons, not a one-directional "newer than" —
a Homebrew bottle reinstall/downgrade can preserve a build mtime *older*
than the cache, which `-nt` alone would silently miss). Combined, these
cut `config.fish`'s total load time (per the same profiler) from ~64ms to
~13ms.

## Public vs. private split

No secrets live in this repo. The split points:
- **`~/.local/config/config.fish`** — sourced by `fish.configlink/config.fish`
  if present, explicitly commented "not in source control." This is where
  machine-specific env vars/secrets belong, not in any `*.configlink` file.
- **`resources/ssh_config.base`** is *copied* (not symlinked) to `~/.ssh/config`
  during provisioning — deliberate, so host-specific/private entries added
  after that point never end up staged for commit.
- Interactively-prompted secrets (e.g. the DeepL API key in
  `run-translate.fish`) get written into a generated, `.gitignore`'d directory
  (`utility/deepl-env/`), never into a tracked file. It's listed in the
  repo's own `.gitignore` explicitly: the catch-all `.gitignore` that
  `python3 -m venv` drops inside the venv only exists on Python 3.13+, so
  relying on it alone would expose the key on an older Python.

## Working conventions

- This is a single-user config repo — direct commits to `main` are the norm,
  not PRs. No branch protection or required checks.
- `tests/run_all.sh` is the repo's regression suite; `.github/workflows/ci.yml`
  runs it on every push, on both Ubuntu and macOS. Each check pins a bug
  class that actually happened — when fixing a shell bug, add its
  reproduction here so it stays fixed. Run locally before committing
  anything touching shell code. It covers:
  - `lint.sh`: static checks over every tracked file — shebang-at-byte-zero,
    per-interpreter syntax checks, a ShellCheck pass at `--severity=error`
    only (the warning/style tiers would drown in noise from the inherited
    scripts), the `functions/` wrap convention, tracked-symlink hygiene,
    Brewfile grammar, suffix files nested too deep for `install_symlinks.sh`
    to find, and `.plist` well-formedness (`plutil -lint`, macOS only —
    skips quietly on Ubuntu since nothing else validates these and a
    malformed `osx-launchagents/*.plist` would otherwise go undetected
    until someone actually tried to `launchctl load` it), and that every
    `bin.homelink/` script has a header comment and an entry in
    `bin.homelink/README.md` (five had no header and none were indexed).
  - `test_install_symlinks.sh`: a real `install_symlinks.sh` run into a
    throwaway `$HOME` (twice — the second run must skip cleanly, proving
    idempotence), plus a third run with `PATH` stripped to just the base
    system dirs, proving the `rustc`-gated `syncdict-agent` compile step
    skips gracefully instead of failing the whole install when Rust isn't
    available yet (the situation on a truly fresh machine).
  - `test_provision_linux.sh`: `provision-linux.sh`'s own logic beyond what
    `install_symlinks.sh` already covers — the SSH config copy, the
    `~/Projects/dotfiles` symlink (including that a second run doesn't
    error on it), and the git re-init sequence's exact command
    order/arguments. `git`/`vim`/`curl` are stubbed with logging no-ops
    rather than skipped, to actually exercise the script's real control
    flow without hitting the real network (git re-init talks to the real
    GitHub repo; the pyenv step curls and runs a real installer
    unconditionally, with no availability guard at all).
  - `test_fish.sh`: login-shell startup and prompt smoke tests in an
    isolated `$HOME` (including the narrow-terminal, long-path, and
    dash-named-directory cases that have broken the prompt before).
  - `test_syncdict.sh`: an encoding round-trip run against *both*
    dictionary-sync implementations — the `syncdict` bash script and a
    freshly-compiled `syncdict-agent` — asserting identical behavior, since
    they're independent implementations of the same merge logic and
    nothing else would catch them drifting apart. Also asserts both refuse
    to write anything when either dictionary can't be read cleanly.
  - Two portability bugs specifically worth remembering if writing more
    shell-based tests: `mktemp -t NAME` needs an explicit `XXXXXX` template
    (BSD mktemp tolerates a bare prefix; GNU mktemp errors on it), and
    `stat -f` means completely different things on BSD vs. GNU (a format
    string vs. "show filesystem status" — GNU's doesn't even error, it
    just silently succeeds with garbage output, so branch on `uname`
    explicitly rather than relying on one command failing).
  - `test_commands.sh`: one-off regressions in small commands (`tma`/`tms`,
    `ghwatch`, `extract`, `sublime-wait`) and `link_file`'s conflict prompt.
  - `test_run_translate.sh`: `run-translate` with a stub Python - asks for
    the DeepL key once, stores one private copy, leaves nothing in the shell.
  - `test_cleandrive.sh`: `cleandrive` against fake volumes, checking it only
    ever deletes from the chosen one (spaces in names, invalid choices).
  - `test_provision_mac.sh`: just the pieces of `provision-mac.sh` that can
    run safely - the Full Disk Access warning block with a stub agent under
    `set -e`, and that `set +e` precedes the preferences section.
  - Not covered, and not easily fixable: the rest of `provision-mac.sh` (real,
    non-idempotent system mutation — Homebrew, `defaults write`, Dock,
    Rosetta — can't safely run in CI), and the `utility/check_*.py`/
    `audit-brewfile.py` scripts (need live Homebrew state; installing the
    whole ~270-package Brewfile just to test hygiene scripts isn't worth
    it for a single-user repo).
- `.github/workflows/check-brewfile.yml` runs `utility/audit-brewfile.py` on
  push and weekly via cron, checking every `brew`/`cask`/`mas` entry in the
  Brewfile against the live Homebrew/App Store catalogs. Originally inherited
  from upstream sjml and silently red for years (GitHub had auto-disabled its
  schedule from inactivity) — fixed and re-enabled in this session. The
  script now accounts for Homebrew's formula aliases and cask `old_tokens`
  when checking names, so a real failure means something's actually gone
  or disabled, or capped at an older macOS (which aborts `brew bundle` on a
  new Mac); packages that are only deprecated print a warning instead
  (confirm with `python3 utility/audit-brewfile.py` locally, which caches
  `utility/formula.json`/`cask.json` for a week — delete them to force a
  fresh fetch sooner). `check_untracked_brew.py` shares the same cache
  files and expiry, and keeps a `KNOWN_UNMANAGED` allowlist for apps
  that are installed on purpose but deliberately not Brewfile-managed
  (the pinned Affinity V2 trio, etc.) so routine `envup` runs
  stay quiet.
- Commit messages: explain *why*, not just what changed; keep them to a few
  lines, no verbose bullet essays.
- When pulling a change in from `upstream/main`, check whether it's entangled
  with an unrelated reformatting/grab-bag commit before cherry-picking —
  hand-apply the substantive lines instead if so, rather than dragging in
  unrelated file changes.
- Before adding a fish function or config change, test it in a fresh `fish -c
  '...'` subshell (not just visual inspection) — the autoload footgun above is
  exactly the kind of bug that only shows up at invocation time.

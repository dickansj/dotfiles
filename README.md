# dotfiles

My dotfiles: the scripts and config that take a fresh Mac (or, more
loosely, a Linux box) and set it up the way I like. This is a fork of
[sjml/dotfiles](https://github.com/sjml/dotfiles), customized for my own
workflows. Most of the underlying machinery is his work.

- [Read this first](#read-this-first)
- [How it works](#how-it-works)
- [Setting up a new Mac](#setting-up-a-new-mac)
- [Linux and Windows](#linux-and-windows)
- [Day to day](#day-to-day)
- [What's where](#whats-where)
- [Tests and CI](#tests-and-ci)
- [Troubleshooting](#troubleshooting)

## Read this first

**This is one person's setup, not a general-purpose installer.** If you
want to use it yourself, fork it and change at least these first:

| What | Where |
|---|---|
| GitHub user `dickansj` in download and clone URLs | `bootstrap.sh`, `bootstrap.ps1`, `provision-mac.sh`, `provision-linux.sh` |
| `/Users/joe/...` hardcoded paths | all three `osx-launchagents/*.plist` (launchd won't expand `~`) |
| Name and email | `gitconfig.symlink`, the `email=` line in `bin.homelink/ssh_make_key`, `paper_meta.yml.symlink` |
| Personal taste | the Dock app list, Firefox Developer Edition as default browser, trackpad and Finder settings, and English + Arabic as system languages, all in `provision-mac.sh` |

**Two scripts, two very different safety levels:**

- `install_symlinks.sh` is **safe to re-run any time**. It only creates
  symlinks, and it asks before replacing anything already there.
- `provision-mac.sh` is **run-once, on a freshly wiped Mac**. It installs
  Homebrew and ~300 packages, changes your login shell, edits
  `/etc/pam.d`, and rewrites dozens of system preferences. Don't run it
  on a machine that's already set up.

**No secrets live here** (the repo is public). Machine-specific settings
and secrets go in `~/.local/config/config.fish`, which `config.fish`
loads if it exists and which is never committed. Settings that can't be
public live in a separate private repo, `dotfiles-private`. Its README
is also the full new-Mac runbook: backups, pre-flight, and restoring app
settings. This README covers only what this repo does.

## How it works

The filename suffix says where each file or directory is linked. There's
no separate list to maintain:

| Suffix | Linked to | Example |
|---|---|---|
| `name.symlink` | `~/.name` | `gitconfig.symlink` → `~/.gitconfig` |
| `name.configlink` | `~/.config/name` | `fish.configlink` → `~/.config/fish` |
| `name.homelink` | `~/name` | `bin.homelink` → `~/bin` |

`install_symlinks.sh` finds these (up to two folders deep) and links each
one. Directories are linked whole, so `~/.config/fish` *is*
`fish.configlink/`. Editing a file there changes your live config
immediately, with nothing to re-run. The script also links:

- every plist in `osx-launchagents/` into `~/Library/LaunchAgents/`
  (macOS only)
- `osx-dictionaries/LocalDictionary` to macOS's shared spelling
  dictionary, and keeps Word's separate dictionary merged with it (see
  [osx-dictionaries/README.md](osx-dictionaries/README.md))

When something is already at a destination, you're asked whether to
skip, overwrite, or back it up (each with an "all" option).

## Setting up a new Mac

### Before you start

- **Sign in to the Mac App Store.** The Brewfile installs App Store apps,
  and provisioning stops and asks you to confirm before continuing.
- **Have your admin password ready.** It's asked for once near the start
  and kept alive until the system-level steps are done.
- **Stay nearby.** It takes hours, mostly `brew bundle`, and it stops
  for prompts: symlink conflicts, the App Store question, and macOS
  permission dialogs (including one for changing the default browser).
- If you're me: work through the pre-flight list in `dotfiles-private`
  first.

### Run it

```bash
curl -fsSL https://raw.githubusercontent.com/dickansj/dotfiles/main/bootstrap.sh | bash
```

This needs no git (fresh Macs don't have it). `bootstrap.sh` downloads
a snapshot of this repo to `~/.dotfiles`, then runs `provision-mac.sh`
(or `provision-linux.sh` on Linux). It refuses to run if `~/.dotfiles`
already exists. If you've already cloned the repo there, run
`~/.dotfiles/provision-mac.sh` directly instead.

### What `provision-mac.sh` does

In order:

1. Takes an APFS snapshot, so you can roll back (see
   [Troubleshooting](#troubleshooting)).
2. Runs `install_symlinks.sh`, and copies `resources/ssh_config.base` to
   `~/.ssh/config`. It's copied, not linked, so hosts you add later stay
   out of the repo.
3. Installs Rosetta (Apple Silicon only) and Homebrew, with analytics off.
4. Checks the Brewfile against the live Homebrew and App Store catalogs,
   and asks whether you're signed in to the App Store. It does both
   before installing anything, so a bad entry fails fast instead of 150
   packages in.
5. Installs everything in `install_lists/Brewfile`: command-line tools,
   GUI apps, fonts, and App Store apps.
6. Using sudo: makes fish your login shell, links Homebrew's OpenJDK for
   the system, lets Touch ID approve `sudo`, and sets a couple of
   login-window options.
7. Turns `~/.dotfiles` into a real git checkout (the bootstrap download
   isn't one) with `origin` set to the SSH URL, and links it to
   `~/Projects/dotfiles`.
8. Installs vim plugins (Vundle) and sets up Rust (`rustup default
   stable`). Then it runs `cargo install` for `pay-respects` and
   `cargo-update`, and runs `install_symlinks.sh` again, which can now
   compile the dictionary-sync helper because Rust exists.
9. Installs the Fira Mod fonts and the Terminal.app profile, sets file
   associations (`duti.symlink`), and sets Firefox Developer Edition as
   the default browser.
10. Writes a long list of macOS preferences (Finder, trackpad, Dock,
    Safari, screenshots, software updates, and more; each one has a
    comment in the script), lays out the Dock, and links iCloud Drive to
    `~/iCloudDocs`.

### After it finishes

These steps can't be automated:

- [ ] **Restart.** Several preferences and the LaunchAgents only take
      effect after you log in again.
- [ ] **Grant Full Disk Access** to
      `~/.dotfiles/bin.homelink/syncdict-agent` (System Settings →
      Privacy & Security → Full Disk Access → +). Without it, automatic
      Word dictionary sync fails silently. Provisioning prints a warning
      if it detects this.
- [ ] **Make SSH keys** with `ssh_make_key` (see
      [bin.homelink/README.md](bin.homelink/README.md)), then add the
      public key to GitHub so `git push` works over SSH.
- [ ] **Apps from outside Homebrew**: Setapp apps (list in
      `install_lists/setapp-install.txt`), anything noted in the
      Brewfile as self-managed, and editor settings
      ([gui-editors/README.md](gui-editors/README.md)).
- [ ] If you're me: the restore steps in `dotfiles-private`, including
      cloning `~/Projects/homilist-cli`. One LaunchAgent fails quietly
      until that clone exists.

## Linux and Windows

`provision-linux.sh` does much less, because I usually don't have root on
Linux machines. It links the dotfiles, copies the SSH config, makes the
git checkout, links `~/Projects/dotfiles`, installs vim plugins, and
installs pyenv. It's lighter than the Mac script but still not meant
for repeat runs: each run overwrites `~/.ssh/config` with the base copy
and re-runs the pyenv installer.

Windows is barely supported. From an Administrator PowerShell:

```powershell
Invoke-Expression ((New-Object System.Net.WebClient).DownloadString('https://raw.githubusercontent.com/dickansj/dotfiles/main/bootstrap.ps1'))
```

That downloads the repo and runs `provision-windows.ps1`. Right now, all
that script does is enable WSL. The old Chocolatey setup is commented
out, waiting for a move to WinGet.

## Day to day

### Changing config

Edit files in `~/.dotfiles` directly. Because of the symlinks, changes
take effect immediately (open a new shell for fish changes). Re-run
`install_symlinks.sh` only after adding a **new** top-level
`*.symlink`/`*.configlink`/`*.homelink`.

### Adding things

| To add… | Do this |
|---|---|
| A Homebrew package or app | Add a line to the matching section of `install_lists/Brewfile` (see [two Brewfiles](#two-brewfiles) below) |
| A command-line script | Put it in `bin.homelink/`; see [bin.homelink/README.md](bin.homelink/README.md) |
| A fish function | Put it in `fish.configlink/functions/`; see [its README](fish.configlink/functions/README.md) |
| An alias | `fish.configlink/aliases.fish` |
| A `$PATH` entry | `fish.configlink/path.fish` |
| An environment variable or secret for one machine | `~/.local/config/config.fish` (not in git) |

### Two Brewfiles

There are two Brewfiles, and only one is the source of truth:

- **`install_lists/Brewfile`** (in this repo) is what provisioning
  installs. It's organized by hand into commented sections. **This is
  the one that matters.**
- **`~/.config/brewfile/Brewfile`** (on each machine, not in git) is
  written automatically by
  [brew-file](https://homebrew-file.readthedocs.io/). `config.fish` turns
  on its `brew` wrapper, so every `brew install` or `brew uninstall`
  updates this per-machine list. It was originally for keeping several
  Macs in sync. It's a handy record of what's installed on that
  machine, but provisioning never reads it.

So after `brew install something` you want to keep, add it to
`install_lists/Brewfile` by hand. `envup` reminds you: its
`check_untracked_brew.py` step lists anything installed that the repo's
Brewfile doesn't mention.

### Keeping up to date

Run `envup` (in `~/bin`). On its own it checks Homebrew, casks, App
Store apps, the Rust toolchain, and cargo-installed tools for updates,
then runs the repo's health checks. For example, it flags a keg-only
formula missing from `path.fish`, or a config file for a tool that isn't
installed. Upgrade one area at a time with `envup up brew`,
`envup up cask`, and so on.

### Shell behavior that might surprise you

The shell is fish, and a few everyday commands aren't what they normally
are:

- **`rm` is `trash`**: files go to the macOS Trash, not straight to
  deletion. (`trash -s` empties the *whole* Trash; it's not `rm -s`.)
- `ls`, `ll`, `la`… run [eza](https://github.com/eza-community/eza),
  with icons and git status.
- `pip` refuses to run outside a virtualenv and points you to `uv`.
- After a command fails, type `f` to have
  [pay-respects](https://github.com/iffse/pay-respects) suggest a fix.
- Ctrl-R, Ctrl-T, and Alt-C are [fzf](https://github.com/junegunn/fzf)'s
  history, file, and directory pickers.
- `c`, `o`, and `oapp` open things in VS Code, Finder/default app, or a
  named app. `edot` opens this repo in VS Code.
- Git's editor is BBEdit (`core.editor` in `gitconfig.symlink`), and
  merges and diffs open in Kaleidoscope.

Bash (`bashrc.symlink`) is a minimal fallback for remote machines, not
a daily shell.

### Pulling in changes from upstream

`upstream` is a git remote pointing at sjml's original repo. On a new
clone, add it once:

```bash
git remote add upstream https://github.com/sjml/dotfiles.git
```

Then `git fetch upstream && git log main..upstream/main` shows what's
new there. Upstream indents fish files with tabs and this repo uses
spaces, so expect diffs full of whitespace-only noise. Pick over changes
by hand rather than merging wholesale.

## What's where

| Path | What it is |
|---|---|
| `bootstrap.sh`, `bootstrap.ps1` | Download-and-run entry points for a fresh machine |
| `install_symlinks.sh` | Links everything; safe to re-run |
| `provision-mac.sh`, `provision-linux.sh`, `provision-windows.ps1` | Full machine setup, per OS |
| `fish.configlink/` | Fish shell: `config.fish` (startup), `env.fish` (env vars), `path.fish` (`$PATH`), `aliases.fish`, `conf.d/`, `functions/` |
| `bin.homelink/` | Personal commands, on `$PATH` as `~/bin` ([index](bin.homelink/README.md)) |
| `gitconfig.symlink`, `gitignore_global.symlink` | Git identity, editor, LFS, Kaleidoscope merge/diff, global ignores |
| `vimrc.symlink`, `vim.symlink/`, `nvim.configlink/` | Vim config and plugins (Vundle); Neovim just loads the same `~/.vimrc` |
| `tmux.conf.symlink` | tmux; prefix is Ctrl-A, `\|` and `-` split panes |
| `bashrc.symlink` | Minimal bash for remote machines |
| `editorconfig.symlink` | Default indentation and line-ending rules for editors that read EditorConfig |
| `direnv.configlink/` | direnv settings |
| `duti.symlink` | Default app for each file type (applied by `provision-mac.sh`) |
| `yt-dlp.symlink/` | yt-dlp defaults |
| `paper_meta.yml.symlink` | Defaults for sjml's [paper](https://github.com/sjml/paper) writing tool |
| `cspell-words.txt` | Custom words for VS Code's spell checker |
| `osx-dictionaries/` | Shared macOS spelling dictionary plus the Word sync ([README](osx-dictionaries/README.md)) |
| `osx-launchagents/` | Background jobs (see below) |
| `install_lists/` | `Brewfile` (the main package list), `setapp-install.txt` (generated by a Hazel rule; don't edit by hand), `r-packages.txt` (kept by hand for reference; nothing reads it) |
| `gui-editors/` | VS Code, Sublime Text, and BBEdit settings, installed separately ([README](gui-editors/README.md)) |
| `hazel/` | Exported Hazel folder rules ([README](hazel/README.md)) |
| `resources/` | Fonts, Terminal profiles, SSH config base, Office/Xcode templates ([README](resources/README.md)) |
| `utility/` | Helper scripts: the Brewfile and PATH health checks `envup` runs, git-subtree tools, the dictionary-sync helper's source, the PDF translator |
| `tests/` | Regression suite (see below) |
| `notes.txt` | Loose to-do list |
| `CLAUDE.md` | Detailed design notes and history, written for AI coding assistants but readable by anyone wanting the *why* behind a decision |

### LaunchAgents

These run in the background after login:

| Agent | What it does |
|---|---|
| `com.jdickan.ssh-add-keys` | At login, loads SSH keys whose passphrases are in the macOS keychain into the agent |
| `com.jdickan.syncdict` | Whenever either dictionary file changes, merges Word's dictionary with `LocalDictionary` |
| `com.jdickan.homilist-themes` | Whenever `~/Parish/Mirror/Homilies/Homily Summaries` changes, rebuilds the themes index in the separate `homilist-cli` repo |

### The one git subtree

`vim.symlink/bundle/Vundle.vim` is a git subtree of
[VundleVim/Vundle.vim](https://github.com/VundleVim/Vundle.vim), listed
in `utility/git_subtrees.txt`. On a new clone, run
`utility/git_subtree_setup_origins.sh` once to add its remote. After
that, `utility/git_subtree_update_all.sh` pulls in new upstream commits.

## Tests and CI

```bash
tests/run_all.sh
```

Run this before committing changes to shell code. GitHub Actions runs it
on every push, on both Ubuntu and macOS. It covers:

- **`lint.sh`**: every script parses; entry points are executable;
  ShellCheck at error level; fish functions follow the autoload rule;
  the Brewfile has no malformed lines; plists are well-formed; every
  `bin` command has a header comment and is listed in its index.
- **`test_install_symlinks.sh`**: `install_symlinks.sh` run into a
  throwaway home folder, twice (the second run must change nothing), and
  once with Rust unavailable.
- **`test_provision_linux.sh`**: `provision-linux.sh`, with git, vim,
  and curl stubbed out.
- **`test_commands.sh`**: past bugs in small commands, and the
  skip/overwrite/backup prompt.
- **`test_run_translate.sh`**: `run-translate` asks for the DeepL key once
  and leaves nothing behind in the shell.
- **`test_cleandrive.sh`**: `cleandrive` only deletes from the drive you
  picked.
- **`test_provision_mac.sh`**: the few parts of `provision-mac.sh` that can
  run safely on their own.
- **`test_fish.sh`**: fish starts cleanly on a machine missing optional
  tools, and the prompt renders in the cases that have broken it before.
- **`test_syncdict.sh`**: both dictionary-sync implementations handle
  non-Latin text, give identical results, and refuse to overwrite a
  dictionary they can't read.

A second workflow (`check-brewfile.yml`, on push and weekly) checks
every Brewfile entry against the live Homebrew and App Store catalogs.
Run it locally with `python3 utility/audit-brewfile.py`.
The rest of `provision-mac.sh` isn't tested: it changes too much of a real
system to run in CI.

## Troubleshooting

- **Provisioning failed partway.** It isn't safe to simply re-run. Read
  the error, then run the remaining steps from the script by hand. Or
  roll back to the snapshot it took first: in macOS Recovery, choose
  *Restore from Time Machine*, then your startup disk, then the snapshot.
  `provision_timing.txt` in the repo (not committed) records how far
  each run got.
- **A LaunchAgent isn't doing anything.** Each writes its output to
  `/tmp/<name>.out` and `/tmp/<name>.err`, for example
  `/tmp/syncdict.err`. Check that the plist's hardcoded paths exist on
  this machine. To start an agent without logging out:
  `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/<label>.plist`.
- **Word's dictionary stopped syncing.** Almost always Full Disk Access.
  See [osx-dictionaries/README.md](osx-dictionaries/README.md).
- **A command isn't found after `brew install`.** The formula is
  probably keg-only and needs a line in `path.fish`. `envup` (or
  `python3 utility/check_keg_only_paths.py`) lists any that are missing.
- **The shell feels slow to start.** Profile it with
  `fish --profile-startup /tmp/out.prof -i -c exit`, then sort the
  output by its second column.

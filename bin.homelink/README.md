# bin

Small standalone commands. This whole directory is symlinked to `~/bin`,
which `path.fish` puts first on `$PATH`, so everything here is runnable by
name from any shell.

**Each script's own header comment is its documentation**: what it does,
how to call it, and anything odd about it. This page is only an index, so
you can find a command without opening every file. To add a command:

1. Put an executable script here (shebang on line 1, `chmod +x`).
2. Start it with a comment saying what it does, plus a `Usage:` line if it
   takes arguments.
3. Add one line for it below.

`tests/lint.sh` fails if a script is missing from this index or has no
header comment, so this list can't quietly fall out of date.

"Needs" lists anything outside the Brewfile, or anything provisioning
doesn't install. Scripts marked *(upstream)* came from
[sjml/dotfiles](https://github.com/sjml/dotfiles) and may not all fit this
setup. They're kept until there's a reason to drop them.

## Package and environment management

| Command | What it does |
|---|---|
| `envup` | Checks for updates across Homebrew, casks, Mac App Store, the Rust toolchain and cargo-installed tools, then runs the repo health checks in `utility/`. Bare `envup` = `envup check all`; `envup up brew` (etc.) upgrades one at a time. *(upstream, extended)* |
| `brew` | Wrapper that turns the old `brew cask install foo` spelling into `brew install --cask foo`. Everything else goes straight to the real `brew`. *(upstream)* |
| `pip` | Runs the active virtualenv's `pip`. Outside a venv it refuses and points you to `uv`, since Homebrew's Python won't take a bare `pip install` anyway. *(upstream, changed)* |

## Files and documents

| Command | What it does |
|---|---|
| `extract <file>` | Unpacks whatever archive you give it (tar/gz/bz2/xz/zip/rar/7z/…) or mounts a `.dmg`. *(upstream)* |
| `pdf_optimize <in> [out]` | Shrinks a PDF with Ghostscript (`/ebook` settings, 150 dpi images). Default output is `<name>_opt.pdf`. *(upstream)* |
| `cwk2pdf <folder>` | Converts every AppleWorks/ClarisWorks file in a folder to PDF. Needs LibreOffice in `/Applications` (not in the Brewfile). |
| `docx2md <file.docx>` | Converts a Word file to Markdown on stdout, without pandoc's stray backslashes around brackets. *(upstream)* |
| `wcs <file>` | Paragraph word-count stats for a text file. *(upstream)* |
| `make-woffs <font>…` | Converts fonts to `.woff2`. *(upstream)* |
| `ebook-convert`, `ebook-viewer` | Call calibre's bundled tools by their full path, which works around a sandboxing bug that breaks them when run through a symlink. *(upstream)* |
| `syncdict` | Merges Word's custom dictionary with `osx-dictionaries/LocalDictionary`, both ways. Usually runs on its own; see [osx-dictionaries/README.md](../osx-dictionaries/README.md). |

## Drives and volumes

| Command | What it does |
|---|---|
| `eject-prep` | Kills the QuickLook/thumbnail processes that keep external drives "in use", then unmounts every external drive. Bound to a Keyboard Maestro hotkey (setup in its header). *(upstream, extended)* |
| `cleandrive` | Pick an external volume from a menu and strip Finder's `.DS_Store`/`._*`/`.Trashes` clutter from it. Backup drives (`… TM`, `… CCC`), `Recovery` and the boot disk aren't offered. *(upstream, changed)* |
| `fat32_max_calc <video>` | Works out the bitrate budget that keeps a video under FAT32's 4 GB file limit. *(upstream)* |

## Networking and SSH

| Command | What it does |
|---|---|
| `ssh_make_key [name]` | Makes an ed25519 key, adds it to the macOS keychain, optionally uploads it with `ssh-copy-id`, and adds a `Host` block to `~/.ssh/config` (see [resources/README.md](../resources/README.md#ssh_configbase)). The key comment is hardcoded to the email near the top of the script. *(upstream)* |
| `proxy user@host` | Sends all Wi-Fi traffic through a SOCKS tunnel over SSH until you press Ctrl-C. *(upstream)* |
| `tmpup <file>…` | Uploads files over SFTP and copies the resulting URL to the clipboard. Needs a `~/.config/tmpup.json` (format in the header; not tracked). *(upstream)* |
| `live-server [dir]` | Serves a folder on the first free port from 3000 up, with auto-reload. Needs `cargo install live-server` (not done by provisioning). *(upstream)* |

## Notifications, macOS glue, odds and ends

| Command | What it does |
|---|---|
| `notify <command…>` | Runs a command, then pops a macOS success or failure banner with a sound (built-in `display notification`, nothing to install). Exits with the command's status. *(upstream, changed)* |
| `get-frontmost` | Prints the path of the frontmost app's bundle. *(upstream)* |
| `sublime-wait <file>` | Opens a file in Sublime Text and waits for it to close. Used as `$VISUAL`; falls back to `$EDITOR`. *(upstream)* |
| `dieroller <dice>` | Rolls tabletop dice from a string like `3d6 + 2`; add `--basic` to print only the total. *(upstream)* |
| `techlorem` | Fills the terminal with green random hexdump. Just for fun. *(upstream)* |

## Not in git

`syncdict-agent` also shows up here once built. It's a compiled binary,
built from `utility/syncdict-agent.rs` by `install_symlinks.sh` and
gitignored. It's what the dictionary-sync LaunchAgent runs; see
[osx-dictionaries/README.md](../osx-dictionaries/README.md) for why it
has to be a compiled binary rather than a script.

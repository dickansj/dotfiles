# gui-editors

Settings for the graphical text editors. **`provision-mac.sh` doesn't run
any of this.** Run it yourself once the editors are installed (the Brewfile
installs all three):

```bash
~/.dotfiles/gui-editors/setup-all.sh
```

That runs each editor's own `setup.sh`. You can also run one by itself,
e.g. `gui-editors/vs-code/setup.sh`. Each one symlinks files into the
editor's settings folder, and like `install_symlinks.sh`, it asks before
replacing anything already there. Because they're symlinks, a settings
change made in the editor lands straight in this repo, ready to commit.

| Editor | What `setup.sh` does |
|---|---|
| **VS Code** (`vs-code/`) | Links `settings.json` and `keybindings.json` into `~/Library/Application Support/Code/User/` (`~/.config/Code/User/` on Linux), then installs every extension in `extensions.txt`. Needs the `code` command, which the VS Code cask provides. |
| **Sublime Text** (`sublime-text/`) | Links all of `user-directory/` as Sublime's `Packages/User` folder. Its `.gitignore` keeps Package Control's caches out of the repo. |
| **BBEdit** (`bbedit/`) | Links the saved grep patterns and custom menu shortcuts into `~/Library/Application Support/BBEdit/Setup/`. The main preferences aren't here; see [bbedit/README.md](bbedit/README.md). |

## Keeping the VS Code extension list current

`extensions.txt` is a snapshot, not a live list. After installing or
removing extensions, refresh it and commit:

```bash
~/.dotfiles/gui-editors/update-extension-lists.sh
```

## Why these aren't `*.symlink` files at the top level

Each editor keeps its settings in its own folder under
`~/Library/Application Support/`, not in `~` or `~/.config`, so the usual
filename-suffix convention can't reach them. The `*.symlink` files inside
`vs-code/` only use that suffix for their own `setup.sh` to find; they sit
too deep for `install_symlinks.sh`, which is deliberate (`tests/lint.sh`
exempts this folder from its depth check).

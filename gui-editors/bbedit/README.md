# BBEdit

`setup.sh` (or `../setup-all.sh`) symlinks two files into
`~/Library/Application Support/BBEdit/Setup/`:

- `Grep Patterns.xml`: saved search-and-replace patterns
- `Menu Shortcuts.plist`: custom keyboard shortcuts

BBEdit's main preferences
(`~/Library/Containers/com.barebones.bbedit/Data/Library/Preferences/com.barebones.bbedit.plist`)
are **not** kept here, because they include the license serial and some
personal details. They live in the private `dotfiles-private` repo, which
says how to export and restore them.

BBEdit is also git's commit editor (`core.editor = bbedit -w` in
`gitconfig.symlink`), and the default app for plain text, source code, and
Markdown (`duti.symlink`).

# fish functions

Fish autoloads any file here as a function named after the file (e.g. `tma.fish` →
`tma`), so everything below is available in any interactive shell without further
setup. `fish_prompt` and `fish_user_key_bindings` are exceptions: fish calls
those itself, so you never type them.

**Adding a function:** name the file after the function, wrap everything in
`function <name> … end` (fish runs any code outside it as soon as you type
the name, then claims the command doesn't exist; `tests/lint.sh` enforces
this), put a one-line comment above `function` saying what it does, and print
a `Usage:` line on bad arguments. Then add a section here and try it in a
fresh `fish -c '<name> …'`.

Aliases, environment variables, and `$PATH` live one level up, in
`aliases.fish`, `env.fish`, and `path.fish`; `config.fish` ties them together
at startup.

## `take`
```
take <dir>
```
Basic port of oh-my-zsh's `take`: `mkdir -p` the given directory and `cd` into it.
Handles nested paths in one shot (`take a/b/c`). Does not include OMZ's extended
behavior for URLs (download+extract) or `user/repo` (git clone) — just the plain
directory case.

## `transcribe`
```
transcribe [-l <locale>] <file1> [file2 ...]
```
Batch-transcribes audio/video files to `.srt` subtitles using
[`yap`](https://github.com/finnvoor/yap) (Apple's on-device Speech framework, runs
offline). For each file, strips the extension and writes `<name>.srt` alongside it.

- `-l`/`--locale` sets a BCP-47 locale (e.g. `en-US`, `es-ES`) and must be given
  *before* the file list — argument parsing stops at the first non-flag token.
- Skips (with a message) any argument that isn't an existing file.
- Requires `yap` (`brew 'yap'` in the [Brewfile](../../install_lists/Brewfile)).

```fish
transcribe lecture.mp4
transcribe interview1.mov interview2.mov
transcribe -l fr-FR clip.m4a
```

## `tma`
```
tma [session-name]
```
`tmux attach-session`, optionally targeting a named session. With no argument,
attaches to whatever tmux considers current.

## `tms`
```
tms [session-name]
```
`tmux new-session`, optionally with a name (`-s`). With no argument, starts an
unnamed session.

## `rtab`
```
rtab
```
Prints the current working directory shortened path-segment-by-segment down to
the minimum number of characters needed to stay unambiguous within its parent
directory — the last segment is always shown in full, and `$HOME` collapses to
`~`. Used by [`fish_prompt.fish`](fish_prompt.fish) to keep the prompt narrow.
Example: `~/Documents/papers/final` → `~/Doc/p/final`. Not meant to be
called directly, but harmless to run standalone.

## `fish_prompt`
Not user-invoked — fish calls this automatically to draw the prompt. Renders a
two-line boxed prompt: cwd (via `rtab`), an emoji tag when inside a Python venv
(🐍) or nested conda env (🐉), then user@host on the closing
line (color-coded: cyan normal, green over SSH, red as root). Also defines a
`fish_prompt`-adjacent `on_exit` hook that deactivates any active Python venv when
the shell exits. Widens/narrows automatically to fit terminal width, dropping
user/host first if the line won't fit.

Also pops a macOS notification banner (with a sound: Glass for success, Basso
for failure) when a command took over 10 seconds and you've switched away from
the terminal, same as running it through `notify`. Only in a macOS GUI
terminal; skipped over SSH, on Linux, and for commands typed with a leading
space.

## `fish_user_key_bindings`
Fish's designated hook for custom key bindings — called automatically on shell
init. Here it just delegates to `fzf_key_bindings` if that function is defined.
fzf's bindings (Ctrl-R history, Ctrl-T files, Alt-C cd) are set up by
[`conf.d/fzf.fish`](../conf.d/fzf.fish) from a cached copy of `fzf --fish`'s output, which defines
and invokes `fzf_key_bindings` on its own — this hook re-invoking it is a
harmless no-op. (An earlier setup symlinked the Homebrew keg's
`key-bindings.fish` into this directory, but the link hardcoded the Intel
prefix `/usr/local` and broke silently on Apple Silicon.)

## `run-translate`
```
run-translate input.pdf output.pdf [--lang EN] [--txt]
```
Translates a PDF via the DeepL API (see [`utility/translate_pdf.py`](../../utility/translate_pdf.py)).
On first run, creates a Python venv at `utility/deepl-env/`, installs
dependencies, and asks for a DeepL API key. The key is saved to
`utility/deepl-env/deepl-api-key` (readable only by you); delete that file to
be asked again. If `DEEPL_API_KEY` is already set, that's used instead.
Detects Free vs. Pro plan automatically. The venv is never activated and the
key is passed only to the translation command, so neither is left behind in
your shell. The repo's `.gitignore` excludes the whole `deepl-env/` folder, so
the key never touches a tracked file.

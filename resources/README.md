Fonts, templates, profiles, and other files I take with me to every machine.
Nothing here is symlinked automatically. Each section says whether
provisioning installs it or you set it up by hand.

## ssh_config.base
The default SSH settings for every host: fall back to a password when no key
matches, store key passphrases in the macOS keychain, and send keepalives.
`provision-mac.sh` and `provision-linux.sh` **copy** it to `~/.ssh/config`. It's
copied, not symlinked, so host entries added later never end up in the repo.

`bin.homelink/ssh_make_key` keeps that layout as it adds keys. It writes each new
`Host` block above the `####` marker line, then re-appends this file underneath.
Per-host settings therefore come first, and these defaults catch everything
else.

## MLA Template
Overall I like [MLA style format](https://style.mla.org/mla-format/), but they say
the bibliography should also be double-spaced, which I think is just indulgent. So
the `MLA_9_Tight_Bibliography.csl` file is a [Citation Style Language](https://citationstyles.org/)
specification, forked from the [official Zotero one](http://www.zotero.org/styles/modern-language-association), 
with a less expansive bibliography style.

## Fira Mod
*Installed by `provision-mac.sh` (copied to `~/Library/Fonts`).*

[Fira Code](https://github.com/tonsky/FiraCode) is nice, but I'm not a fan of programming
ligatures. Most applications let you turn them off, but macOS's Terminal.app, inexplicably,
does not. So this is a version of the font with the all contextual alternate characters
removed. It's generated from [a minimal fork of the original repo](https://github.com/sjml/FiraCode). (I could have also just changed to a different terminal emulator, but one change 
at a time.) 

There's also a [Nerd Font](https://www.nerdfonts.com/) patched version of Fira Mod here,
for people who like that sort of thing (still no ligatures).

(I am also aware of the ligature-less nature of [the original Fira Mono](http://mozilla.github.io/Fira/), 
but want to retain the otherwise-nice box-drawing characters and other things from Fira Code.)

## Terminal.app Profile
By default, `provision-mac.sh` sets the Terminal profile to the upstream `SJML.terminal`. For convenience, I also include `dickansj.terminal`, the profile I use on my main system, which slightly modifies those settings and defaults to a licensed font ([Dank Mono](https://gumroad.com/l/dank-mono)) rather than the Fira Mod.

## Office Templates
Templates for MS Office. Set the location in Word's Preferences -> File Locations -> User Templates.

## Xcode Templates
Templates for Xcode. `ln -s ~/.dotfiles/resources/Xcode\ Templates ~/Library/Developer/Xcode/Templates/Custom`

## rstudio-prefs.json
R Studio user preferences.
```
mkdir -p ~/.config/rstudio
ln -s ~/.dotfiles/resources/rstudio-prefs.json ~/.config/rstudio
```

## Path Finder Preferences
I use Path Finder as a Finder (partial) alternative. Path Finder preference export is [not supported](https://support.cocoatech.com/discussions/problems/135101-how-to-save-all-path-finder-application-settings-for-use-on-my-other-mac), linking support files across versions has sometimes caused issues, and some functionality is likely to change under Big Sur … so I am maintaining a PDF of the preferences I am setting through the GUI settings.

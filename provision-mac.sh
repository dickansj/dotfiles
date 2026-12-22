#!/usr/bin/env bash

# Note: This script is designed to only be run once, on a completely
#       fresh Mac. If you've already done some setup, it might break
#       things. It's not idempotent -- not even a little.
#       If you're stumbling across this from elsewhere, don't blindly
#       run it without understanding what it does.

# Take APFS snapshot for quick rollback just in case
# If you need to rollback, use: Recovery Mode > Recover from Time Machine > [Select Startup Drive] > [Select Snapshot]."
tmutil snapshot

function timerData() {
  echo $1: $SECONDS >> provision_timing.txt
}

# die on errors
set -e

# set up input
exec </dev/tty >/dev/tty

# make sure we're in the right place...
cd "$(dirname "$0")"
DOTFILES_ROOT=$(pwd -P)

date >> provision_timing.txt
timerData "START"

# copy dotfiles
./install_symlinks.sh

# ssh config
mkdir -p -m 700 ~/.ssh
cp resources/ssh_config.base ~/.ssh/config

# Ask for the administrator password
echo "Now we need sudo access to install {(Rosetta),Homebrew,some GUI apps} and change the shell."
sudo -v
# keep the sudo timestamp fresh until we're done with it; note the loop has
#   to be killed by PID - it's a backgrounded subshell, so a flag variable
#   set later in the parent would never reach it
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
SUDO_KEEPALIVE_PID=$!

if [[ $(uname -m) == 'arm64' ]]; then
  HBBASE=/opt/homebrew

  timerData "PRE-ROSETTA"
  sudo /usr/sbin/softwareupdate --install-rosetta --agree-to-license
  timerData "POST-ROSETTA"
else
  HBBASE=/usr/local

  timerData "PRE-BREW"
fi

HBBIN=$HBBASE/bin

# install homebrew
export HOMEBREW_NO_ANALYTICS=1
echo | /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval $($HBBIN/brew shellenv)

# validate the Brewfile against live Homebrew/App Store catalogs before
#   sinking 20+ minutes into `brew bundle install` only to die partway
#   through on one broken entry
python3 utility/audit-brewfile.py || {
  echo "Brewfile has issues (see above) - fix before provisioning a new Mac."
  exit 1
}

# the Brewfile has a bunch of `mas` entries; those install silently-broken
#   without being signed into the Mac App Store first, so check up front
#   rather than find out ~150 entries into `brew bundle install`.
#   `mas account` used to verify this mechanically, but mas 2.x removed the
#   subcommand (macOS dropped the private API it relied on), so asking is
#   the only check left.
$HBBIN/brew install mas
read -r -n 1 -p "Are you signed into the Mac App Store? [y/N] " masSignedIn
echo
if [[ ! $masSignedIn =~ ^[Yy]$ ]]; then
  echo "Open the App Store app, sign in, and re-run this script."
  exit 1
fi

# Turning off quarantine for casks; assuming I trust any apps that
#   made it into the Brewfile. *slightly* perilous, though.
HOMEBREW_CASK_OPTS="--no-quarantine" \
  $HBBIN/brew bundle install --file=$DOTFILES_ROOT/install_lists/Brewfile

# set fish as user shell
targetShell="$HBBIN/fish"
echo $targetShell | sudo tee -a /etc/shells
sudo chsh -s $targetShell $USER

# homebrew doesn't link OpenJDK by default; do it while we still have sudo
sudo ln -sfn $HBBASE/opt/openjdk/libexec/openjdk.jdk /Library/Java/JavaVirtualMachines/openjdk.jdk

# Reveal IP address, hostname, OS version, etc. when clicking the clock
# in the login window
sudo defaults write /Library/Preferences/com.apple.loginwindow AdminHostInfo HostName

# Show language menu in the top right corner of the boot screen
sudo defaults write /Library/Preferences/com.apple.loginwindow showInputMenu -bool true

# allow Touch ID to enable sudo on the command line
sudo cp /etc/pam.d/sudo_local.template /etc/pam.d/sudo_local
sudo sed -i "" "s/#auth/auth/" /etc/pam.d/sudo_local

# no more sudo needed!
kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
sudo -k

# clean up after homebrew
$HBBIN/brew cleanup -s
rm -rf $($HBBIN/brew --cache)

timerData "POST-BREW"

# make sure we're running in a local git working copy
#  (this hooks us in if we were set up from the bootstrap script)
if [[ ! -d .git ]]; then
    git init --initial-branch=main
    git remote add origin https://github.com/dickansj/dotfiles.git
    git fetch
    git reset origin/main
    git branch --set-upstream-to=origin/main main
    git checkout .
fi
# swap to ssh; credentials can get added later
git remote set-url origin git@github.com:dickansj/dotfiles.git

# Projects folder is where most code stuff lives; link this there, too,
#  because otherwise I'll forget where it is
if [[ ! -d ~/Projects/dotfiles ]]; then
  mkdir -p -m 700 ~/Projects
  ln -s $DOTFILES_ROOT ~/Projects/dotfiles
fi

# any vim bundles
vim +PluginInstall +qall

# make parallel chill
mkdir -p $HOME/.parallel
touch $HOME/.parallel/will-cite

# rust setup
# rustup itself comes from the Brewfile (keg-only, same as python/ruby -
#   path.fish adds its bin dir to PATH); this just configures the default
#   toolchain, which brew install alone doesn't do
$HBBIN/rustup default stable

# pay-respects (thefuck replacement, config.fish sources it if present):
#   installed via cargo rather than Homebrew - its only Homebrew route is a
#   third-party personal tap (timescam/homebrew-tap) that Homebrew's tap-trust
#   gate refuses to load without an explicit `brew trust`, so crates.io (the
#   maintainer's own publish) is the more trustworthy path here.
#   cargo lives in the rustup keg's own bin/, not yet on PATH at this point
#   in provisioning - same reason rustup itself is called via $HBBIN above.
$HBBASE/opt/rustup/bin/cargo install pay-respects

# cargo-update: lets `envup cargo check`/`up` (see bin.homelink/envup) spot
#   and refresh cargo-installed binaries like pay-respects above - rustup
#   updating the toolchain doesn't touch anything cargo itself installed
$HBBASE/opt/rustup/bin/cargo install cargo-update

# install_symlinks.sh already ran once before Homebrew existed, so its
#   rustc-gated syncdict-agent compile step (see install_dictionaries())
#   skipped quietly back then - safe to re-run now that rustc is real
./install_symlinks.sh

# Full Disk Access can't be checked mechanically the way `mas account`
#   used to for MAS sign-in above - macOS dropped that kind of API too.
#   Actually running syncdict-agent once and looking for stderr output is
#   the only real signal available. Doesn't block provisioning (unlike the
#   MAS check): low stakes if missed, since `syncdict` still works fine by
#   hand in the meantime - this is just a heads-up so it isn't discovered
#   later as "why did Word's dictionary silently stop updating."
if [ -x "$HOME/bin/syncdict-agent" ]; then
  # (|| true: the agent exits nonzero in exactly the case this is looking
  #   for, and with set -e that would abort before the warning prints)
  syncdictErr=$("$HOME/bin/syncdict-agent" 2>&1 >/dev/null) || true
  if [ -n "$syncdictErr" ]; then
    echo "⚠️  syncdict-agent couldn't access Word's dictionary - Full Disk Access"
    echo "   probably isn't granted yet. Automatic dictionary sync won't work"
    echo "   until you add it: System Settings → Privacy & Security → Full Disk"
    echo "   Access → + → $HOME/.dotfiles/bin.homelink/syncdict-agent"
  fi
fi

timerData "POST-RUST"

# Everything from here on is independent preference-setting: one command
#   failing (an app that isn't installed yet, a domain macOS now protects, a
#   flag Apple removed) shouldn't cost all the settings after it. Errors
#   still print; they just don't stop the run.
set +e

# set up Terminal
cp ./resources/FiraMod/*.ttf $HOME/Library/Fonts/
cp ./resources/FiraMod/patched/*.ttf $HOME/Library/Fonts/

osascript 2>/dev/null <<EOD
  tell application "Terminal"
    local allOpenedWindows
    local initialOpenedWindows
    local windowID

    set initialOpenedWindows to id of every window

    do shell script "open './resources/SJML.terminal'"
    delay 2
    set default settings to settings set "SJML"

    delay 8
    set allOpenedWindows to id of every window
    repeat with windowID in allOpenedWindows
      if initialOpenedWindows does not contain windowID then
        close (every window whose id is windowID)
      else
        set current settings of tabs of (every window whose id is windowID) to settings set "SJML"
      end if
    end repeat
  end tell
EOD

# let QuickLook stuff run without Gatekeeper complaining
#   (|| true: with set -e, an empty glob or missing attrs would otherwise
#   abort provisioning right here)
xattr -cr ~/Library/QuickLook/* 2>/dev/null || true
qlmanage -r
qlmanage -r cache

# set up default associations
# (Launch Services has to know about the freshly installed apps first, or a set
#   can silently no-op. This used to be `lsregister -kill`, which macOS removed.)
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -r -apps local,system,user
duti ~/.duti

# this will pop a permissions window, but no way around it
#   (this is a good thing to have security around, I will agree)
defaultbrowser firefoxdeveloperedition

# Turn off unneeded menu bar items
defaults -currentHost write dontAutoLoad -array-add "/System/Library/CoreServices/Menu Extras/Displays.menu"
defaults -currentHost write dontAutoLoad -array-add "/System/Library/CoreServices/Menu Extras/Volume.menu"
defaults -currentHost write dontAutoLoad -array-add "/System/Library/CoreServices/Menu Extras/User.menu"

# Clock formatting: with seconds, 12 hr AM/PM, no flashing separators
defaults write com.apple.menuextra.clock DateFormat -string "h:mm:ss a"
defaults write com.apple.menuextra.clock FlashDateSeparators -bool false

# Always show scrollbars
defaults write NSGlobalDomain AppleShowScrollBars -string "Always"

# Text selection in QuickLook
defaults write com.apple.finder QLEnableTextSelection -bool true

# Enable full keyboard access for all controls
# (e.g. enable Tab in modal dialogs)
defaults write NSGlobalDomain AppleKeyboardUIMode -int 3

# Set language and text formats
# Note: if you’re in the US, replace `EUR` with `USD`, `Centimeters` with
# `Inches`, `en_GB` with `en_US`, and `true` with `false`.
defaults write NSGlobalDomain AppleLanguages -array "en" "ar"
defaults write NSGlobalDomain AppleLocale -string "en_US@currency=USD"
defaults write NSGlobalDomain AppleMeasurementUnits -string "Inches"
defaults write NSGlobalDomain AppleMetricUnits -bool false

# Don't open folders in tabs
defaults write com.apple.finder FinderSpawnTab -bool false

# Set ~ as the default location for new Finder windows
defaults write com.apple.finder NewWindowTarget -string "PfHm"
defaults write com.apple.finder NewWindowTargetPath -string "file://$HOME/"

# Only show icons for *external* hard drives, servers, and removable media on the desktop
defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool true
defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowMountedServersOnDesktop -bool true
defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool true

# Don't bug me about using new hard drives for Time Machine
defaults write com.apple.TimeMachine DoNotOfferNewDisksForBackup -bool "true"

# Finder: show all filename extensions
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# Finder: show status bar
defaults write com.apple.finder ShowStatusBar -bool true

# Finder: show path bar
defaults write com.apple.finder ShowPathbar -bool true

# Finder: turn off delay on proxy icon display (>= Big Sur)
defaults write com.apple.Finder NSToolbarTitleViewRolloverDelay -float 0

# Finder: show proxy icons all the time (>= Monterey)
defaults write com.apple.universalaccess showWindowTitlebarIcons -bool "true"

# When performing a search, search the current folder by default
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"

# Disable the warning when changing a file extension
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false

# Avoid creating .DS_Store files on network or USB volumes
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true

# Use list view in all Finder windows by default
# Four-letter codes for the other view modes: `icnv`, `clmv`, `Flwv`
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

# Show the ~/Library folder
#   (|| true: the attribute doesn't exist on every fresh account, and with
#   set -e a failed delete would abort provisioning)
xattr -d com.apple.FinderInfo ~/Library 2>/dev/null || true
chflags nohidden ~/Library

# Expand save and print panels by default
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint2 -bool true

# Save to disk (not to iCloud) by default
defaults write NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false

# Turn off the "feature" where iCloud offloads files you haven't used in a while
defaults write com.apple.bird optimize-storage -int 0

# Automatically quit printer app once the print jobs complete
defaults write com.apple.print.PrintingPrefs "Quit When Finished" -bool true

# Disable “natural” (Lion-style) scrolling
defaults write NSGlobalDomain com.apple.swipescrolldirection -bool false

# disable tap to click
defaults write com.apple.AppleMultitouchTrackpad Clicking -int 0

# enable two-fingered right-click
defaults write com.apple.AppleMultitouchTrackpad TrackpadRightClick -int 1

# disable three-fingered tap for lookup
defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerTapGesture -int 0

# enable three-finger swipe through pages
defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerVertSwipeGesture -int 1

# enable four-finger swipe through fullscreen apps
defaults write com.apple.AppleMultitouchTrackpad TrackpadFourFingerHorizSwipeGesture -int 2

# enable four-finger-swipes for Mission Control and App Expose
defaults write com.apple.dock showMissionControlGestureEnabled -bool true
defaults write com.apple.dock showAppExposeGestureEnabled -bool true
defaults write com.apple.AppleMultitouchTrackpad TrackpadFourFingerVertSwipeGesture -int 2

# enable four-finger spread to show desktop
defaults write com.apple.AppleMultitouchTrackpad TrackpadFourFingerPinchGesture -int 2
defaults write com.apple.AppleMultitouchTrackpad TrackpadFiveFingerPinchGesture -int 2
defaults write com.apple.dock showDesktopGestureEnabled -bool true

# disable Launchpad gesture
defaults write com.apple.dock showLaunchpadGestureEnabled -bool false

# show the app switcher on every monitor
defaults write com.apple.dock appswitcher-all-displays -bool true

# Enable Control-Scroll to zoom screen
defaults write com.apple.universalaccess closeViewScrollWheelToggle -bool true
defaults write com.apple.universalaccess HIDScrollZoomModifierMask -int 262144

# Require password 5 minutes after sleep or screen saver begins
defaults write com.apple.screensaver askForPassword -int 1
defaults write com.apple.screensaver askForPasswordDelay -float 300.0

# Set screen saver to Drift (blue) with visible clock
defaults -currentHost write com.apple.screensaver modulePath -string "/System/Library/Screen Savers/Drift.saver"
defaults -currentHost write com.apple.screensaver moduleName -string "Drift"
defaults -currentHost write com.apple.screensaver moduleDict -dict moduleName "Drift" path "/System/Library/Screen Savers/Drift.saver" type 0
defaults -currentHost write com.apple.ScreenSaver.Drift ColorScheme -string "blues"
defaults -currentHost write com.apple.screensaver showClock -bool true

# Show the full URL in the address bar (note: this still hides the scheme)
defaults write com.apple.Safari ShowFullURLInSmartSearchField -bool true

# Remove useless icons from Safari’s bookmarks bar
defaults write com.apple.Safari ProxiesInBookmarksBar "()"

# Enable the Develop menu and the Web Inspector in Safari
defaults write com.apple.Safari IncludeDevelopMenu -bool true
defaults write com.apple.Safari WebKitDeveloperExtrasEnabledPreferenceKey -bool true
defaults write com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2DeveloperExtrasEnabled -bool true

# Add a context menu item for showing the Web Inspector in web views
defaults write NSGlobalDomain WebKitDeveloperExtras -bool true

# Block pop-up windows
defaults write com.apple.Safari WebKitJavaScriptCanOpenWindowsAutomatically -bool false
defaults write com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2JavaScriptCanOpenWindowsAutomatically -bool false

# Enable “Do Not Track”
defaults write com.apple.Safari SendDoNotTrackHTTPHeader -bool true

# Update extensions automatically
defaults write com.apple.Safari InstallExtensionUpdatesAutomatically -bool true

# Chrome - Disable the all too sensitive backswipe on trackpads
defaults write com.google.Chrome AppleEnableSwipeNavigateWithScrolls -bool false
defaults write com.google.Chrome.canary AppleEnableSwipeNavigateWithScrolls -bool false

# Disable shadow in screenshots
defaults write com.apple.screencapture disable-shadow -bool true

# Remove font smoothing
# https://www.fontsmoothingadjuster.com/
# https://tonsky.me/blog/monitors/ for setting integer scaling
defaults -currentHost write -g AppleFontSmoothing -int 0

# Disable Dashboard
defaults write com.apple.dashboard mcx-disabled -bool true

# Set the icon size of Dock items to biggest
# defaults write com.apple.dock tilesize -int 128

# Automatically hide and show the Dock
defaults write com.apple.dock autohide -bool true

# Eliminate Dock autohide-delay
# https://swissmacuser.ch/show-macos-dock-instantly-without-delay/
# For Apple Silicon:
defaults write com.apple.dock autohide-delay -float 0 && defaults write com.apple.dock autohide-time-modifier -float 0.4
# For Intel:
# defaults write com.apple.dock autohide-delay -float 0

# Turn off Dock magnification
defaults write com.apple.dock magnification -bool false

# Don’t show recent applications in Dock
defaults write com.apple.dock show-recents -bool false

# Allow slow-motion minimize effects when holding down shift (relic from old OS X :D)
defaults write com.apple.dock slow-motion-allowed -bool true

# Tighten up the graphics on level three... er... the menu bar
defaults -currentHost write -globalDomain NSStatusItemSpacing -int 6
defaults -currentHost write -globalDomain NSStatusItemSelectionPadding -int 3

# Move windows with ⌘-⌃-click anywhere in them
defaults write -g NSWindowShouldDragOnGesture -bool true

# Hot corner, bottom-right: Start screen saver
defaults write com.apple.dock wvous-br-corner -int 5
defaults write com.apple.dock wvous-br-modifier -int 0

# Don't rearrange spaces based on my random ⌘-tabbing around
defaults write com.apple.dock mru-spaces -bool false

# Add the keyboard shortcut ⌘ + Enter to send an email in Mail.app
defaults write com.apple.mail NSUserKeyEquivalents -dict-add "Send" "@\U21a9"

# Turn off smart links in Mail.app
defaults write com.apple.mail AddLinkPreviews false

# Enable the automatic update check
defaults write com.apple.SoftwareUpdate AutomaticCheckEnabled -bool true

# Check for software updates daily, not just once per week
defaults write com.apple.SoftwareUpdate ScheduleFrequency -int 1

# Download newly available updates in background
defaults write com.apple.SoftwareUpdate AutomaticDownload -int 1

# Do not automatically update apps
defaults write com.apple.commerce AutoUpdate -bool false

# Install System data files & security updates
defaults write com.apple.SoftwareUpdate CriticalUpdateInstall -int 1

# Set archive utility to not open a new window when it extracts things
defaults write com.apple.archiveutility dearchive-reveal-after -int 0

# Have Xcode remember which project I had open last
defaults write com.apple.dt.Xcode NSQuitAlwaysKeepsWindows -bool true

# UGH ads in Xcode? The very name of this setting should be a source of shame to someone at Apple
defaults write com.apple.dt.Xcode XcodeCloudUpsellPromptEnabled -bool false

# turn off those stupid icon images in the menus that showed up in Tahoe
defaults write -g NSMenuEnableActionImages -bool false

## set up Dock

# move to bottom
defaults write com.apple.dock orientation bottom

# NB: System apps require "/System/Applications/$app.app";
# also includes some manually installed apps;
# remember to update this list when getting a new machine
dockutil --remove all --no-restart
declare -a dockList=(\
  /System/Library/CoreServices/Finder.app \
  /Applications/Setapp/Path\ Finder.app \
  /Applications/DEVONthink.app \
  /System/Applications/System\ Settings.app \
  /System/Applications/Passwords.app \
  /System/Applications/iPhone\ Mirroring.app \
  /Applications/Setapp/ChronoSync\ Express.app \
  /Applications/Hazel.app \
  /Applications/Setapp/HoudahSpot.app \
  /Applications/Pastebot.app \
  /Applications/Setapp/Session.app \
  /Applications/Tailscale.app \
  /Applications/Anki.app \
  /System/Applications/Messages.app \
  /System/Applications/FaceTime.app \
  /Applications/WhatsApp.app \
  /System/Applications/Music.app \
  /Applications/Spotify.app \
  /System/Applications/Photos.app \
  /Applications/Fantastical.app \
  /Applications/Cardhop.app \
  /Applications/CARROT.app \
  /Applications/Firefox\ Developer\ Edition.app \
  /Applications/Safari.app \
  /Applications/Mimestream.app \
  /Applications/Microsoft\ Outlook.app \
  /Applications/Setapp/News\ Explorer.app \
  /Applications/Discord.app \
  /Applications/PDF\ Expert.app \
  /Applications/Setapp/TaskPaper.app \
  /Applications/Scrivener.app \
  /Applications/Drafts.app \
  /Applications/Setapp/Marked.app \
  /Applications/BBEdit.app \
  /Applications/Microsoft\ Word.app \
  /System/Applications/Notes.app \
  /Applications/Obsidian.app \
  /Applications/Tower.app \
  /System/Applications/Utilities/Terminal.app \
  /Applications/RStudio.app \
  /Applications/Claude.app \
  /Applications/PCalc.app \
  /Applications/Carbon\ Copy\ Cloner.app \
  /Applications/Setapp.app \
  /System/Applications/App\ Store.app \
  /Applications/Updatest.app \
)
for app in "${dockList[@]}"; do
  dockutil --add "$app" --no-restart
done
dockutil --add "~/Downloads" --section others --view grid --display stack --no-restart

# Make iCloud Drive documents somewhat findable from the command line
ln -s $HOME/Library/Mobile\ Documents/com~apple~CloudDocs $HOME/iCloudDocs

# killall complains if there's no instances running, so ignore it
#   (and don't error)
killall cfprefsd 2> /dev/null || true
killall SystemUIServer 2> /dev/null || true
killall Finder 2> /dev/null || true
killall Dock 2> /dev/null || true
killall Mail 2> /dev/null || true
killall Safari 2> /dev/null || true
killall Google\ Chrome 2> /dev/null || true

timerData "POST-GUI"



timerData "DONE"

cd ~
echo
echo
echo "And that's it! You're good to go, but restarting might be wise."

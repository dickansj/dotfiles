## This should probably hook into fish_user_paths, but how that slots into the
##  ordering of the full path seemed a little mysterious and this is "ain't broke"
##  territory.

## Because of how path additions work, this file is in reverse order of importance

set --local -a myPath

## Various paths to add if certain things are installed
set -a addIfExists
# Poetry (and maybe other things?)
set -p addIfExists $HOME/.local/bin
# `cargo install`'s own output dir - NOT where Homebrew's rustup keg puts
#   cargo/rustc themselves (those are $HBBASE/opt/rustup/bin below), just
#   where things *built by* cargo (e.g. pay-respects) land
set -p addIfExists $HOME/.cargo/bin
# itch.io
set -p addIfExists $HOME/Library/Application\ Support/itch/bin
# Postgres using the app
set -p addIfExists /Applications/Postgres.app/Contents/Versions/latest/bin/

for maybePath in $addIfExists
  if test -d $maybePath
    set -p myPath $maybePath
  end
end

# Go
if test -f /usr/local/bin/go; or test -f /opt/homebrew/bin/go;
  set -x GOPATH "$HOME/go"
  set -p myPath "$GOPATH/bin"
end

## Installed stuff (mostly from Homebrew)
set -a myPath /opt/homebrew/opt/imagemagick-full/bin
set -a myPath /opt/homebrew/opt/ffmpeg-full/bin
set -a myPath /opt/homebrew/opt/curl/bin
set -a myPath /opt/homebrew/opt/ruby/bin
set -a myPath /opt/homebrew/opt/rustup/bin
set -a myPath /opt/homebrew/opt/sqlite/bin
set -a myPath /opt/homebrew/opt/trash/bin
set -a myPath /opt/homebrew/opt/mozjpeg/bin
set -a myPath /opt/homebrew/bin
set -a myPath /opt/homebrew/sbin
set -a myPath /usr/local/bin
set -a myPath /usr/local/sbin
set PATH $myPath $PATH
set -e myPath
set -a myPath

# this *should* be a simple `python = python3` kind of alias,
#   but some tooling gets confused when it can't find Python this way,
#   and I don't care enough to fix the tooling more smartly
# Homebrew recommends something different
#   (https://docs.brew.sh/Homebrew-and-Python#python-3)
#   but that means upgrades are broken until shell restart
set PATH /opt/homebrew/opt/python/libexec/bin $PATH

## Any custom programs come first
set PATH $HOME/bin $HOME/local/bin $PATH

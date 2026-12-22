
alias ls="eza -F --icons --no-quotes"
alias ll="eza -lh -F --icons --no-quotes --git"
alias llm="eza -lh -F --icons --no-quotes --git --sort=modified --reverse"
alias la="eza -a -F --icons --no-quotes"
alias lla="eza -lha -F --icons --no-quotes --git"

alias mkdir="mkdir -p"
# alias vim="nvim" # nvim starup is slow and I'm not really using the fanciness

# (-R origin: in a fork with an `upstream` remote, gh can pick upstream's runs)
alias ghwatch='gh run watch -R (git remote get-url origin) --exit-status (gh run list -R (git remote get-url origin) -L 1 --json databaseId --jq ".[].databaseId")'

alias ..='cd ../'             # Go up 1 dir level
alias ...='cd ../../'         # Go up 2 dir levels
alias .3='cd ../../../'       # Go up 3 dir levels

# platform-specific aliases
switch (uname)
  case Darwin
    function c;if test (count $argv) -eq 0;code .;else;code $argv;end;end
    function o;if test (count $argv) -eq 0;open .;else;open $argv;end;end
    alias edot="code ~/.dotfiles"

    function oapp;open -a $argv;end
    complete -c oapp -a (basename -s .app /Applications{,/Utilities}/*.app|awk '{printf "\"%s\" ", $0 }')

    alias clear="printf '\33c\e[3J'"

    # trash silently accepts rm's flags, so this is a safe drop-in;
    #   note trash -s means "securely empty the whole trash", not
    #   rm's -s (there is no rm -s) or the old Apple trash's -s
    #   (stop on error) - different tool, different meaning
    alias rm=trash
end


#!/bin/bash

link_file () {
  # modified from https://github.com/holman/dotfiles/blob/master/script/bootstrap
  
  local src=$1 dst=$2

  local overwrite= backup= skip=
  local action=

  if [ -f "$dst" -o -d "$dst" -o -L "$dst" ]; then
    if [ "$overwrite_all" == "false" ] && [ "$backup_all" == "false" ] && [ "$skip_all" == "false" ]; then
      local currentSrc="$(readlink "$dst")"
      # -ef: also ours if it reaches the same file by another path
      #   (e.g. through ~/Projects/dotfiles)
      if [ "$currentSrc" == "$src" ] || [ "$dst" -ef "$src" ]; then
        skip=true;
      else
        echo "File already exists: $dst ($(basename "$src")), what do you want to do?"
        # ask until there's a real answer: falling through with none would
        #   put the link *inside* an existing directory. No input to read
        #   (not interactive) means skip.
        while [[ $action != [oObBsS] ]]; do
          echo "  [s]kip, [S]kip all, [o]verwrite, [O]verwrite all, [b]ackup, [B]ackup all?"
          read -r -n 1 action || action=s
          echo
        done

        case "$action" in
          o )
            overwrite=true;;
          O )
            overwrite_all=true;;
          b )
            backup=true;;
          B )
            backup_all=true;;
          s )
            skip=true;;
          S )
            skip_all=true;;
          * )
            ;;
        esac
      fi
    fi

    overwrite=${overwrite:-$overwrite_all}
    backup=${backup:-$backup_all}
    skip=${skip:-$skip_all}

    if [ "$overwrite" == "true" ]
    then
      rm -rf "$dst"
      echo "removed $dst"
    fi

    if [ "$backup" == "true" ]
    then
      mv "$dst" "${dst}.bak"
      echo "moved $dst to ${dst}.bak"
    fi

    if [ "$skip" == "true" ]
    then
      echo "skipped $src"
    fi
  fi

  if [ "$skip" != "true" ]  # "false" or empty
  then
    ln -s "$1" "$2" && echo "linked $1 to $2"
  fi
}

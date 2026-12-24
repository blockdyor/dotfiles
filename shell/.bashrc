# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap

[ ! -r "$HOME/.config/shell/path.sh" ] || . "$HOME/.config/shell/path.sh"

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# Use the synced workspace for plain launches, leaving CLI arguments untouched.
codex() {
  if (( $# == 0 )) && [[ -d "$HOME/syncthing/ai/codex" ]]; then
    set -- -C "$HOME/syncthing/ai/codex"
  fi
  command codex "$@"
}

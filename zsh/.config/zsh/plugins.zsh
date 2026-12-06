source "$ZSH_CONFIG/vendor/git-prompt.zsh"

# First existing file wins: Homebrew, then apt, then the clone under ~/.zsh-plugins.
_plugin() {
  local f
  for f in ${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/opt/$1/share/$1/$1.zsh} \
    /usr/share/$1/$1.zsh "$HOME/.zsh-plugins/$1/$1.zsh"; do
    [[ -f $f ]] && { source "$f"; return; }
  done
}

_plugin zsh-autosuggestions
_plugin zsh-history-substring-search
if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi

# Must load last: it only wraps widgets that exist when it is sourced.
_plugin zsh-syntax-highlighting
unfunction _plugin

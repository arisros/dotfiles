fpath=("$ZSH_CONFIG/completions" $fpath)

autoload -Uz compinit
_zcompdump=("$ZSH_CACHE_DIR"/zcompdump(N.mh-20))
if (( $#_zcompdump )) && [[ $_zcompdump -nt $ZSH_CONFIG/completions ]]; then
  compinit -C -d "$ZSH_CACHE_DIR/zcompdump"
else
  compinit -d "$ZSH_CACHE_DIR/zcompdump" && touch "$ZSH_CACHE_DIR/zcompdump"
fi
unset _zcompdump

[[ -f $HOME/.dart-cli-completion/zsh-config.zsh ]] && source "$HOME/.dart-cli-completion/zsh-config.zsh"

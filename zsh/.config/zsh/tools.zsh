# mise goes after path.zsh so its node, java and go win.
# Not cached: its output embeds the current PATH literally, so a cache would freeze it.
(( $+commands[mise] )) && eval "$(mise activate zsh)"
(( $+commands[wt] )) && _cached_eval wt "$commands[wt]" config shell init zsh
(( $+commands[thefuck] )) && _cached_eval thefuck "$commands[thefuck]" --alias

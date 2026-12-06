# mise goes after path.zsh so its node, java and go win.
(( $+commands[mise] )) && _cached_eval mise "$commands[mise]" activate zsh
(( $+commands[wt] )) && _cached_eval wt "$commands[wt]" config shell init zsh

HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000

setopt APPEND_HISTORY INC_APPEND_HISTORY HIST_FCNTL_LOCK HIST_VERIFY
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_SAVE_NO_DUPS HIST_EXPIRE_DUPS_FIRST HIST_REDUCE_BLANKS
setopt NO_NOMATCH

set -o vi
# vi-backward-delete-char stops at column 0, so a pasted multi-line command could never be joined back.
bindkey -M viins '^?' backward-delete-char
bindkey -M viins '^H' backward-delete-char

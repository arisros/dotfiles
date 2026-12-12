alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'

alias ls='ls --color=auto'
alias ll='ls -lh'
alias la='ls -lha'

alias gblpres="cd ~/ubl/gostudentubl"
alias blpres="gblpres && export \$(grep -v '^#' .env | xargs -0) && go run -trimpath cmd/gostudentubl/main.go"

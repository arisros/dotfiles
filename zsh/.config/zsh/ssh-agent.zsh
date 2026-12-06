# tmux panes keep the socket path they started with, so a forwarded agent goes through a fixed link.
_agent_sock="$HOME/.ssh/agent.sock"
if [[ -n $SSH_CONNECTION ]]; then
  [[ -S $SSH_AUTH_SOCK && $SSH_AUTH_SOCK != "$_agent_sock" ]] && ln -sfn "$SSH_AUTH_SOCK" "$_agent_sock"
  [[ -S $_agent_sock ]] && export SSH_AUTH_SOCK=$_agent_sock
fi
[[ -S $SSH_AUTH_SOCK ]] || eval "$(ssh-agent -s)" >/dev/null
unset _agent_sock

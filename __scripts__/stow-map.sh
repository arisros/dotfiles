# shellcheck shell=bash
# Sourced by install.sh and dots-sync.sh; expects OS (darwin|linux) to be set.

config_dirs=(
  "$HOME/.config/alacritty"
  "$HOME/.config/nvim"
  "$HOME/.config/tmux"
  "$HOME/.claude"
  "$HOME/.config/ghostty"
  "$HOME/.config/opencode"
  "$HOME/.ssh"
  "$HOME/.config/mise"
  "$HOME/.config/nix"
  "$HOME/.config/yazi"
  "$HOME/.config/htop"
  "$HOME/.config/oxker"
  "$HOME/.config/television"
  "$HOME/.config/zsh"
  "$HOME/.local/bin"
)

stow_pairs=(
  "$HOME/.config/alacritty:alacritty"
  "$HOME/.config/nvim:nvim"
  "$HOME/.config/tmux:tmux"
  "$HOME/.claude:claude"
  "$HOME/.config/ghostty:ghostty"
  "$HOME:opencode"
  "$HOME/.ssh:ssh"
  "$HOME/.config/mise:mise"
  "$HOME/.config/yazi:yazi"
  "$HOME/.config/htop:htop"
  "$HOME/.config/oxker:oxker"
  "$HOME/.config/television:television"
  "$HOME:git"
  "$HOME:vim"
  "$HOME:zsh"
  "$HOME/.config/nix:nix"
  "$HOME:lynx"
  "$HOME/.local/bin:bin"
)

# aerospace, borders, sketchybar and hammerspoon are macOS desktop tooling; creating
# and stowing them on Linux leaves dead config nothing will ever read.
if [ "$OS" = "darwin" ]; then
  config_dirs+=(
    "$HOME/.config/aerospace"
    "$HOME/.config/borders"
    "$HOME/.config/sketchybar"
    "$HOME/.hammerspoon"
  )
  stow_pairs+=(
    "$HOME/.config/aerospace:aerospace"
    "$HOME/.config/borders:borders"
    "$HOME/.config/sketchybar:sketchybar"
    "$HOME/.hammerspoon:hammerspoon"
  )
fi

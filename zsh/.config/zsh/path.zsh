for _brew in /opt/homebrew/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  [[ -x $_brew ]] && { _cached_eval brew "$_brew" shellenv; break; }
done
unset _brew

[[ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]] &&
  source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh

path=(
  "$HOME/.antigravity/antigravity/bin"
  "$PHPVM_DIR/bin"
  "$HOME/bin"
  "$HOME/.composer/vendor/bin"
  "$HOME/.local/bin"
  "$HOME/.pub-cache/bin"
  /opt/homebrew/sbin
  /opt/homebrew/bin
  ${ANDROID_HOME:+$ANDROID_HOME/emulator}
  ${ANDROID_HOME:+$ANDROID_HOME/platform-tools}
  ${ANDROID_HOME:+$ANDROID_HOME/cmdline-tools/latest/bin}
  "$FVM_HOME/default/bin"
  /usr/local/bin
  "$HOME/.bun/bin"
  "${GOPATH:-$HOME/go}/bin"
  "$HOME/.dotnet/tools"
  $path
)

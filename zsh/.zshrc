typeset -U path PATH

_IS_MACOS=false
_IS_LINUX=false
if [[ "$OSTYPE" == darwin* ]]; then
  _IS_MACOS=true
elif [[ "$OSTYPE" == linux* ]]; then
  _IS_LINUX=true
fi

ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
[[ -d $ZSH_CACHE_DIR ]] || mkdir -p "$ZSH_CACHE_DIR"

# Caches an init script until its binary changes, avoiding a subprocess per shell.
_cached_eval() {
  local cache="$ZSH_CACHE_DIR/$1.zsh" bin=$2 tmp
  shift 2
  if [[ ! -s $cache || $bin -nt $cache ]]; then
    tmp="$cache.$$"
    "$bin" "$@" >| "$tmp" 2>/dev/null && mv -f "$tmp" "$cache" || { rm -f "$tmp"; return 1; }
  fi
  source "$cache"
}

if $_IS_MACOS; then
  export CONFIG_DIR="$HOME/.config/sketchybar"
  export ITEM_DIR="$CONFIG_DIR/items"
  export CGO_CFLAGS="-I/opt/homebrew/include"
  export CGO_LDFLAGS="-L/opt/homebrew/lib"
  export PATH="/opt/homebrew/opt/libxslt/bin:$PATH"
  export LDFLAGS="-L/opt/homebrew/opt/libxslt/lib"
  export CPPFLAGS="-I/opt/homebrew/opt/libxslt/include"
  export DYLD_LIBRARY_PATH="/opt/homebrew/lib:$DYLD_LIBRARY_PATH"
  export PATH="/opt/homebrew/bin:$PATH"
  export PKG_CONFIG_PATH="/opt/homebrew/lib/pkgconfig"
fi
export GOTOOLCHAIN=local
export PATH="$HOME/.dotnet/tools:$PATH"

export QMK_HOME="$HOME/qmk_firmware"

for _brew in /opt/homebrew/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  [[ -x $_brew ]] && { _cached_eval brew "$_brew" shellenv; break; }
done
unset _brew

export PATH="${GOPATH:-$HOME/go}/bin:$PATH"
export NODE_OPTIONS="--max-old-space-size=8096"

# git-prompt
[ -f "$HOME/git-prompt.zsh" ] && source "$HOME/git-prompt.zsh"
# autosuggestions
if [ -n "${HOMEBREW_PREFIX:-}" ] && [ -f "$HOMEBREW_PREFIX/opt/zsh-autosuggestions/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$HOMEBREW_PREFIX/opt/zsh-autosuggestions/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
elif [ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]; then
  source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
set -o vi

# In vi mode Backspace is vi-backward-delete-char, which is documented as
# deleting "without changing lines": once the cursor reaches column 0 it stops,
# so a pasted multi-line command can never be joined back into one line. The
# emacs widgets delete across the line break, which is what we want here.
bindkey -M viins '^?' backward-delete-char   # Backspace
bindkey -M viins '^H' backward-delete-char   # Ctrl-H, Backspace on some terminals

# Don't store redundant commands (like `ls` or `cd`)
# History Size (Balanced for Performance)
HISTSIZE=50000            # Commands stored in memory
SAVEHIST=50000            # Commands saved to file
HISTFILE=~/.zsh_history   # Location of the history file

# History Behavior Optimizations
setopt HIST_IGNORE_DUPS         # Ignore duplicate commands
setopt HIST_IGNORE_ALL_DUPS      # Remove older duplicates, keep latest
setopt HIST_REDUCE_BLANKS        # Trim unnecessary spaces before saving
setopt HIST_EXPIRE_DUPS_FIRST    # Remove oldest duplicate first when trimming
setopt HIST_SAVE_NO_DUPS         # Don't save duplicate commands in history
setopt NO_NOMATCH                # Keep unmatched globs literal (enables ?? command)

# History Performance Tweaks
setopt APPEND_HISTORY            # Append commands to history file, not overwrite
setopt INC_APPEND_HISTORY         # Write new commands immediately (no full reload)
setopt HIST_FCNTL_LOCK            # Prevent corruption when multiple shells write
setopt HIST_VERIFY                # Show command before running on history expansion

# history-substring-search
# apt doesn't package this (see __scripts__/install_zsh_plugins.sh), so on
# Debian it's vendored under ~/.zsh-plugins instead.
if [ -n "${HOMEBREW_PREFIX:-}" ] && [ -f "$HOMEBREW_PREFIX/opt/zsh-history-substring-search/share/zsh-history-substring-search/zsh-history-substring-search.zsh" ]; then
  source "$HOMEBREW_PREFIX/opt/zsh-history-substring-search/share/zsh-history-substring-search/zsh-history-substring-search.zsh"
elif [ -f /usr/share/zsh-history-substring-search/zsh-history-substring-search.zsh ]; then
  source /usr/share/zsh-history-substring-search/zsh-history-substring-search.zsh
elif [ -f "$HOME/.zsh-plugins/zsh-history-substring-search/zsh-history-substring-search.zsh" ]; then
  source "$HOME/.zsh-plugins/zsh-history-substring-search/zsh-history-substring-search.zsh"
fi

if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi

# syntax-highlighting must load last: it wraps every ZLE widget that exists
# at source time, so anything registered after it (like the substring-search
# widgets above) never gets wrapped and zsh warns "unhandled ZLE widget".
if [ -n "${HOMEBREW_PREFIX:-}" ] && [ -f "$HOMEBREW_PREFIX/opt/zsh-syntax-highlighting/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$HOMEBREW_PREFIX/opt/zsh-syntax-highlighting/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
elif [ -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi

autoload -Uz compinit
_zcompdump=($ZSH_CACHE_DIR/zcompdump(N.mh-20))
if (( $#_zcompdump )); then
  compinit -C -d "$ZSH_CACHE_DIR/zcompdump"
else
  compinit -d "$ZSH_CACHE_DIR/zcompdump" && touch "$ZSH_CACHE_DIR/zcompdump"
fi
unset _zcompdump

export PATH="$HOME/.bun/bin:$PATH"

# Over SSH, use the forwarded agent through a fixed symlink: tmux panes keep the
# socket path they started with, and the raw one dies with that connection.
# Keys are never added here; AddKeysToAgent in ssh/config loads them on use.
_agent_sock="$HOME/.ssh/agent.sock"
if [ -n "$SSH_CONNECTION" ]; then
    if [ -S "$SSH_AUTH_SOCK" ] && [ "$SSH_AUTH_SOCK" != "$_agent_sock" ]; then
        ln -sfn "$SSH_AUTH_SOCK" "$_agent_sock"
    fi
    [ -S "$_agent_sock" ] && export SSH_AUTH_SOCK="$_agent_sock"
fi
if [ ! -S "$SSH_AUTH_SOCK" ]; then
    eval "$(ssh-agent -s)" >/dev/null
fi
unset _agent_sock

# [usr/local/bin]
export PATH="/usr/local/bin:$PATH"
export PKG_CONFIG_PATH=$PKG_CONFIG_PATH:/usr/local/lib/pkgconfig:/usr/local/share/pkgconfig
export CGO_CFLAGS_ALLOW="-I"

export FVM_HOME="$HOME/fvm"
export PATH="$FVM_HOME/default/bin:$PATH"

if [ -d "$HOME/Library/Android/sdk" ]; then
  export ANDROID_HOME="$HOME/Library/Android/sdk"
elif [ -d "$HOME/Android/Sdk" ]; then
  export ANDROID_HOME="$HOME/Android/Sdk"
fi
if [ -n "${ANDROID_HOME:-}" ]; then
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
  export PATH="$ANDROID_HOME/platform-tools:$PATH"
  export PATH="$ANDROID_HOME/emulator:$PATH"
fi
if $_IS_MACOS; then
  export PATH="/opt/homebrew/bin:$PATH"
  export PATH="/opt/homebrew/sbin:$PATH"
fi
export PATH="$HOME/.pub-cache/bin:$PATH"
export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/.composer/vendor/bin:$PATH"
export PATH="$HOME/bin:$PATH"

# mise owns node and java, and goes last so its shims win over anything above.
# Not cached: its output embeds the current PATH literally, so a cache would freeze it.
(( $+commands[mise] )) && eval "$(mise activate zsh)"
## [dart][Completion]
## Completion scripts setup. Remove the following line to uninstall
[[ -f "$HOME/.dart-cli-completion/zsh-config.zsh" ]] && . "$HOME/.dart-cli-completion/zsh-config.zsh" || true
## [/Completion]


# [ZSH] config_restart_aliases
[ -f "$HOME/.config_restart_aliases" ] && source "$HOME/.config_restart_aliases"
# [ZSH] fs_aliases
[ -f "$HOME/.fs_aliases" ] && source "$HOME/.fs_aliases"
# [ZSH] functions
[ -f "$HOME/.functions" ] && source "$HOME/.functions"
# [ZSH] git_aliases
[ -f "$HOME/.git_aliases" ] && source "$HOME/.git_aliases"
# [ZSH] docker_aliases
[ -f "$HOME/.docker_aliases" ] && source "$HOME/.docker_aliases"
# [ZSH] runpod_aliases
[ -f "$HOME/.runpod_aliases" ] && source "$HOME/.runpod_aliases"

# [ZSH] db_aliases - rainfrog helpers (rf, rfdb, rfenv, rfurl) + rabbitmq (rmq, qp)
[ -f "$HOME/.db_aliases" ] && source "$HOME/.db_aliases"

# [ZSH] gpg - pinentry-curses needs this to find the terminal, without it
# every decrypt fails with "No such file or directory". $TTY not $(tty): no
# subprocess, and it stays empty when detached instead of "not a tty".
export GPG_TTY=$TTY

# [ZSH] sandi - pass wrapper with sync helpers (sandi sync, sandi st, sandi env)
[ -f "$HOME/.sandi_aliases" ] && source "$HOME/.sandi_aliases"

# rainfrog keeps config and state under XDG paths instead of ~/Library/Application Support
export RAINFROG_CONFIG="$HOME/.config/rainfrog"
export RAINFROG_DATA="$HOME/.local/share/rainfrog"
export RAINFROG_FAVORITES="$HOME/.local/share/rainfrog/favorites"
# --- Local modules -----------------------------------------------------------
# Anything dropped into this directory is sourced if it is there, and nothing
# in this repo depends on it. Machine-specific setup - identities, host lists,
# per-employer tooling - lives there instead of being committed here, so this
# repo stays identical on every machine and the modules can be detached by
# deleting one directory.
DOTFILES_MODULES="${DOTFILES_MODULES:-$HOME/.config/dotfiles/modules}"
if [ -d "$DOTFILES_MODULES" ]; then
  for _module in "$DOTFILES_MODULES"/*.zsh(N); do
    source "$_module"
  done
  unset _module
fi


# [ZSH] arduino
[ -f "$HOME/.arduino-cli-completion" ] && source "$HOME/.arduino-cli-completion"

if [ -e "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh" ]; then
  . "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"
fi

## [secrets]
# Deliberately not sourcing a plaintext ~/.secrets any more. Secrets are
# resolved from the store into the one process that needs them; see
# `sandi env` in .sandi_aliases.




if $_IS_MACOS; then
  export CATALINA_HOME="/opt/homebrew/opt/tomcat/libexec"
fi

export PHPVM_DIR="$HOME/.phpvm"
export PATH="$PHPVM_DIR/bin:$PATH"




# Added by Antigravity
export PATH="$HOME/.antigravity/antigravity/bin:$PATH"

(( $+commands[wt] )) && _cached_eval wt "$commands[wt]" config shell init zsh

path=(${^path}(N-/))

# ArkButton flasher
flash() { ~/keyboard-project/firmware/flash "$@"; }
kbstatus() { ~/keyboard-project/firmware/kbstatus; }

# --- Sleep control ------------------------------------------------------------
# pmset/osascript/ioreg are macOS-only, so these are defined there alone —
# on Linux the names simply do not exist rather than failing when called.
if $_IS_MACOS; then
  # Keep the machine awake while something long runs, and put it back afterwards.
  # `disablesleep` also suppresses macOS emergency sleep, so both entry points
  # refuse to run below 20% battery without an explicit confirmation.
  lock() {
    local batt_pct reply
    batt_pct=$(pmset -g batt | grep -Eo '[0-9]+%' | head -1 | tr -d '%')

    if [[ -n "$batt_pct" && "$batt_pct" -lt 20 ]]; then
      echo "⚠️  Battery at ${batt_pct}%. disablesleep also holds off emergency sleep — risk of a hard shutdown if it runs out."
      read "reply?Continue anyway? (yes/N): "
      if [[ "${reply:l}" != "yes" ]]; then
        echo "❌ Cancelled."
        return 1
      fi
    fi

    echo "🔒 Lid-close sleep disabled — safe to close the lid while something runs."
    sudo pmset -a disablesleep 1
    osascript -e 'tell application "System Events" to keystroke "q" using {control down, command down}'
  }

  hard() {
    local batt_pct reply
    batt_pct=$(pmset -g batt | grep -Eo '[0-9]+%' | head -1 | tr -d '%')

    if [[ -n "$batt_pct" && "$batt_pct" -lt 20 ]]; then
      echo "⚠️  Battery at ${batt_pct}%. Hard mode also disables display/disk sleep and standby — risk of a hard shutdown without a charger."
      read "reply?Continue anyway? (yes/N): "
      if [[ "${reply:l}" != "yes" ]]; then
        echo "❌ Cancelled."
        return 1
      fi
    fi

    echo "🔥 Hard mode: display, disk and system sleep off on every power source. The screen is NOT locked."
    sudo pmset -a disablesleep 1 sleep 0 displaysleep 0 disksleep 0 standby 0
  }

  normal() {
    echo "💤 Restoring normal sleep behaviour..."
    sudo pmset -a disablesleep 0 sleep 1 displaysleep 2 disksleep 10 standby 1
    pkill -x caffeinate 2>/dev/null
    if ioreg -r -k AppleClamshellState -d 4 | grep -q '"AppleClamshellState" = Yes'; then
      echo "Lid is closed but the system is still awake — sleeping now."
      pmset sleepnow
    fi
    echo "✅ Normal sleep behaviour restored."
  }
fi

# The Claude Code PreToolUse hook routes bash commands through rtk unless this
# file exists, so the toggle is the file, not a setting.
rtk-status() { [ -f ~/.rtk_disabled ] && echo "rtk: off" || echo "rtk: on"; }
rtk-on()     { rm -f ~/.rtk_disabled; rtk-status }
rtk-off()    { : > ~/.rtk_disabled; rtk-status }
rtk-toggle() { [ -f ~/.rtk_disabled ] && rtk-on || rtk-off; }

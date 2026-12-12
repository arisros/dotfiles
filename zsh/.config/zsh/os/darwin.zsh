export CONFIG_DIR="$HOME/.config/sketchybar"
export ITEM_DIR="$CONFIG_DIR/items"
export CATALINA_HOME="/opt/homebrew/opt/tomcat/libexec"

export CGO_CFLAGS="-I/opt/homebrew/include"
export CGO_LDFLAGS="-L/opt/homebrew/lib"
export LDFLAGS="-L/opt/homebrew/opt/libxslt/lib"
export CPPFLAGS="-I/opt/homebrew/opt/libxslt/include"
export DYLD_LIBRARY_PATH="/opt/homebrew/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
export PKG_CONFIG_PATH="/opt/homebrew/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
path+=(/opt/homebrew/opt/libxslt/bin)

# disablesleep also holds off emergency sleep, so a low battery asks first.
_sleep_battery_ok() {
  local pct reply
  pct=$(pmset -g batt | grep -Eo '[0-9]+%' | head -1 | tr -d '%')
  [[ -z $pct || $pct -ge 20 ]] && return 0
  echo "⚠️  Battery at ${pct}%. $1, so it may shut down hard when the battery runs out."
  read "reply?Continue anyway? (yes/N): "
  [[ ${reply:l} == yes ]] || { echo "❌ Cancelled."; return 1; }
}

lock() {
  _sleep_battery_ok "Emergency sleep is held off" || return 1
  echo "🔒 Lid-close sleep disabled: safe to close the lid while something runs."
  sudo pmset -a disablesleep 1
  osascript -e 'tell application "System Events" to keystroke "q" using {control down, command down}'
}

hard() {
  _sleep_battery_ok "Display, disk and standby sleep are off too" || return 1
  echo "🔥 Hard mode: display, disk and system sleep off on every power source. The screen is NOT locked."
  sudo pmset -a disablesleep 1 sleep 0 displaysleep 0 disksleep 0 standby 0
}

normal() {
  echo "💤 Restoring normal sleep behaviour..."
  sudo pmset -a disablesleep 0 sleep 1 displaysleep 2 disksleep 10 standby 1
  pkill -x caffeinate 2>/dev/null
  if ioreg -r -k AppleClamshellState -d 4 | grep -q '"AppleClamshellState" = Yes'; then
    echo "Lid is closed but the system is still awake, sleeping now."
    pmset sleepnow
  fi
  echo "✅ Normal sleep behaviour restored."
}

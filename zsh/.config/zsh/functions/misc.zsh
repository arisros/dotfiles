g() {
  lynx "https://www.google.com/search?q=$(printf '%s' "$*" | sed 's/ /+/g')"
}

# The MacBook's own keyboard: off|on|toggle|status. Karabiner holds the switch.
: "${KBD_SCRIPT:=$HOME/dotfiles/__scripts__/builtin-keyboard.sh}"
kbd() {
  [[ -x $KBD_SCRIPT ]] || { printf 'kbd: not found: %s\n' "$KBD_SCRIPT" >&2; return 1; }
  "$KBD_SCRIPT" "$@"
}

flash() { ~/keyboard-project/firmware/flash "$@"; }
kbstatus() { ~/keyboard-project/firmware/kbstatus; }

# The Claude Code hook routes Bash through rtk unless this file exists.
rtk-status() { [[ -f ~/.rtk_disabled ]] && echo "rtk: off" || echo "rtk: on"; }
rtk-on() { rm -f ~/.rtk_disabled; rtk-status; }
rtk-off() { : >~/.rtk_disabled; rtk-status; }
rtk-toggle() { [[ -f ~/.rtk_disabled ]] && rtk-on || rtk-off; }

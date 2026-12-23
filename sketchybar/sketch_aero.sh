#!/usr/bin/env bash
source "$CONFIG_DIR/helper_sketchybar.sh"

[[ -n "$FOCUSED_WORKSPACE" ]] || exit 0

# Items are pinned to a display at load, so a plugged or unplugged screen needs a rebuild
if monitors_changed; then
    sketchybar --reload
    exit 0
fi

monitor=$(get_display_for_monitor "$(aerospace list-workspaces --focused --format '%{monitor-id}')")
focus_workspace "$FOCUSED_WORKSPACE"
find_windows_in_workspace "$FOCUSED_WORKSPACE" "$monitor"

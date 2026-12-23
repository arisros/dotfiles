#!/usr/bin/env bash
# Usage: focus_workspace.sh <workspace>
# AeroSpace runs this on a workspace switch: move the highlight now, let the sync redraw the rest.
export PATH="$PATH:/opt/homebrew/bin"
# shellcheck source=sketchybar/helper_sketchybar.sh
source "${BASH_SOURCE[0]%/*}/helper_sketchybar.sh"

focused=$1
args=()
spaces=" "
[[ ! -f "$bar_state/bar-spaces" ]] || read -r spaces < "$bar_state/bar-spaces"
spaces=" $spaces "

if lookup "$spaces" "$focused"; then
    display=$REPLY
    echo "$focused $$" > "$bar_state/bar-focus"
    for space in $spaces; do
        [[ "${space#*:}" == "$display" ]] || continue
        sid=${space%%:*}
        if [[ "$sid" == "$focused" ]]; then
            args+=(--set "space.$sid" "${visible_colors[@]}")
        else
            args+=(--set "space.$sid" "${hidden_colors[@]}")
        fi
    done
fi

sketchybar "${args[@]}" --trigger aerospace_workspace_change

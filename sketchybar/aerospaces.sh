#!/bin/bash

# shellcheck source=sketchybar/helper_sketchybar.sh
source "$CONFIG_DIR/helper_sketchybar.sh"

"$HOME/dotfiles/bin/desk" map >/dev/null

sketchybar --add event aerospace_workspace_change
sketchybar --add item empty_space left --set empty_space width=20

for group in "${bar_groups[@]}"; do
    add_divider "${group%% *}"
    for sid in $(echo "$group"); do
        add_workspace "$sid"
    done
done

add_workspace_watcher
"$CONFIG_DIR/sketch_aero.sh"

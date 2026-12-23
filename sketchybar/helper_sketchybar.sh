# shellcheck shell=bash

bar_groups=("q w e r t" "a s d f g" "1 2 3 4 5")

add_workspace() {
    local sid="$1"

    sketchybar --add item "space.$sid" left \
        --set "space.$sid" \
        width=30 \
        icon.padding_right=0 \
        icon.padding_left=0 \
        label="$(tr '[:lower:]' '[:upper:]' <<< "$sid")" \
        label.width=30 \
        label.color=0xFFFFFFFF \
        label.font="IBM Plex Mono:Regular:12.0" \
        label.align="center" \
        background.color=0x00000000 \
        background.height=30 \
        icon.font="sketchybar-app-font:Regular:5.0" \
        icon.color=0xFFFFFFFF
}

add_divider() {
    local sid="$1"

    sketchybar --add item "divider.$sid" left \
        --set "divider.$sid" \
        drawing=off \
        width=20 \
        background.padding_left=10 \
        background.height=1 \
        background.padding_right=-30 \
        background.color=0xFFFFFFFF \
        background.y_offset=0 \
        background.corner_radius=0 \
        icon.padding_right=0 \
        icon.padding_left=0 \
        label.padding_left=0 \
        label.padding_right=0
}

add_workspace_watcher() {
    sketchybar --add item aerospace.watcher left \
        --set aerospace.watcher drawing=off updates=on script="$CONFIG_DIR/sketch_aero.sh" \
        --subscribe aerospace.watcher aerospace_workspace_change
}

# Sets REPLY to the value of <key> in a " key:value key:value " list.
lookup() {
    REPLY=""
    [[ "$1" == *" $2:"* ]] || return 1
    REPLY=${1#*" $2:"}
    REPLY=${REPLY%% *}
}

# Redraws every workspace, divider and window from the current AeroSpace state.
# This runs on every focus change: the queries run at once and the rest stays in bash.
sync_bar() {
    local map="${XDG_STATE_HOME:-$HOME/.local/state}/desk/sketchybar-map"
    local items displays=" " spaces=" " args=() REPLY
    exec 3< <(aerospace list-workspaces --all --format '%{workspace} %{monitor-id} %{workspace-is-visible}')
    exec 4< <({
        aerospace list-windows --all --format '%{workspace}%{tab}%{window-id}%{tab}%{app-name}' || echo '!'
    } | sort -t $'\t' -k1,1 -k2,2n)
    items=" $(sketchybar --query bar | jq -r '.items | join(" ")') "
    [[ "$items" == *" space."* ]] || return

    # Written by `desk map` on bar load.
    local sid mon display visible
    if [[ -f "$map" ]]; then
        while read -r mon display _; do displays+="$mon:$display "; done < "$map"
    fi

    while read -r sid mon visible; do
        lookup "$displays" "$mon" || REPLY=1
        spaces+="$sid:$REPLY "
        [[ "$items" == *" space.$sid "* ]] || continue
        if [[ "$visible" == true ]]; then
            args+=(--set "space.$sid" display="$REPLY" background.color=0xFFCC6766 label.color=0xFF000000)
        else
            args+=(--set "space.$sid" display="$REPLY" background.color=0xFF000000 label.color=0xFFFFFFFF)
        fi
    done <&3
    [[ "$spaces" != " " ]] || return

    # A divider only separates two groups that share a display.
    local group seen=" "
    for group in "${bar_groups[@]}"; do
        sid=${group%% *}
        lookup "$spaces" "$sid" || continue
        if [[ "$items" == *" divider.$sid "* ]]; then
            if [[ "$seen" == *" $REPLY "* ]]; then
                args+=(--set "divider.$sid" display="$REPLY" drawing=on)
            else
                args+=(--set "divider.$sid" drawing=off)
            fi
        fi
        seen+="$REPLY "
    done

    local id app anchor="" last="" live=" "
    while IFS=$'\t' read -r sid id app; do
        # The window query failed: leave the icons alone instead of removing them all.
        [[ "$sid" != '!' ]] || return
        [[ -n "$id" && "$items" == *" space.$sid "* ]] || continue
        live+="app.$id "
        [[ "$sid" == "$last" ]] || anchor="space.$sid"
        last=$sid
        lookup "$spaces" "$sid"
        if [[ "$items" != *" app.$id "* ]]; then
            args+=(--add item "app.$id" left
                --set "app.$id"
                width=30
                icon.padding_right=0
                icon.padding_left=0
                label.padding_left=0
                label.padding_right=0
                background.color=0xFF5c5c5c
                background.height=30
                icon="$("$CONFIG_DIR/icons_apps.sh" "$app")"
                icon.width=30
                icon.font="sketchybar-app-font:Regular:14.0")
        fi
        args+=(--set "app.$id" display="$REPLY" --move "app.$id" after "$anchor")
        anchor="app.$id"
    done <&4

    local item
    for item in $items; do
        [[ "$item" != app.* || "$live" == *" $item "* ]] || args+=(--remove "$item")
    done

    sketchybar "${args[@]}"
}

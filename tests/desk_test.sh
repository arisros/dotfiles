#!/usr/bin/env bash
# Usage: tests/desk_test.sh [filter]
# Runs bin/desk and the sketchybar sync against fake CLIs, so no real window or display moves.
set -u

repo=$(cd "$(dirname "$0")/.." && pwd)
desk="$repo/bin/desk"
export PATH="$repo/tests/fakes:$PATH"
export CONFIG_DIR="$repo/sketchybar"
root_tmp=$(mktemp -d)
trap 'rm -rf "$root_tmp"' EXIT
failures=0

# connect "<name>|<width>|<height>" ..., left to right. AppKit and display ids are
# deliberately in reverse, since macOS does not number them left to right either.
connect() {
  local n=$# id=0 spec name w h screens="" displays=""
  : >"$FAKE/monitors"
  for spec in "$@"; do
    id=$((id + 1))
    IFS='|' read -r name w h <<<"$spec"
    echo "$id|$name|$((n - id + 1))" >>"$FAKE/monitors"
    screens="{\"idx\":$((n - id + 1)),\"did\":$((100 + id)),\"w\":$w,\"h\":$h}${screens:+,$screens}"
    displays="$displays${displays:+,}{\"arrangement-id\":$((id % n + 1)),\"DirectDisplayID\":$((100 + id))}"
  done
  echo "[$screens]" >"$FAKE/screens.json"
  echo "[$displays]" >"$FAKE/displays.json"
}

laptop="Built-in Retina Display|1512|982"
portrait="DELL P2222H|1080|1920"
wide="DELL P2425H|1920|1080"

setup() {
  FAKE=$(mktemp -d "$root_tmp/XXXXXX")
  export FAKE XDG_STATE_HOME="$FAKE/state" TMPDIR="$FAKE"
  local ws
  for ws in 1 2 3 4 5 a d e f g q r s t w; do echo "$ws 1 false h_tiles"; done | sed 's/^1 1 false/1 1 true/' >"$FAKE/workspaces"
  echo 1 >"$FAKE/focused"
  : >"$FAKE/windows"
  : >"$FAKE/items"
  : >"$FAKE/props"
  : >"$FAKE/bar.log"
  : >"$FAKE/aerospace.log"
}

windows() { printf '%s\n' "$@" >"$FAKE/windows"; }
on() { awk -v m="$1" '$2 == m { printf "%s", $1 }' "$FAKE/workspaces"; }
root_of() { awk -v w="$1" '$1 == w { print $4 }' "$FAKE/workspaces"; }
visible() { awk '$3 == "true" { print $1 }' "$FAKE/workspaces" | sort | paste -sd ' ' -; }
prop() { grep "^$1 $2=" "$FAKE/props" | tail -1 | cut -d= -f2; }
reloads() { grep -c reload "$FAKE/bar.log"; }

eq() {
  [ "$2" = "$3" ] && return
  echo "    $1: expected '$3', got '$2'"
  bad=1
}

load_bar() {
  local group ws
  "$desk" map >/dev/null
  for group in "q w e r t" "a s d f g" "1 2 3 4 5"; do
    echo "divider.${group%% *}"
    for ws in $group; do echo "space.$ws"; done
  done >"$FAKE/items"
}
sync() { "$repo/sketchybar/sketch_aero.sh"; }
bar_items() { grep -v '^divider' "$FAKE/items" | sed 's/^space\.//' | paste -sd ' ' -; }

test_three_monitors_get_one_group_each() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  eq laptop "$(on 1)" eqrtw
  eq portrait "$(on 2)" adfgs
  eq widest "$(on 3)" 12345
}

test_home_desk_picks_the_widest_external() {
  connect "DELL 1908WFP|1440|900" "Mi 27 NFGL|2560|1440" "$laptop"
  "$desk" apply
  eq mi "$(on 2)" 12345
  eq laptop "$(on 3)" eqrtw
  eq dell "$(on 1)" adfgs
}

test_two_monitors_share_the_laptop() {
  connect "$laptop" "$wide"
  "$desk" apply
  eq external "$(on 2)" 12345
  eq laptop "$(on 1)" adefgqrstw
}

test_laptop_alone_holds_everything() {
  connect "$laptop"
  "$desk" apply
  eq laptop "$(on 1)" 12345adefgqrstw
}

test_unplugging_and_replugging_restores_the_groups() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  connect "$laptop"
  sed 's/ [23] / 1 /' "$FAKE/workspaces" >"$FAKE/w" && mv "$FAKE/w" "$FAKE/workspaces"
  "$desk" apply
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  eq portrait "$(on 2)" adfgs
  eq widest "$(on 3)" 12345
}

test_primary_is_remembered_per_set_of_monitors() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" primary p2222 >/dev/null
  "$desk" apply
  eq chosen "$(on 2)" 12345
  connect "$laptop" "$wide"
  "$desk" apply
  eq "other desk stays auto" "$(on 2)" 12345
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  eq "still chosen" "$(on 2)" 12345
  "$desk" primary auto >/dev/null
  eq "auto forgets" "$(on 3)" 12345
}

test_primary_by_id_tells_identical_monitors_apart() {
  connect "$laptop" "$wide" "$wide"
  "$desk" primary 3 >/dev/null
  eq third "$(on 3)" 12345
  "$desk" primary 2 >/dev/null
  eq second "$(on 2)" 12345
}

test_unknown_primary_changes_nothing() {
  connect "$laptop" "$wide"
  "$desk" apply
  local before
  before=$(cat "$FAKE/workspaces")
  "$desk" primary nope 2>/dev/null
  eq "exit code" "$?" 1
  eq workspaces "$(cat "$FAKE/workspaces")" "$before"
}

test_apply_keeps_focus_and_visible_workspaces() {
  connect "$laptop" "$portrait" "$wide"
  windows "2|10|Ghostty" "a|11|Chrome" "f|12|Slack" "e|13|Notes"
  "$desk" apply
  aerospace workspace e
  aerospace workspace f
  aerospace workspace 2
  "$desk" primary built-in >/dev/null
  eq visible "$(visible)" "2 e f"
  eq focused "$(cat "$FAKE/focused")" 2
}

test_apply_twice_reloads_the_bar_once() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  "$desk" apply
  eq reloads "$(reloads)" 1
}

test_portrait_gets_rows_and_landscape_columns() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome" "1|2|Ghostty" "e|3|Notes"
  "$desk" apply
  eq portrait "$(root_of a)" v_tiles
  eq "empty portrait" "$(root_of s)" v_tiles
  eq landscape "$(root_of 1)" h_tiles
  eq laptop "$(root_of e)" h_tiles
}

test_manual_layout_survives_until_the_shape_changes() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome"
  "$desk" apply
  aerospace layout --root --workspace a h_tiles
  "$desk" orient
  "$desk" orient
  eq manual "$(root_of a)" h_tiles
  aerospace move-workspace-to-monitor --workspace a 3
  "$desk" orient
  aerospace move-workspace-to-monitor --workspace a 2
  "$desk" orient
  eq "back on portrait" "$(root_of a)" v_tiles
}

test_emptied_workspace_forgets_the_manual_layout() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome"
  "$desk" apply
  aerospace layout --root --workspace a h_tiles
  "$desk" orient
  : >"$FAKE/windows"
  "$desk" orient
  eq reset "$(root_of a)" v_tiles
}

test_orient_with_aerospace_down_keeps_the_manual_layout() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome"
  "$desk" apply
  aerospace layout --root --workspace a h_tiles
  touch "$FAKE/down"
  "$desk" orient
  rm "$FAKE/down"
  "$desk" orient
  eq manual "$(root_of a)" h_tiles
}

# It runs on every focus change, so an idle run may only ask AeroSpace twice and start nothing else.
test_idle_orient_is_cheap() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome" "1|2|Ghostty"
  "$desk" apply
  : >"$FAKE/aerospace.calls"
  local tool
  mkdir "$FAKE/bin"
  for tool in awk grep jq mktemp mv tr cut osascript sketchybar; do
    printf '#!/bin/sh\necho %s >>"$FAKE/tools"\n' "$tool" >"$FAKE/bin/$tool"
  done
  chmod +x "$FAKE"/bin/*
  # The fake aerospace needs the real tools, so it answers from a recording here.
  aerospace list-workspaces --monitor all --empty >"$FAKE/empty"
  aerospace list-workspaces --all --format '%{workspace} %{monitor-id} %{workspace-root-container-layout}' >"$FAKE/all"
  printf '#!/bin/sh\necho "$1" >>"$FAKE/asked"\ncase "$*" in *--empty*) cat "$FAKE/empty" ;; *) cat "$FAKE/all" ;; esac\n' >"$FAKE/bin/aerospace"
  chmod +x "$FAKE/bin/aerospace"
  PATH="$FAKE/bin:$PATH" "$desk" orient
  eq "aerospace calls" "$(paste -sd ' ' - <"$FAKE/asked")" "list-workspaces list-workspaces"
  eq "other tools" "$(cat "$FAKE/tools" 2>/dev/null)" ""
}

test_status_lists_groups_and_primary() {
  connect "$laptop" "$wide"
  eq status "$("$desk" | tr -s ' ')" "1 Built-in Retina Display q w e r t a s d f g
2 DELL P2425H (primary) 1 2 3 4 5"
}

test_orient_keeps_accordion() {
  connect "$laptop" "$portrait" "$wide"
  windows "a|1|Chrome"
  aerospace layout --root --workspace a h_accordion
  "$desk" apply
  eq accordion "$(root_of a)" v_accordion
}

test_rotating_a_monitor_reorients_it() {
  connect "$laptop" "$wide"
  windows "1|1|Ghostty"
  "$desk" apply
  eq before "$(root_of 1)" h_tiles
  connect "$laptop" "DELL P2425H|1080|1920"
  "$desk" apply
  eq after "$(root_of 1)" v_tiles
}

test_bar_follows_the_display_ids() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  load_bar
  sync
  eq q "$(prop space.q display)" 2
  eq a "$(prop space.a display)" 3
  eq 1 "$(prop space.1 display)" 1
}

test_bar_moves_and_removes_windows() {
  connect "$laptop" "$portrait" "$wide"
  windows "g|20|Slack" "1|10|Ghostty" "1|9|Notes"
  "$desk" apply
  load_bar
  sync
  eq start "$(bar_items)" "q w e r t a s d f g app.20 1 app.9 app.10 2 3 4 5"
  windows "s|20|Slack" "1|10|Ghostty"
  sync
  eq moved "$(bar_items)" "q w e r t a s app.20 d f g 1 app.10 2 3 4 5"
}

test_bar_highlights_visible_workspaces() {
  connect "$laptop" "$wide"
  "$desk" apply
  load_bar
  aerospace workspace 2
  sync
  eq visible "$(prop space.2 background.color)" 0xFFCC6766
  eq hidden "$(prop space.1 background.color)" 0xFF000000
}

test_divider_only_between_groups_on_one_display() {
  connect "$laptop" "$portrait" "$wide"
  "$desk" apply
  load_bar
  sync
  eq "q alone" "$(prop divider.q drawing)" off
  eq "a alone" "$(prop divider.a drawing)" off
  eq "1 alone" "$(prop divider.1 drawing)" off
  connect "$laptop" "$wide"
  "$desk" apply
  load_bar
  sync
  eq "a after q" "$(prop divider.a drawing)" on
  eq "1 on its own" "$(prop divider.1 drawing)" off
}

test_sync_on_a_cleared_bar_never_calls_bare_sketchybar() {
  connect "$laptop" "$wide"
  "$desk" apply
  sync
  eq "bare calls" "$(grep -c bare "$FAKE/bar.log")" 0
}

test_sync_with_aerospace_down_keeps_the_icons() {
  connect "$laptop" "$wide"
  windows "1|10|Ghostty"
  "$desk" apply
  load_bar
  sync
  touch "$FAKE/down"
  sync
  eq icons "$(bar_items)" "q w e r t a s d f g 1 app.10 2 3 4 5"
}

test_switching_moves_the_highlight_without_asking_aerospace() {
  connect "$laptop" "$wide"
  "$desk" apply
  load_bar
  aerospace workspace q
  aerospace workspace 1
  sync
  : >"$FAKE/aerospace.calls"
  "$repo/sketchybar/focus_workspace.sh" 3
  eq target "$(prop space.3 background.color)" 0xFFCC6766
  eq "previous on that display" "$(prop space.1 background.color)" 0xFF000000
  eq "other display untouched" "$(prop space.q background.color)" 0xFFCC6766
  eq "aerospace calls" "$(cat "$FAKE/aerospace.calls")" ""
  eq "sync follows" "$(grep -c trigger "$FAKE/bar.log")" 1
}

test_switching_before_the_first_sync_still_triggers_one() {
  connect "$laptop"
  "$repo/sketchybar/focus_workspace.sh" 3
  eq triggers "$(grep -c trigger "$FAKE/bar.log")" 1
}

test_sync_overtaken_by_a_switch_draws_nothing() {
  connect "$laptop" "$wide"
  "$desk" apply
  load_bar
  sync
  : >"$FAKE/props"
  # shellcheck source=sketchybar/helper_sketchybar.sh
  source "$CONFIG_DIR/helper_sketchybar.sh"
  jq() {
    echo "3 newer" >"$bar_state/bar-focus"
    command jq "$@"
  }
  sync_bar
  unset -f jq
  eq drawn "$(cat "$FAKE/props")" ""
}

test_windows_show_the_real_app_icon_or_initials() {
  connect "$laptop" "$wide"
  windows "1|1|Kok Bref|kok_bref|/Applications/Kok Bref.app" "1|2|kok bref||" "q|3|ghostty||/usr/local/bin/ghostty" "a|4|X||"
  "$desk" apply
  load_bar
  sync
  eq "real icon" "$(prop app.1 background.image)" app.kok_bref
  eq "no text over the icon" "$(prop app.1 label)" ""
  eq "two words" "$(prop app.2 label)" KB
  eq "one word" "$(prop app.3 label)" GH
  eq "one letter" "$(prop app.4 label)" X
  eq "no image without a bundle" "$(prop app.2 background.image)" ""
  eq "display of an initials item" "$(prop app.2 display)" "$(prop space.1 display)"
}

test_window_icons_follow_their_workspace_to_another_display() {
  connect "$laptop" "$portrait" "$wide"
  windows "1|10|Google Chrome"
  "$desk" apply
  load_bar
  sync
  eq before "$(prop app.10 display)" 1
  "$desk" primary p2222 >/dev/null
  sync
  eq after "$(prop app.10 display)" 3
}

# It runs on every focus change, so the cost must not grow with the number of windows.
test_sync_starts_no_process_per_window() {
  connect "$laptop" "$wide"
  windows "1|1|A" "1|2|B" "2|3|C" "2|4|D" "3|5|E" "q|6|F" "q|7|G" "a|8|H"
  "$desk" apply
  load_bar
  sync
  # shellcheck source=sketchybar/helper_sketchybar.sh
  source "$CONFIG_DIR/helper_sketchybar.sh"
  awk() { echo awk >>"$FAKE/tools"; }
  grep() { echo grep >>"$FAKE/tools"; }
  tr() { echo tr >>"$FAKE/tools"; }
  sync_bar
  unset -f awk grep tr
  eq "text tools" "$(cat "$FAKE/tools" 2>/dev/null)" ""
}

test_empty_display_map_still_draws_the_bar() {
  connect "$laptop"
  windows "1|10|Ghostty"
  "$desk" apply
  load_bar
  : >"$XDG_STATE_HOME/desk/sketchybar-map"
  sync
  eq items "$(bar_items)" "q w e r t a s d f g 1 app.10 2 3 4 5"
}

test_burst_of_events_draws_the_last_state() {
  connect "$laptop" "$wide"
  windows "1|10|Ghostty"
  "$desk" apply
  load_bar
  for _ in 1 2 3 4 5 6 7 8 9 10; do sync & done
  windows "3|10|Ghostty"
  sync
  wait
  eq order "$(bar_items)" "q w e r t a s d f g 1 2 3 app.10 4 5"
}

test_aerospace_config() {
  local toml="$repo/aerospace/aerospace.toml" ws
  eq "force assignment blocks desk" "$(grep -c '^\[workspace-to-monitor-force-assignment\]' "$toml")" 0
  for ws in 1 2 3 4 5 q w e r t a s d f g; do
    eq "alt-shift-$ws follows" "$(grep -c "^ *alt-shift-$ws = 'move-node-to-workspace --focus-follows-window $ws'" "$toml")" 1
  done
  eq "ghostty rule is startup only" \
    "$(grep -A1 "^ *if.app-id = 'com.mitchellh.ghostty'" "$toml" | grep -c 'during-aerospace-startup = true')" 1
}

run() {
  bad=0
  setup
  "$1"
  if [ "$bad" = 0 ]; then echo "ok   ${1#test_}" && touch "$root_tmp/$1.ok"; else echo "FAIL ${1#test_}"; fi
}

tests=$(declare -F | awk -v f="${1:-}" '$3 ~ /^test_/ && index($3, f) { print $3 }')
[ -n "$tests" ] || { echo "no test matches '${1:-}'" && exit 1; }

running=0
for t in $tests; do
  run "$t" >"$root_tmp/$t.out" 2>&1 &
  running=$((running + 1))
  [ $((running % 8)) != 0 ] || wait
done
wait

for t in $tests; do
  cat "$root_tmp/$t.out"
  [ -e "$root_tmp/$t.ok" ] || failures=$((failures + 1))
done
[ "$failures" = 0 ] || { echo "$failures failed" && exit 1; }

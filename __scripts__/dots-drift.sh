#!/usr/bin/env bash
# Report config under ~/.config and ~/.claude/skills that neither the repo nor a plugin provides.
# Usage: dots-drift.sh [--quiet|--count]

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
MODE=report

for arg in "$@"; do
  case "$arg" in
    --quiet) MODE=quiet ;;
    --count) MODE=count ;;
    *) echo "usage: $(basename "$0") [--quiet|--count]" >&2; exit 2 ;;
  esac
done

shopt -s nullglob dotglob

resolve() {
  local p="$1" t d n=0
  while [ -L "$p" ] && [ "$n" -lt 40 ]; do
    t="$(readlink "$p")"
    case "$t" in
      /*) p="$t" ;;
      *) p="$(dirname "$p")/$t" ;;
    esac
    n=$((n + 1))
  done
  if [ -d "$p" ]; then
    (cd -P "$p" 2>/dev/null && pwd -P) && return
  fi
  d="$(cd -P "$(dirname "$p")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$d" "$(basename "$p")"
}

roots=("$REPO_DIR")
# Stowed links point at the main checkout even when this runs from a worktree.
if [ -d "$HOME/dotfiles" ]; then
  roots+=("$(cd -P "$HOME/dotfiles" && pwd -P)")
fi
for plugin in "${DOTFILES_PLUGINS:-$HOME/.config/dotfiles/plugins}"/*; do
  r="$(resolve "$plugin")" && [ -d "$r" ] && roots+=("$r")
done

in_roots() {
  local r
  for r in "${roots[@]}"; do
    case "$1/" in "$r"/*) return 0 ;; esac
  done
  return 1
}

ignores=()
load_ignores() {
  local line
  [ -f "$1" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | tr -d '[:space:]')"
    [ -n "$line" ] && ignores+=("$line")
  done < "$1"
}
load_ignores "$REPO_DIR/__scripts__/drift-ignore"
load_ignores "$HOME/.config/dotfiles/drift-ignore"

ignored() {
  local pat
  for pat in "${ignores[@]}"; do
    # shellcheck disable=SC2254
    case "$1" in $pat) return 0 ;; esac
  done
  return 1
}

linked_into_roots() {
  local r
  r="$(resolve "$1")" && in_roots "$r"
}

has_managed_link() {
  local l
  while IFS= read -r l; do
    linked_into_roots "$l" && return 0
  done < <(find "$1" -maxdepth 6 -type l 2>/dev/null)
  return 1
}

pretty() {
  case "$1" in
    "$HOME"/*) printf '~%s' "${1#"$HOME"}" ;;
    *) printf '%s' "$1" ;;
  esac
}

unmanaged=()
managed_config_dirs=()
for base in "$HOME/.config" "$HOME/.claude/skills"; do
  [ -d "$base" ] || continue
  for entry in "$base"/*; do
    ignored "$(basename "$entry")" && continue
    if [ -L "$entry" ]; then
      linked_into_roots "$entry" && continue
      unmanaged+=("$(pretty "$entry")|link -> $(readlink "$entry")")
    elif [ -d "$entry" ]; then
      if [ "$entry" = "$HOME/.config/dotfiles" ] || has_managed_link "$entry"; then
        [ "$base" = "$HOME/.config" ] && managed_config_dirs+=("$entry")
        continue
      fi
      unmanaged+=("$(pretty "$entry")|dir")
    else
      unmanaged+=("$(pretty "$entry")|file")
    fi
  done
done

leftovers=()
for dir in "${managed_config_dirs[@]}"; do
  while IFS= read -r f; do
    leftovers+=("$(pretty "$f")")
  done < <(find "$dir" -maxdepth 6 -type f \( -name '*.bak*' -o -name '*.pre-dotfiles' -o -name '*.pre-plugin' \) 2>/dev/null | sort)
done

total=$(( ${#unmanaged[@]} + ${#leftovers[@]} ))

if [ "$MODE" = count ]; then
  echo "$total"
  exit 0
fi

if [ "$total" -eq 0 ]; then
  [ "$MODE" = quiet ] || echo 'drift: clean'
  exit 0
fi

if [ "${#unmanaged[@]}" -gt 0 ]; then
  echo "Unmanaged (${#unmanaged[@]}): not linked from the repo or a plugin"
  for item in "${unmanaged[@]}"; do
    printf '  %-48s %s\n' "${item%%|*}" "${item#*|}"
  done
fi
if [ "${#leftovers[@]}" -gt 0 ]; then
  echo "Leftovers (${#leftovers[@]}): backup files beside stowed links"
  for item in "${leftovers[@]}"; do
    printf '  %s\n' "$item"
  done
fi
echo 'Capture each in the repo or a plugin, or add its name to ~/.config/dotfiles/drift-ignore.'
exit 0

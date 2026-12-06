#!/usr/bin/env bash
# Seeds Claude Code preferences kept in ~/.claude.json, never overriding one already set.
set -euo pipefail

f="$HOME/.claude.json"
[ -f "$f" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# The diff sidebar duplicates ytta's editor follow; /diff still opens it.
jq -e 'has("diffSidebarOpen")' "$f" >/dev/null && exit 0

tmp="$(mktemp "$f.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
jq '.diffSidebarOpen = false' "$f" >"$tmp"
mv "$tmp" "$f"

#!/usr/bin/env bash
# Adds ytta's hooks to the machine's own ~/.claude/settings.json. Idempotent.
set -euo pipefail

ytta_dir="$HOME/.config/tmux/plugins/ytta"
ytta="$ytta_dir/bin/ytta"

[ -d "$ytta_dir" ] || exit 0
[ -f "$HOME/.claude/settings.json" ] || exit 0

# tpm only clones; the binary is built or downloaded the first time tmux runs ytta.tmux.
if [ ! -x "$ytta" ]; then
  bash "$ytta_dir/ytta.tmux" >/dev/null 2>&1 || true
fi
if [ ! -x "$ytta" ]; then
  printf 'ytta: no binary yet, see %s\n' "$ytta_dir/bin/install.log" >&2
  exit 1
fi

"$ytta" install --claude --apply >/dev/null

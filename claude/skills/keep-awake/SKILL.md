---
name: keep-awake
description: Manually prevent (or re-allow) macOS sleep on demand via caffeinate,
  independent of Claude Code's own automatic per-command sleep prevention. Use when
  the user wants their Mac to stay awake for a task (long download, video call,
  render, build) and wants it turned off when done, since Claude Code's built-in
  auto-caffeinate (spawned per Bash tool call) is hardcoded and not configurable,
  and only lasts ~5 min after the last command.
user-invocable: true
allowed-tools:
  - Bash
---

# /keep-awake: manual sleep-prevention toggle

Default state should be: Mac can sleep normally. This skill exists so the user
can deliberately hold sleep off for a specific task, then release it, instead
of relying on Claude Code's own automatic caffeinate (which is tied to Bash tool
calls, not user-controlled, and cannot be disabled, see
github.com/anthropics/claude-code/issues/21432).

## Usage

- `on`: prevent display + idle system sleep indefinitely, until turned off
- `on <duration>`: bounded duration, e.g. `on 30m`, `on 2h`, `on 900` (seconds);
  auto-releases on its own, no need to call `off`
- `off`: stop preventing sleep now
- `status`: report whether it's currently active, since when

## Workflow

1. Run `bash keep-awake.sh <args>` (script lives beside this file).
2. Relay its output to the user verbatim-ish (it already states ON/OFF/pid/duration).
3. If invoked with plain `on` (no duration), remind the user it stays active
   until they explicitly run `/keep-awake off`. Don't let them forget it's on.
4. If asked "is my Mac going to sleep right now", run `status`, and optionally
   cross-check with `pmset -g assertions` if the user wants the full picture
   (e.g. to distinguish this skill's assertion from Claude Code's own auto-caffeinate
   or other apps holding sleep).

## Notes

- Uses `caffeinate -d -i` (prevents display sleep + idle system sleep). Does not
  use `-s` (which only applies while on AC power); keep it simple unless the
  user asks for AC-only behavior.
- State is tracked in `.pid` beside this script. The script is idempotent:
  calling `on` while already on reports the existing pid instead of double-spawning.
- This is fully separate from Claude Code's internal per-Bash-call caffeinate.
  Turning this off does not affect Claude Code's own behavior, and vice versa.

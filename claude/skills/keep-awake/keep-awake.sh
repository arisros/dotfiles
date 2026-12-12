#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDFILE="$DIR/.pid"

parse_duration() {
  local input="$1"
  if [[ "$input" =~ ^([0-9]+)([smh]?)$ ]]; then
    local num="${BASH_REMATCH[1]}"
    local unit="${BASH_REMATCH[2]}"
    case "$unit" in
      h) echo $((num * 3600)) ;;
      m) echo $((num * 60)) ;;
      *) echo "$num" ;;
    esac
  else
    echo ""
  fi
}

is_alive() {
  [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null
}

case "${1:-}" in
  on)
    if is_alive; then
      echo "keep-awake already ON (pid $(cat "$PIDFILE"))"
      exit 0
    fi
    if [[ -n "${2:-}" ]]; then
      secs="$(parse_duration "$2")"
      if [[ -z "$secs" ]]; then
        echo "Invalid duration: $2 (use e.g. 30m, 2h, 900)" >&2
        exit 1
      fi
      nohup caffeinate -d -i -t "$secs" >/dev/null 2>&1 &
      disown
      echo $! > "$PIDFILE"
      echo "keep-awake ON for $2 (pid $!), will auto-release after $2, no need to run off"
    else
      nohup caffeinate -d -i >/dev/null 2>&1 &
      disown
      echo $! > "$PIDFILE"
      echo "keep-awake ON indefinitely (pid $!), run '/keep-awake off' when done"
    fi
    ;;
  off)
    if is_alive; then
      kill "$(cat "$PIDFILE")" 2>/dev/null || true
      rm -f "$PIDFILE"
      echo "keep-awake OFF"
    else
      rm -f "$PIDFILE"
      echo "keep-awake was not active"
    fi
    ;;
  status)
    if is_alive; then
      pid="$(cat "$PIDFILE")"
      started="$(ps -o lstart= -p "$pid" 2>/dev/null || echo unknown)"
      echo "keep-awake ACTIVE (pid $pid, started: $started)"
    else
      echo "keep-awake INACTIVE"
    fi
    ;;
  *)
    echo "Usage: keep-awake.sh on [duration] | off | status" >&2
    exit 1
    ;;
esac

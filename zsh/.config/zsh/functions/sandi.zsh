# pass with sync, st, env and otpw added; see docs/secrets.md.
: "${SANDI_DOTFILES:=$HOME/dotfiles}"
: "${SANDI_STATE_SCRIPT:=$SANDI_DOTFILES/__scripts__/sandi-state.sh}"

sandi() {
  command -v pass >/dev/null 2>&1 || { printf 'sandi: pass not found\n' >&2; return 1; }
  case "${1:-}" in
    sync)
      shift
      _sandi_sync "$@"
      ;;
    st|status)
      shift
      _sandi_status "$@"
      ;;
    env)
      shift
      _sandi_env "$@"
      ;;
    otpw)
      shift
      _sandi_otpw "$@"
      ;;
    *)
      pass "$@"
      ;;
  esac
}

_sandi_store() {
  printf '%s\n' "${PASSWORD_STORE_DIR:-$HOME/.password-store}"
}

_sandi_sync() {
  local store
  store="$(_sandi_store)"
  if ! git -C "$store" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf 'sandi: %s is not a git repository, run sandi-setup.sh\n' "$store" >&2
    return 1
  fi
  if ! git -C "$store" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
    printf 'sandi: no upstream configured, run sandi-setup.sh\n' >&2
    return 1
  fi
  pass git pull --rebase --quiet || return 1
  pass git push --quiet || return 1
  printf 'sandi: synced\n'
}

# Secrets live only in the one child process; a missing entry warns so the tool still starts.
_sandi_env() {
  local -a assignments envargs
  local arg name entry value
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --) shift; break ;;
      *=*) assignments+=("$1"); shift ;;
      *) printf 'sandi env: expected VAR=entry or --, got %s\n' "$1" >&2; return 1 ;;
    esac
  done
  if [ "$#" -eq 0 ]; then
    printf 'sandi env: no command given after --\n' >&2
    return 1
  fi
  for arg in "${assignments[@]}"; do
    name="${arg%%=*}"
    entry="${arg#*=}"
    value="$(pass show "$entry" 2>/dev/null | head -1)"
    if [ -z "$value" ]; then
      printf 'sandi env: %s is not in the store, %s left unset\n' "$entry" "$name" >&2
      continue
    fi
    envargs+=("$name=$value")
  done
  if [ "${#envargs[@]}" -eq 0 ]; then
    "$@"
    return
  fi
  env "${envargs[@]}" "$@"
}

_sandi_status() {
  if [ ! -x "$SANDI_STATE_SCRIPT" ]; then
    printf 'sandi: %s not found\n' "$SANDI_STATE_SCRIPT" >&2
    return 1
  fi
  local state
  state="$("$SANDI_STATE_SCRIPT" "$@")" || return
  printf '%s\n' "$state"
  if [ "$state" = offline ]; then
    printf 'sandi: %s\n' "${SANDI_OFFLINE_HINT:-remote unreachable, check network or VPN}" >&2
  fi
}

# The period comes from the otpauth URI, so an entry with period=60 counts down from 60.
_sandi_otpw() {
  local entry="${1:-}" uri period code last="" now window
  if [ -z "$entry" ]; then
    printf 'usage: sandi otpw <entry>\n' >&2
    return 1
  fi
  uri="$(pass show "$entry")" || return 1
  period="$(printf '%s\n' "$uri" | grep -o 'period=[0-9]*' | head -1 | cut -d= -f2)"
  uri=""
  : "${period:=30}"
  while :; do
    now="$(date +%s)"
    window=$(( now / period ))
    if [ "$window" != "$last" ]; then
      code="$(pass otp "$entry")" || return 1
      command -v pbcopy >/dev/null 2>&1 && printf '%s' "$code" | pbcopy
      last="$window"
    fi
    printf '\r%s  %2ds left (period %ss, copied) ' "$code" $(( period - now % period )) "$period"
    sleep 1
  done
}

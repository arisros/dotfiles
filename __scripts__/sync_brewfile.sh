#!/usr/bin/env bash
# Untrusted taps make every brew bundle call fail, so they are offered for trust first.
# Without a terminal (IDE pull, agents) it only warns, so a pull never hangs.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BREWFILE="$REPO_DIR/Brewfile"
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1

log() { printf '[brew] %s\n' "$*"; }
warn() { printf '[brew][warn] %s\n' "$*" >&2; }

command -v brew >/dev/null 2>&1 || { warn 'Homebrew missing, run ./install.sh'; exit 1; }
[ -f "$BREWFILE" ] || exit 0

has_terminal() { { : </dev/tty; } 2>/dev/null; }

confirm() {
  has_terminal || return 1
  local answer
  printf '%s [y/N] ' "$1" >/dev/tty
  read -r answer </dev/tty || return 1
  case "$answer" in [yY]*) return 0 ;; *) return 1 ;; esac
}

trusted_taps() {
  brew trust --json=v1 2>/dev/null |
    awk '/"taps": \[/ {in_taps=1; next} in_taps && /\]/ {exit} in_taps {gsub(/[",[:space:]]/, ""); print}'
}

untrusted_taps() {
  local trusted
  trusted="$(trusted_taps)"
  { brew tap; grep -E '^tap "' "$BREWFILE" | sed -E 's/^tap "([^"]+)".*/\1/'; } |
    tr '[:upper:]' '[:lower:]' | sort -u |
    grep -v '^homebrew/' |
    grep -vxF -f <(printf '%s\n' "$trusted") || true
}

bundle_file="$BREWFILE"
if ! command -v code >/dev/null 2>&1; then
  bundle_file="$(mktemp)"
  trap 'rm -f "$bundle_file"' EXIT
  grep -v '^vscode ' "$BREWFILE" >"$bundle_file"
fi

status=0

for tap in $(untrusted_taps); do
  if confirm "Trust Homebrew tap $tap?"; then
    brew trust --tap "$tap" >/dev/null || { warn "trust $tap failed"; status=1; }
  else
    warn "tap $tap is not trusted, brew bundle will refuse it (brew trust --tap $tap)"
    status=1
  fi
done

if missing="$(brew bundle check --file="$bundle_file" --verbose 2>&1)"; then
  exit "$status"
fi

missing_count="$(printf '%s\n' "$missing" | grep -c '^→' || true)"
printf '%s\n' "$missing" | grep '^→' | sed 's/^/  /'

if confirm "Install ${missing_count:-the} missing Brewfile entries?"; then
  log 'brew bundle install'
  brew bundle install --no-upgrade --file="$bundle_file" || { warn 'brew bundle install failed'; exit 1; }
  exit "$status"
fi

warn "Brewfile not satisfied, run: brew bundle install --no-upgrade --file=$BREWFILE"
exit 1

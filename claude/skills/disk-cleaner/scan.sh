#!/bin/sh
# Read only. Prints tier<TAB>size<TAB>path<TAB>cleanup_cmd for each candidate that exists.

OS="$(uname -s)"

case "$OS" in
  Darwin) DENY="$HOME/work $HOME/Documents $HOME/Movies $HOME/Pictures $HOME/Music $HOME/Desktop $HOME/go/src $HOME/go/bin $HOME/OrbStack" ;;
  *)      DENY="$HOME/work $HOME/Documents $HOME/Pictures $HOME/Music $HOME/Desktop $HOME/go/src $HOME/go/bin" ;;
esac

hsize() {
  kb=$(du -sk "$1" 2>/dev/null | awk '{print $1}')
  [ -z "$kb" ] && { echo "0B"; return; }
  awk -v k="$kb" 'BEGIN{
    if (k>=1048576) printf "%.1fG", k/1048576;
    else if (k>=1024) printf "%.0fM", k/1024;
    else printf "%dK", k;
  }'
}

denied() {
  for d in $DENY; do
    case "$1" in "$d"|"$d"/*) return 0 ;; esac
  done
  return 1
}

emit() {
  tier="$1"; path="$2"; cmd="$3"
  [ -e "$path" ] || return 0
  denied "$path" && { printf '%s\t%s\t%s\t%s\n' "DENIED" "-" "$path" "(skipped: deny-list)"; return 0; }
  printf '%s\t%s\t%s\t%s\n' "$tier" "$(hsize "$path")" "$path" "$cmd"
}

emit SAFE "$HOME/.gradle/caches"      "rm -rf ~/.gradle/caches/*"
emit SAFE "$HOME/.npm"                "npm cache clean --force"
emit SAFE "$HOME/.cargo/registry/cache" "rm -rf ~/.cargo/registry/cache/*"
for f in "$HOME"/*.hprof; do [ -e "$f" ] && emit SAFE "$f" "rm -f <file>"; done

GOCACHE="$(go env GOCACHE 2>/dev/null)"
[ -n "$GOCACHE" ] && emit SAFE "$GOCACHE" "go clean -cache"

emit REGEN "$HOME/.cache/puppeteer"   "rm -rf ~/.cache/puppeteer/*"

emit CAUTION "$HOME/.cache/huggingface" "rm -rf ~/.cache/huggingface/*  (re-download cost)"

if [ "$OS" = "Darwin" ]; then
  emit SAFE    "$HOME/Library/Developer/Xcode/DerivedData"        "rm -rf .../DerivedData/*"
  emit SAFE    "$HOME/Library/Caches/Homebrew"                    "brew cleanup -s"
  emit SAFE    "$HOME/Library/Caches/pip"                         "pip cache purge"
  emit SAFE    "$HOME/.Trash"                                     "rm -rf ~/.Trash/*"
  emit REGEN   "$HOME/Library/Caches/ms-playwright"               "rm -rf .../ms-playwright/*"
  emit REGEN   "$HOME/Library/Developer/Xcode/iOS DeviceSupport"  "rm -rf '.../iOS DeviceSupport'/*"
  emit REGEN   "$HOME/Library/Developer/CoreSimulator"            "xcrun simctl delete unavailable"
else
  emit SAFE    "$HOME/.cache"                                     "rm -rf ~/.cache/* (review subdirs)"
  emit SAFE    "$HOME/.local/share/Trash"                        "rm -rf ~/.local/share/Trash/*"
  emit REGEN   "$HOME/.cache/ms-playwright"                       "rm -rf ~/.cache/ms-playwright/*"
fi

if command -v docker >/dev/null 2>&1; then
  printf '%s\t%s\t%s\t%s\n' "REGEN" "see 'docker system df'" "docker" "docker system prune -a --volumes"
fi

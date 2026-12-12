typeset -U path PATH fpath FPATH

ZSH_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
DOTFILES_MODULES="${DOTFILES_MODULES:-$HOME/.config/dotfiles/modules}"
[[ -d $ZSH_CACHE_DIR ]] || mkdir -p "$ZSH_CACHE_DIR"

# Caches an init script until its binary changes, avoiding a subprocess per shell.
_cached_eval() {
  local cache="$ZSH_CACHE_DIR/$1.zsh" bin=$2 tmp
  shift 2
  if [[ ! -s $cache || $bin -nt $cache ]]; then
    tmp="$cache.$$"
    "$bin" "$@" >| "$tmp" 2>/dev/null && mv -f "$tmp" "$cache" || { rm -f "$tmp"; return 1; }
  fi
  source "$cache"
}

# Modules load last so they can override anything from this repo.
for _f in "$ZSH_CONFIG"/{env,path,tools,options,completion,plugins,ssh-agent}.zsh \
  "$ZSH_CONFIG"/os/${OSTYPE%%[-0-9.]*}.zsh(N) \
  "$ZSH_CONFIG"/{aliases,functions}/*.zsh(N) \
  "$DOTFILES_MODULES"/*.zsh(N); do
  source "$_f"
done
unset _f

path=(${^path}(N-/))

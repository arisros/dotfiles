# Shell

## Layout

`~/.zshrc` is a loader. Everything else lives in `~/.config/zsh/`, one file per job, sourced in this order:

```mermaid
flowchart TB
  E["env.zsh: exports"] --> P["path.zsh: brew shellenv, nix, one PATH list"]
  P --> T["tools.zsh: mise, wt"]
  T --> O["options.zsh: history, vi mode"]
  O --> C["completion.zsh: compinit, completions/"]
  C --> G["plugins.zsh: prompt, autosuggestions, substring search, syntax highlighting last"]
  G --> S["ssh-agent.zsh"]
  S --> OS["os/darwin.zsh or os/linux.zsh"]
  OS --> A["aliases/*.zsh, functions/*.zsh"]
  A --> M["~/.config/dotfiles/modules/*.zsh"]
```

| Path | Holds |
|---|---|
| `aliases/<topic>.zsh` | aliases only: `git`, `fs`, `docker`, `config`, `runpod` |
| `functions/<topic>.zsh` | shell functions: `db` (rainfrog, rabbitmq), `sandi` (see [secrets.md](secrets.md)), `images`, `misc` |
| `os/<os>.zsh` | OS-only exports and functions, e.g. the macOS sleep helpers `lock`, `hard`, `normal` |
| `completions/_<cmd>` | completion functions, autoloaded through `fpath` |
| `vendor/` | third-party code kept as is |

A new alias or function is a new file in the matching folder; `.zshrc` does not change. Modules load last, so a module can override anything from this repo. PATH directories that do not exist are dropped at the end.

## Startup cache

`brew shellenv` and `wt config shell init` are cached in `~/.cache/zsh/<name>.zsh` and regenerated when the binary is newer than the cache. The completion dump lives there too and is rebuilt at most every 20 hours. After changing tool config by hand, `rm -rf ~/.cache/zsh` forces a rebuild.

`mise activate` is not cached: its output writes the PATH of the shell that ran it as a literal, so a cached copy would replace the PATH of every later shell, dropping entries inherited from the parent (tmux, an editor, `nix develop`).

There is no nvm or SDKMAN: mise owns node and java (`mise/config.toml`). On Debian, `JAVA_HOME` now comes only from mise; the old `/usr/lib/jvm/default-java` fallback is gone.

## ssh agent socket

```mermaid
flowchart LR
  S{"SSH_CONNECTION set?"} -->|yes| L["ln -sfn forwarded socket ~/.ssh/agent.sock<br/>export SSH_AUTH_SOCK=agent.sock"]
  S -->|no| C{"SSH_AUTH_SOCK is a socket?"}
  L --> C
  C -->|no| A["start ssh-agent"]
  C -->|yes| D["use it"]
```

tmux panes keep the socket path they started with. The fixed symlink is re-pointed on every login, so a pane that outlives its connection still reaches the agent.

## Local hooks

| File | Read by |
|---|---|
| `~/.config/dotfiles/modules/*.zsh` | `zsh/.zshrc`, last |
| `~/.config/tmux/local.conf` | `tmux/tmux.conf`, `source-file -q` |
| `~/.config/nvim/lua/local/init.lua` | `nvim/init.lua`, `pcall(require, "local")` |

All are optional and silent when missing. The full hook list is in [plugins.md](plugins.md).

# Reference

## install.sh toggles

| Variable | Default | Effect |
|---|---|---|
| `DOTFILES_SKIP_OPTIONAL_TOOLS` | `0` | `1` skips everything but git, stow, curl |
| `DOTFILES_SKIP_MISE_INSTALL` | `0` | `1` skips `mise install` |
| `DOTFILES_INSTALL_ZSH` | `1` | `0` leaves the zsh package alone; `chsh` is never run either way |
| `DOTFILES_STOW_ADOPT` | `1` | `0` uses plain stow, conflicts fail instead of being adopted |
| `DOTFILES_INSTALL_DEBIAN_BREW_EQUIV` | `1` | Debian: install apt equivalents of `brew-leaves.txt` |
| `DOTFILES_PLUGINS` | `~/.config/dotfiles/plugins` | plugin directory |

## macOS vs Debian

| Tool | macOS | Debian |
|---|---|---|
| packages | Homebrew (bootstrapped if missing) | `apt-get`, plus `__scripts__/debian-packages.txt` |
| Neovim | `brew` | `install_nvim.sh`: release build in `~/.local/bin` (bookworm ships 0.7) |
| yazi | not installed by `install.sh` (not in the Brewfile) | `install_rust_tools.sh`: musl binary |
| joshuto | not installed by `install.sh` | skipped; `JOSHUTO_FORCE_CARGO=1 bash __scripts__/install_rust_tools.sh` |
| zsh plugins | `brew` | apt, history-substring-search vendored to `~/.zsh-plugins` |
| WM stack, LaunchAgents | yes | no |

## Debian bridge from Homebrew

```mermaid
flowchart LR
  M["macOS: export_brew_leaves.sh"] --> F["__scripts__/brew-leaves.txt"]
  F --> D["Debian: install_debian_brew_equivalents.sh"]
  D --> A["apt equivalents"]
  D --> H["hints for formulas with no apt package"]
```

```bash
./__scripts__/install_debian_brew_equivalents.sh --from-file ./__scripts__/brew-leaves.txt --dry-run
```

GUI and macOS-only formulas (`borders`, `sketchybar`, `mpv`) are skipped unless `--include-gui`.

## C tooling

| Role | Tool | Wired in |
|---|---|---|
| compiler | `clang` | system package |
| build | `cmake`, `ninja`, `ccache`, `bear` | `install.sh` optional tools |
| LSP | `clangd` | nvim |
| format | `clang-format` | nvim, Conform |
| lint | `cppcheck` | nvim, nvim-lint |
| debug | `codelldb` | nvim, nvim-dap |

```bash
printf '#include <stdio.h>\nint main(void) { puts("hello"); return 0; }\n' > /tmp/hello.c
clang -Wall -Wextra -std=c17 /tmp/hello.c -o /tmp/hello && /tmp/hello
cppcheck --enable=warning,style --std=c11 /tmp/hello.c
```

## Drift check

`__scripts__/dots-drift.sh` lists what a new machine would miss: top-level entries in `~/.config` and `~/.claude/skills` that are neither a link into the repo or a plugin checkout nor a directory holding one, plus `*.bak*`, `*.pre-dotfiles` and `*.pre-plugin` files left inside stowed directories. It only reads, always exits 0, and `dots-sync` prints a one-line summary when it finds something.

```bash
./__scripts__/dots-drift.sh            # report
./__scripts__/dots-drift.sh --quiet    # silent when clean
./__scripts__/dots-drift.sh --count    # number of items only
```

App state that never belongs in the repo is skipped through `__scripts__/drift-ignore` and the optional machine-local `~/.config/dotfiles/drift-ignore`: one name or glob per line, `#` comments.

## Mermaid rendering

```bash
./__scripts__/render_mermaid.sh ./diagram.mmd svg
./__scripts__/render_mermaid.sh ./diagram.mmd png ./out/diagram.png
```

Needs `mmdc`: `mise use -g npm:@mermaid-js/mermaid-cli@latest`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Homebrew bootstrap fails on macOS | `xcode-select --install`, rerun `./install.sh` |
| no `sudo` on Debian | run the installer as root |
| stow conflict | `DOTFILES_STOW_ADOPT=1`, or move the file and rerun |

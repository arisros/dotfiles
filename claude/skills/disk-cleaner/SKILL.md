---
name: disk-cleaner
description: Scan and reclaim disk space on macOS or Linux. Categorizes regenerable
  caches and junk into Safe / Regenerable / Caution tiers, shows sizes, and deletes
  only after per-tier confirmation. Use when the disk is low or the user asks to free
  space, clean caches, or reclaim storage.
user-invocable: true
allowed-tools:
  - Read
  - Bash
---

# /disk-cleaner: cross-platform disk space reclaimer

Reclaim disk space safely on **macOS or Linux**. Dry-run by default; never
deletes user data; confirms per tier before deleting anything.

## Golden rules

1. **Dry-run first, always.** A plain invocation only *scans and reports*. Never
   delete on the first pass.
2. **Confirm per tier.** Get explicit user approval before deleting each tier.
   Default offer = **Safe** tier only. **Caution** tier needs a second, explicit
   yes and must list the re-download / data-loss cost.
3. **Never touch user data.** The deny-list below is absolute. If a candidate
   path resolves under any deny-list prefix, skip it and say so.
4. **Prefer native tooling** (`go clean -cache`, `docker system prune`,
   `brew cleanup`, `npm cache clean`, `pnpm store prune`, `pip cache purge`,
   `xcrun simctl delete unavailable`) over raw `rm -rf`. Use `rm -rf` only on
   pure cache/junk paths.
5. **Report freed space** by diffing `df` before and after.

## Never-delete deny-list (absolute)

Source code, documents, VMs, and module *source* are off-limits:
`~/work`, `~/Documents`, `~/Movies`, `~/Pictures`, `~/Music`,
`~/Desktop`, `~/go/src`, `~/go/bin`, `~/OrbStack`, `~/Library/Application Support`
(except explicitly-listed cache subdirs), iCloud/Dropbox/Drive sync folders, and
anything under a `.git` working tree. When unsure, **skip and ask.**

## Workflow

1. **Detect OS:** `uname -s` → `Darwin` (macOS) or `Linux`.
2. **Scan:** run `bash scan.sh` (lives beside this file). It prints
   `tier<TAB>size<TAB>path<TAB>cleanup-cmd` for every candidate that exists,
   skipping missing paths and never deleting anything.
3. **Report:** show a table grouped by tier, sorted by size, with a per-tier
   subtotal and current `df -h` free space. State that nothing has been deleted.
4. **Confirm Safe tier**, then run its cleanup commands. Re-run `df` and report
   freed space.
5. **Offer Regenerable tier** (one confirmation). Note re-download cost.
6. **Offer Caution tier** item-by-item with explicit warnings. Only on a clear yes.

## Tiers

### Safe: auto-regenerating caches + junk (delete freely)
| What | Cleanup |
|---|---|
| Go build cache | `go clean -cache` |
| Xcode DerivedData (macOS) | `rm -rf ~/Library/Developer/Xcode/DerivedData/*` |
| Gradle caches | `rm -rf ~/.gradle/caches/*` |
| Homebrew cache (macOS/Linux) | `brew cleanup -s` |
| npm cache | `npm cache clean --force` |
| pnpm store | `pnpm store prune` |
| yarn cache | `yarn cache clean` |
| pip cache | `pip cache purge` (or `pip3`) |
| Cargo registry cache | `rm -rf ~/.cargo/registry/cache/*` |
| Crash heap dumps | `rm -f ~/*.hprof ~/**/hs_err_pid*.log` |
| Trash | macOS `rm -rf ~/.Trash/*` · Linux `rm -rf ~/.local/share/Trash/*` |
| Linux pkg cache | `sudo apt-get clean` / `sudo dnf clean all` |
| Linux journal | `sudo journalctl --vacuum-size=200M` |

### Regenerable: larger re-download cost (confirm once)
| What | Cleanup |
|---|---|
| Playwright browsers | `rm -rf ~/Library/Caches/ms-playwright/*` (Linux: `~/.cache/ms-playwright`) |
| Puppeteer browsers | `rm -rf ~/.cache/puppeteer/*` |
| iOS DeviceSupport (macOS) | `rm -rf ~/Library/Developer/Xcode/iOS\ DeviceSupport/*` |
| Unavailable simulators (macOS) | `xcrun simctl delete unavailable` |
| Docker reclaimable | `docker system prune -a --volumes` (warn: removes stopped containers + unused images/volumes) |
| Snap old revisions (Linux) | remove disabled snaps |

### Caution: may delete wanted data / needs app closed (explicit per-item yes)
| What | Note |
|---|---|
| HuggingFace models (`~/.cache/huggingface`) | large re-download |
| Browser caches (Chrome/Brave/etc.) | quit the browser first |
| Go module cache (`go clean -modcache`) | re-downloads all deps |

## Notes
- `scan.sh` is read-only by design; all deletion is driven from this skill so
  the confirmation gates are always enforced.
- Sizes use `du -sk` for portability across macOS (BSD) and Linux (GNU) `du`.

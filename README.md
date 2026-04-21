# mcomp

Mise-aware, version-keyed shell completions for **fish** and **zsh**.

The cache key is the active resolved binary, so different mise-managed versions in different directories load different cached completions. Zero manual switching. Terraform is one example; nothing in the design is tool-specific.

## Install

```sh
git clone <repo> ~/src/mcomp
~/src/mcomp/install.sh
```

Installs for every detected shell (fish, zsh). Requires `python3`.

Re-running converges: overwrites managed files, removes orphans from prior installs, wipes the cache on version bumps.

Flags:

| flag | effect |
|------|--------|
| `--fish` / `--no-fish` | force or skip fish |
| `--zsh` / `--no-zsh` | force or skip zsh |
| `--no-zshrc` | skip prepending the `source` line to `~/.zshrc` |

Open a new shell and run `mcomp help`.

### Uninstall

```sh
~/src/mcomp/uninstall.sh             # removes managed files; keeps registry, config, cache
~/src/mcomp/uninstall.sh --purge     # also removes user data and cache
~/src/mcomp/uninstall.sh --keep-zshrc  # leave the ~/.zshrc source line alone
```

Safe to re-run.

## How it works

Each registered command has a **stub** (fish: `completions/<cmd>.fish`; zsh: `_<cmd>` with `#compdef`). First tab routes through `__mcomp_load`:

1. Compute the **cache key** for the active binary:
   ```
   sha256(mise which <cmd>)[:16]        # fallback: realpath($(command -v <cmd>))
   ```
   `mise which` resolves per-directory from `mise.toml`, so the key changes between repos with different pinned versions. asdf shim users hit the versioned install path via realpath.

2. Cache path: `~/.cache/mcomp/<shell>/<cmd>/<key>.<ext>`. Hit: source and return.

3. Miss: read the strategy from `~/.config/mcomp/registry.json`, generate, cache, source.

The cache holds every version touched, side-by-side. Switching back to an older version is a file read.

**zsh caveat.** zsh sources the stub file once per session. `__mcomp_load` re-checks the cache key on *every* invocation (memo'd in `__mcomp_loaded_key`) and re-sources when the key changes. Mid-session `cd` into a repo with a different pinned version swaps completions without a restart.

## Strategies

| strategy | generator emits | when to use |
|----------|-----------------|-------------|
| `native` | fish/zsh completion script | tool has a first-class emitter |
| `bash-bridge` | bash completion script | tool ships bash completion only |
| `static` | nothing | completions are curated per version |

**bash-bridge behavior differs per shell.** zsh runs bash completions natively via `bashcompinit`. Fish cannot; it spawns `bash` per tab-press via `lib/bash-bridge.sh` (hand-rolled; `bass` is dead). Each tab in fish = one short-lived bash exec that sources the cached bash-completion script and prints `COMPREPLY`.

## Quick start

```sh
# Default strategy: native. Default generator: '<cmd> completion {shell}'.
mcomp add kubectl                           # native, 'kubectl completion {shell}'
mcomp add helm                              # native, 'helm completion {shell}'
mcomp add npm -s bash-bridge                # bash-bridge, 'npm completion bash'
mcomp add terraform -s static               # static (no generator)

# Custom generator when a tool diverges from the convention.
mcomp add k9s 'k9s completion {shell}'      # explicit generator
mcomp add foo --strategy=native 'foo gen-fish'

# First tab on `kubectl <TAB>` generates + caches. Subsequent tabs are instant.

# For `static`-strategy commands: curate a completions file, then snapshot.
mcomp save terraform ./terraform-1.5.fish

# Inspect state.
mcomp list
mcomp key  terraform            # active cache key
mcomp path terraform            # active cache file path
```

## Command reference

```
mcomp add    <cmd> [-s|--strategy=native|bash-bridge|static] [generator...]
                   # default strategy: native
                   # default generator: '<cmd> completion {shell}'
                   #                    ('<cmd> completion bash' for bash-bridge)
                   #                    (none for static)
mcomp rm     <cmd>
mcomp save   <cmd> [file]       # snapshot active-version completions
mcomp list
mcomp clear  [cmd]              # wipe cache (all, or one command; both shells)
mcomp key    <cmd>              # active cache key
mcomp path   <cmd>              # active cache file path
mcomp config [list | get <k> | set <k> <v> | unset <k>]
mcomp help
```

## Config

`~/.config/mcomp/config.json`. Edited via `mcomp config set <k> <v>`.

| key | type | effect |
|-----|------|--------|
| `sync.chezmoi` | bool | After `mcomp add/rm/save`, run `chezmoi add` on registry and snapshot changes. No-op without `chezmoi` on PATH. |

## File layout (installed)

```
~/.config/mcomp/
  registry.json              # registered commands (user data)
  config.json                # config (user data)
  lib/mcomp.py               # Python 3 stdlib-only plumbing
  lib/bash-bridge.sh         # fish's per-tab bash bridge
  state/{fish,zsh}/{manifest,stubs,VERSION}.txt
  zsh/init.zsh               # sourced from ~/.zshrc
  zsh/functions/             # autoload fpath
  zsh/completions/           # #compdef stubs

~/.config/fish/
  functions/__mcomp_*.fish, mcomp.fish
  completions/<cmd>.fish     # one stub per registered command
  conf.d/mcomp.fish          # env bootstrap

~/.cache/mcomp/<shell>/<cmd>/<key>.<ext>    # version-keyed caches
```

## Repo layout

```
VERSION                # release version (single source of truth)
install.sh             # one-shot entry point
lib/mcomp.py           # shared Python CLI (stdlib only)
fish/
  install.fish
  functions/           # __mcomp_*, mcomp
  completions/         # mcomp completion for the mcomp command itself
  lib/bash-bridge.sh
zsh/
  install.zsh
  init.zsh
  functions/           # __mcomp_*, mcomp
```

## Notes

- `python3` is required. Registry/config reads happen on `mcomp` admin commands and on cache miss inside `__mcomp_load`. Cache hits never touch python.
- Empty registry ships on purpose. No command's completions are taken over until `mcomp add` runs.
- `VERSION` drives the on-disk format. A bump wipes the cache.
- `init.zsh` calls `compinit` only when `$+functions[_main_complete]` is false. Source `init.zsh` before the framework to ensure mcomp's `fpath` entries are picked up by the framework's own `compinit`.
- Nushell is not supported.

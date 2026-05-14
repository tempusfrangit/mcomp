#!/usr/bin/env fish
# mcomp (fish): one-shot, idempotent installer.
#
# Re-running this installer ALWAYS converges on the shipped source:
#   - Managed files are overwritten.
#   - Files this installer previously shipped but no longer ships are removed.
#   - Stubs are regenerated from the current registry on every run.
#   - If the on-disk format version differs from VERSION, the cache is wiped.
#   - User data (registry.json, config.json) is never overwritten.

set -l here (path resolve (status dirname))
set -l repo (path resolve $here/..)
set -l mcomp_version (string trim <$repo/VERSION)

set -l fish_fn $HOME/.config/fish/functions
set -l fish_cmp $HOME/.config/fish/completions
set -l fish_cnf $HOME/.config/fish/conf.d
set -l mcomp $HOME/.config/mcomp
set -l lib $mcomp/lib
set -l state $mcomp/state/fish
set -l cache $HOME/.cache/mcomp/fish
set -l manifest $state/manifest.txt
set -l stubs $state/stubs.txt
set -l version_f $state/VERSION

for a in $argv
    switch $a
        case --help -h
            echo "usage: install.fish"
            exit 0
        case '*'
            echo "unknown arg: $a" >&2
            exit 2
    end
end

for d in $fish_fn $fish_cmp $fish_cnf $mcomp $lib $cache $state
    mkdir -p $d
end

# Require python3.
if not command -q python3
    echo "mcomp: python3 required on PATH (registry/config plumbing)." >&2
    exit 1
end

set -l marker "# mcomp(fish) $mcomp_version. Managed file; edits are overwritten on reinstall."

function __mcomp_install_stamped --no-scope-shadowing
    set -l src $argv[1]
    set -l dest $argv[2]
    set -l mark $argv[3]
    set -l first (head -n 1 $src)
    if string match -q '#!*' -- $first
        printf '%s\n%s\n' $first $mark >$dest
        tail -n +2 $src >>$dest
    else
        printf '%s\n' $mark >$dest
        command cat $src >>$dest
    end
end

# Files this install owns (stubs are tracked separately).
set -l new_files
for f in $here/functions/*.fish
    set -a new_files $fish_fn/(basename $f)
end
for f in $here/completions/*.fish
    set -a new_files $fish_cmp/(basename $f)
end
set -a new_files $lib/bash-bridge.sh
set -a new_files $lib/mcomp.py
set -a new_files $fish_cnf/mcomp.fish

# Remove orphans from a prior install.
if test -f $manifest
    for old in (command cat $manifest)
        if not contains -- $old $new_files
            test -f $old; and rm -f $old
        end
    end
end

for f in $here/functions/*.fish
    __mcomp_install_stamped $f $fish_fn/(basename $f) $marker
end
for f in $here/completions/*.fish
    __mcomp_install_stamped $f $fish_cmp/(basename $f) $marker
end

__mcomp_install_stamped $here/lib/bash-bridge.sh $lib/bash-bridge.sh $marker
__mcomp_install_stamped $repo/lib/mcomp.py $lib/mcomp.py $marker
chmod +x $lib/bash-bridge.sh $lib/mcomp.py

# Seed an empty registry if the user has none (ships empty on purpose).
if not test -f $mcomp/registry.json
    echo '{}' >$mcomp/registry.json
end

# conf.d env + event handlers (stamped). Two handlers because fish only
# autoloads a completion stub once per session:
#   - __mcomp_on_pwd:  `cd` into a repo with a different mise pin.
#   - __mcomp_on_path: mid-session version swap (`mise use`, `mise shell`,
#                     direnv) that mutates PATH without changing cwd. zsh
#                     re-checks on every tab so it doesn't need this.
# Plus __mcomp_heal at the end: rebuilds stubs that exist in the registry
# but not on disk (e.g. added from zsh when fish's completions dir didn't
# yet exist; deleted by a dotfiles sync).
begin
    echo $marker
    echo "set -gx MCOMP_ROOT $mcomp"
    echo "set -gx __mcomp_lib $lib"
    echo "set -gx __mcomp_cache $cache"
    echo "set -gx __mcomp_version $mcomp_version"
    echo ""
    echo "# Session-local memo of loaded (cmd, key) pairs."
    echo "set -g __mcomp_loaded_cmds"
    echo "set -g __mcomp_loaded_keys"
    echo ""
    echo "# On cwd change, re-enter __mcomp_load for each already-loaded command."
    echo "# __mcomp_load short-circuits if the active binary's key is unchanged,"
    echo "# and otherwise erases and re-sources the appropriate cache file."
    echo "function __mcomp_on_pwd --on-variable PWD"
    echo "    for cmd in \$__mcomp_loaded_cmds"
    echo "        __mcomp_load \$cmd"
    echo "    end"
    echo end
    echo ""
    echo "# On PATH change, same loop. Catches \`mise use\`, \`mise shell\`,"
    echo "# direnv flows — anything that swaps the active binary without a cd."
    echo "function __mcomp_on_path --on-variable PATH"
    echo "    for cmd in \$__mcomp_loaded_cmds"
    echo "        __mcomp_load \$cmd"
    echo "    end"
    echo end
    echo ""
    echo "# Heal any registry entries whose stubs are missing on disk."
    echo __mcomp_heal
end >$fish_cnf/mcomp.fish

# Remove stubs from a prior install (those with our managed-stub marker).
if test -f $stubs
    for s in (command cat $stubs)
        if test -f $s; and string match -q '*mcomp(fish) managed stub*' -- (head -n 1 $s 2>/dev/null)
            rm -f $s
        end
    end
end

# Regenerate stubs from the current registry (JSON, via python).
set -l new_stubs
set -l stub_count 0
set -l stub_marker "# mcomp(fish) managed stub. Regenerated by install/mcomp."
for row in (MCOMP_ROOT=$mcomp python3 $lib/mcomp.py reg-list 2>/dev/null)
    set -l f (string split \t -- $row)
    test (count $f) -ge 1; or continue
    set -l cmd $f[1]
    set -l dest $fish_cmp/$cmd.fish
    printf '%s\n__mcomp_load %s\n' $stub_marker $cmd >$dest
    set -a new_stubs $dest
    set stub_count (math $stub_count + 1)
end

# Cache invalidation on version bump.
set -l old_version ""
test -f $version_f; and set old_version (string trim <$version_f)
if test "$old_version" != "$mcomp_version"
    test -n "$old_version"; and echo "mcomp(fish): format $old_version → $mcomp_version, wiping cache."
    rm -rf $cache
    mkdir -p $cache
end
echo $mcomp_version >$version_f

printf '%s\n' $new_files >$manifest
printf '%s\n' $new_stubs >$stubs

echo "mcomp(fish) $mcomp_version installed."
echo "  functions: $fish_fn/__mcomp_*.fish, $fish_fn/mcomp.fish"
echo "  plumbing:  $lib/mcomp.py (python3), $lib/bash-bridge.sh"
echo "  registry:  $mcomp/registry.json"
echo "  config:    $mcomp/config.json"
echo "  stubs:     $fish_cmp/<cmd>.fish  ($stub_count regenerated)"
echo "  cache:     $cache"
echo "  state:     $state"

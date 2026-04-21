#!/usr/bin/env bash
# mcomp uninstall. Removes every file the installer owns.
#
# Preserves user data by default: registry.json, config.json, cache/.
# Pass --purge to also remove those.
# Pass --keep-zshrc to leave the injected source line in ~/.zshrc alone.
set -eu

purge=0
touch_zshrc=1

usage() {
    cat <<EOF
usage: uninstall.sh [--purge] [--keep-zshrc]

Removes all mcomp-managed files. By default, preserves:
  ~/.config/mcomp/registry.json
  ~/.config/mcomp/config.json
  ~/.cache/mcomp/

  --purge        remove user data and cache as well
  --keep-zshrc   leave the ~/.zshrc mcomp source line in place
EOF
}

for a in "$@"; do
    case $a in
        --purge)      purge=1 ;;
        --keep-zshrc) touch_zshrc=0 ;;
        --help|-h)    usage; exit 0 ;;
        *)            echo "unknown arg: $a" >&2; usage >&2; exit 2 ;;
    esac
done

MCOMP=$HOME/.config/mcomp
FISH_FN=$HOME/.config/fish/functions
FISH_CMP=$HOME/.config/fish/completions
FISH_CNF=$HOME/.config/fish/conf.d
CACHE=$HOME/.cache/mcomp
ZSHRC=$HOME/.zshrc

removed=0
rm_if_present() {
    if [ -e "$1" ] || [ -L "$1" ]; then
        rm -rf "$1"
        removed=$((removed + 1))
    fi
}

# Remove via manifests when available (exact list of managed files).
for side in fish zsh; do
    mani=$MCOMP/state/$side/manifest.txt
    stubs=$MCOMP/state/$side/stubs.txt
    if [ -f "$mani" ]; then
        while IFS= read -r p; do
            [ -z "$p" ] && continue
            rm_if_present "$p"
        done < "$mani"
    fi
    if [ -f "$stubs" ]; then
        while IFS= read -r p; do
            [ -z "$p" ] && continue
            rm_if_present "$p"
        done < "$stubs"
    fi
done

# Fallback cleanup for anything manifests missed (e.g. partial installs).
# Fish: managed function files and conf.d entry.
for f in "$FISH_FN/mcomp.fish" "$FISH_FN"/__mcomp_*.fish \
         "$FISH_CMP/mcomp.fish" "$FISH_CNF/mcomp.fish"; do
    rm_if_present "$f"
done

# Fish registry stubs (first line contains the managed-stub marker).
if [ -d "$FISH_CMP" ]; then
    for f in "$FISH_CMP"/*.fish; do
        [ -f "$f" ] || continue
        if head -n 1 "$f" 2>/dev/null | grep -q 'mcomp(fish) managed stub'; then
            rm_if_present "$f"
        fi
    done
fi

# Zsh side lives entirely under $MCOMP/zsh.
rm_if_present "$MCOMP/zsh"
rm_if_present "$MCOMP/lib"
rm_if_present "$MCOMP/state"

# .zshrc injected block (marker line + next line).
if [ "$touch_zshrc" -eq 1 ] && [ -f "$ZSHRC" ]; then
    if grep -q '^# mcomp(zsh) init$' "$ZSHRC"; then
        tmp=$(mktemp)
        awk '
            /^# mcomp\(zsh\) init$/ { skip=2; next }
            skip>0                  { skip--; next }
                                    { print }
        ' "$ZSHRC" > "$tmp"
        mv "$tmp" "$ZSHRC"
        echo "removed mcomp block from $ZSHRC"
    fi
fi

# User data.
if [ "$purge" -eq 1 ]; then
    rm_if_present "$MCOMP/registry.json"
    rm_if_present "$MCOMP/config.json"
    rm_if_present "$CACHE"
    # If $MCOMP is now empty, remove it too.
    if [ -d "$MCOMP" ] && [ -z "$(ls -A "$MCOMP" 2>/dev/null)" ]; then
        rmdir "$MCOMP"
    fi
fi

# Remove $MCOMP if nothing else is left (always, since zsh/lib/state are gone).
if [ -d "$MCOMP" ] && [ -z "$(ls -A "$MCOMP" 2>/dev/null)" ]; then
    rmdir "$MCOMP"
fi

echo "mcomp uninstalled ($removed path(s) removed)."
if [ "$purge" -eq 0 ]; then
    echo "  registry + config kept at $MCOMP/{registry,config}.json (if present)"
    echo "  cache kept at $CACHE (if present)"
    echo "  run with --purge to remove those as well"
fi

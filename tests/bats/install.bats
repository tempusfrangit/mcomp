#!/usr/bin/env bats
# Integration: one-shot install converges, is idempotent, wipes cache on bump.

setup() {
    TMP=$(mktemp -d)
    export HOME=$TMP
    REPO=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
}

teardown() {
    rm -rf "$TMP"
}

@test "fresh install creates registry, config, functions, state" {
    run "$REPO/install.sh" --no-zshrc
    [ "$status" -eq 0 ]
    [ -f "$HOME/.config/mcomp/registry.json" ]
    [ -x "$HOME/.config/mcomp/lib/mcomp.py" ]
    [ -x "$HOME/.config/mcomp/lib/bash-bridge.sh" ]
    [ -f "$HOME/.config/mcomp/state/fish/VERSION" ]
    [ -f "$HOME/.config/mcomp/state/zsh/VERSION" ]
}

@test "re-install is idempotent: orphan removed, cache preserved if version unchanged" {
    "$REPO/install.sh" --no-zshrc >/dev/null
    ORPHAN=$HOME/.config/fish/functions/__mcomp_ghost.fish
    printf '%s\n' '# mcomp(fish) 0.0.0. Managed file.' 'function __mcomp_ghost; end' >"$ORPHAN"
    echo "$ORPHAN" >>"$HOME/.config/mcomp/state/fish/manifest.txt"
    touch "$HOME/.cache/mcomp/fish/keep-me" "$HOME/.cache/mcomp/zsh/keep-me"

    run "$REPO/install.sh" --no-zshrc
    [ "$status" -eq 0 ]
    [ ! -f "$ORPHAN" ]
    [ -f "$HOME/.cache/mcomp/fish/keep-me" ]
    [ -f "$HOME/.cache/mcomp/zsh/keep-me" ]
}

@test "version bump wipes cache in both shells" {
    "$REPO/install.sh" --no-zshrc >/dev/null
    touch "$HOME/.cache/mcomp/fish/wipe-me" "$HOME/.cache/mcomp/zsh/wipe-me"

    orig=$(cat "$REPO/VERSION")
    echo "99.0.0" >"$REPO/VERSION"
    run "$REPO/install.sh" --no-zshrc
    echo "$orig" >"$REPO/VERSION"

    [ "$status" -eq 0 ]
    [ ! -f "$HOME/.cache/mcomp/fish/wipe-me" ]
    [ ! -f "$HOME/.cache/mcomp/zsh/wipe-me" ]
}

@test "registry ships empty" {
    "$REPO/install.sh" --no-zshrc >/dev/null
    run cat "$HOME/.config/mcomp/registry.json"
    [ "$output" = "{}" ]
}
